#!/usr/bin/env python3
"""
Démon local & distant configurable "Toi & moi · Notre petit univers" (babe-kde-syncd)
- Zéro frais partagés : chaque utilisateur configure son propre mode de connexion directement
  depuis le bouton KDE « Relier nos appareils » (ou en CLI) et obtient son QR Code instantané :
    1. 'lan'       : Réseau local Wi-Fi (http://<ip-locale>:8765)
    2. 'tunnel'    : Tunnel HTTPS public à distance gratuit (Cloudflare Quick Tunnel `cloudflared`
                     ou URL Tailscale Funnel / Ngrok) pointant directement vers l'instance locale
    3. 'supabase'  : Instance Cloud 24h/24 (chacun renseigne son propre Project URL + Anon Key
                     Supabase gratuit, permettant d'écrire même quand le PC KDE est éteint)
    4. 'custom'    : URL personnalisée (VPS, domaine personnel, reverse-proxy)
- Sert la Web App mobile compagnon sur http://0.0.0.0:8765
- Expose l'API REST (/api/state, /api/messages, /api/photos, /api/remote-config)
- Délivre automatiquement les mots du matin programmés (ex: 07:30) avec notification KDE
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import hashlib
import json
import mimetypes
import os
import re
import secrets
import shutil
import socket
import subprocess
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any, Dict, List, Optional
from urllib.parse import urlparse

from windows_bridge import (
    default_fluent_palette,
    generate_and_apply_windows_wallpaper,
    get_windows_data_dir,
    get_windows_souvenirs_dir,
    launch_windows_action,
    launch_windows_shortcut,
    scan_windows_start_apps,
    send_windows_toast,
)


FRENCH_DAYS = [
    "Lundi",
    "Mardi",
    "Mercredi",
    "Jeudi",
    "Vendredi",
    "Samedi",
    "Dimanche",
]
FRENCH_MONTHS = [
    "janvier",
    "février",
    "mars",
    "avril",
    "mai",
    "juin",
    "juillet",
    "août",
    "septembre",
    "octobre",
    "novembre",
    "décembre",
]

TRYCLOUDFLARE_REGEX = re.compile(r"https://[a-zA-Z0-9\-]+\.trycloudflare\.com")
MAX_REQUEST_BODY_BYTES = 15 * 1024 * 1024  # 15 Mo max (photos + JSON)
MAX_MESSAGE_CHARS = 4000
CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # Sans 0/O/1/I pour éviter les erreurs de saisie


def generate_strong_pairing_code() -> str:
    """Génère un code couple haute entropie (~60 bits) résistant au brute-force."""
    groups = ["".join(secrets.choice(CODE_ALPHABET) for _ in range(4)) for _ in range(3)]
    return f"TOI-MOI-{'-'.join(groups)}"


class AuthRateLimiter:
    """Protection anti brute-force par IP : bloque 5 min après 5 échecs en 60 s."""

    def __init__(self, max_failures: int = 5, window_sec: float = 60.0, lockout_sec: float = 300.0) -> None:
        self.max_failures = max_failures
        self.window_sec = window_sec
        self.lockout_sec = lockout_sec
        self._lock = threading.RLock()
        self._failures: Dict[str, List[float]] = {}
        self._locked_until: Dict[str, float] = {}

    def retry_after(self, key: str) -> int:
        now = time.monotonic()
        with self._lock:
            until = self._locked_until.get(key, 0.0)
            if until > now:
                return max(1, int(until - now))
            if key in self._locked_until:
                del self._locked_until[key]
            return 0

    def record_failure(self, key: str) -> int:
        now = time.monotonic()
        with self._lock:
            recent = [t for t in self._failures.get(key, []) if now - t <= self.window_sec]
            recent.append(now)
            self._failures[key] = recent
            if len(recent) >= self.max_failures:
                self._locked_until[key] = now + self.lockout_sec
                self._failures[key] = []
                return int(self.lockout_sec)
            return 0

    def record_success(self, key: str) -> None:
        with self._lock:
            self._failures.pop(key, None)
            self._locked_until.pop(key, None)


def format_french_date(when: Optional[dt.datetime] = None) -> str:
    now = when or dt.datetime.now()
    return f"{FRENCH_DAYS[now.weekday()]} {now.day} {FRENCH_MONTHS[now.month - 1]}"


_NET_CACHE: Dict[str, Any] = {"lan_ip": None, "lan_ts": 0.0, "ts_ip": None, "ts_ts": 0.0}
_NET_CACHE_TTL_SEC = 60.0


def detect_lan_ip(force_refresh: bool = False) -> str:
    now = time.monotonic()
    if not force_refresh and _NET_CACHE["lan_ip"] and (now - _NET_CACHE["lan_ts"]) < _NET_CACHE_TTL_SEC:
        return str(_NET_CACHE["lan_ip"])
    ip_found = "localhost"
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("10.255.255.255", 1))
            ip = s.getsockname()[0]
            if ip and not ip.startswith("127."):
                ip_found = ip
    except Exception:
        pass
    if ip_found == "localhost":
        try:
            out = subprocess.check_output(["hostname", "-I"], text=True, timeout=2).strip()
            for tok in out.split():
                if "." in tok and not tok.startswith("127."):
                    ip_found = tok
                    break
        except Exception:
            pass
    _NET_CACHE["lan_ip"] = ip_found
    _NET_CACHE["lan_ts"] = now
    return ip_found


def detect_tailscale_ip_or_dns(force_refresh: bool = False) -> Optional[str]:
    now = time.monotonic()
    if not force_refresh and (now - _NET_CACHE["ts_ts"]) < _NET_CACHE_TTL_SEC:
        return _NET_CACHE["ts_ip"]
    ts_found: Optional[str] = None
    if shutil.which("tailscale"):
        try:
            out = subprocess.check_output(["tailscale", "ip", "-4"], text=True, timeout=2).strip()
            first = out.splitlines()[0].strip() if out else ""
            if first:
                ts_found = first
        except Exception:
            pass
    _NET_CACHE["ts_ip"] = ts_found
    _NET_CACHE["ts_ts"] = now
    return ts_found


class CloudflareQuickTunnelManager:
    """Lance ou arrête un tunnel HTTPS public gratuit (trycloudflare.com) vers le port local 8765."""

    def __init__(self, local_port: int = 8765) -> None:
        self.local_port = local_port
        self.process: Optional[subprocess.Popen[str]] = None
        self.public_url: str = ""
        self.status: str = "stopped"
        self.last_error: str = ""
        self._lock = threading.RLock()

    def is_available(self) -> bool:
        return shutil.which("cloudflared") is not None

    def start(self, wait_seconds: float = 10.0) -> str:
        with self._lock:
            if self.process and self.process.poll() is None and self.public_url:
                return self.public_url

            self.stop_locked()
            bin_path = shutil.which("cloudflared")
            if not bin_path:
                self.status = "missing_binary"
                self.last_error = (
                    "L'outil 'cloudflared' n'est pas installé. Ajoute le dépôt officiel Cloudflare "
                    "(https://pkg.cloudflare.com) puis : sudo dnf install cloudflared"
                )
                return ""

            self.status = "starting"
            self.last_error = ""
            self.public_url = ""

            try:
                self.process = subprocess.Popen(
                    [
                        bin_path,
                        "tunnel",
                        "--url",
                        f"http://127.0.0.1:{self.local_port}",
                        "--no-autoupdate",
                    ],
                    stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT,
                    text=True,
                    bufsize=1,
                )
            except Exception as exc:
                self.status = "error"
                self.last_error = str(exc)
                return ""

            proc = self.process

        found_event = threading.Event()

        def _reader() -> None:
            assert proc.stdout is not None
            for line in proc.stdout:
                m = TRYCLOUDFLARE_REGEX.search(line)
                if m:
                    self.public_url = m.group(0).rstrip("/")
                    self.status = "running"
                    found_event.set()
            if proc.poll() is not None and not self.public_url:
                self.status = "error"
                if not self.last_error:
                    self.last_error = "Le tunnel cloudflared s'est arrêté avant de fournir une URL."
                found_event.set()

        t = threading.Thread(target=_reader, name="cloudflared-reader", daemon=True)
        t.start()
        found_event.wait(timeout=wait_seconds)
        return self.public_url

    def stop_locked(self) -> None:
        if self.process and self.process.poll() is None:
            try:
                self.process.terminate()
                self.process.wait(timeout=3)
            except Exception:
                try:
                    self.process.kill()
                except Exception:
                    pass
        self.process = None
        self.public_url = ""
        self.status = "stopped"

    def stop(self) -> None:
        with self._lock:
            self.stop_locked()


class SupabaseByoPoller:
    """
    Synchronise les messages et photos depuis l'instance Supabase personnelle de l'utilisateur
    (Bring Your Own Cloud : zéro coût partagé, fonctionne même si le PC était éteint).
    """

    def __init__(self, manager: "BabeKdeStateManager") -> None:
        self.manager = manager

    def pull_remote_updates(self) -> int:
        cfg = self.manager.remote_config
        if cfg.get("mode") != "supabase":
            return 0

        sb_url = (cfg.get("supabaseUrl") or "").strip().rstrip("/")
        sb_key = (cfg.get("supabaseAnonKey") or "").strip()
        if not sb_url or not sb_key:
            return 0

        code = urllib.parse.quote(self.manager.pairing_code)
        headers = {
            "apikey": sb_key,
            "Authorization": f"Bearer {sb_key}",
            "Accept": "application/json",
        }
        imported = 0

        # 1. Récupération des nouveaux messages du matin depuis la table `morning_messages`
        try:
            msg_endpoint = (
                f"{sb_url}/rest/v1/morning_messages"
                f"?pairing_code=eq.{code}&order=created_at.desc&limit=20"
            )
            req = urllib.request.Request(msg_endpoint, headers=headers, method="GET")
            with urllib.request.urlopen(req, timeout=8) as resp:
                rows = json.loads(resp.read().decode("utf-8"))
                if isinstance(rows, list):
                    known_ids = {
                        m.get("remoteId") or m.get("id")
                        for m in (
                            self.manager.state.get("messages", [])
                            + self.manager.state.get("pendingScheduledMessages", [])
                        )
                    }
                    for row in reversed(rows):
                        rid = str(row.get("id") or "")
                        body = (row.get("body") or "").strip()
                        if not rid or not body or rid in known_ids:
                            continue
                        sched = (row.get("scheduled_time") or "").strip()
                        deliver_now = not bool(sched) or bool(row.get("deliver_immediately", True))
                        msg = self.manager.add_morning_message(
                            body=body,
                            sender_note=row.get("sender_note") or "Un message d'elle, rien que pour toi.",
                            scheduled_time=sched or "07:30",
                            deliver_immediately=deliver_now,
                        )
                        msg["remoteId"] = rid
                        known_ids.add(rid)
                        imported += 1
                    if imported > 0:
                        self.manager.save_state()
        except Exception:
            pass

        # 2. Récupération des nouvelles photos depuis la table `album_photos`
        try:
            photo_endpoint = (
                f"{sb_url}/rest/v1/album_photos"
                f"?pairing_code=eq.{code}&order=created_at.desc&limit=20"
            )
            req = urllib.request.Request(photo_endpoint, headers=headers, method="GET")
            with urllib.request.urlopen(req, timeout=8) as resp:
                rows = json.loads(resp.read().decode("utf-8"))
                if isinstance(rows, list):
                    known_photo_ids = {p.get("remoteId") or p.get("id") for p in self.manager.state.get("photos", [])}
                    for row in reversed(rows):
                        rid = str(row.get("id") or "")
                        img_data = (row.get("image_url") or row.get("image_data_url") or "").strip()
                        if not rid or not img_data or rid in known_photo_ids:
                            continue
                        if img_data.startswith("data:image/"):
                            ph = self.manager.add_photo_from_companion(
                                caption=row.get("caption") or "Notre petit coin à nous.",
                                image_data_url=img_data,
                                set_as_favorite=bool(row.get("is_favorite", False)),
                            )
                            ph["remoteId"] = rid
                            known_photo_ids.add(rid)
                            imported += 1
                    if imported > 0:
                        self.manager.save_state()
        except Exception:
            pass

        return imported


class BabeKdeStateManager:
    """Gère l'état unifié lu par les Plasmoids KDE, la configuration d'accès à distance et le QR Code."""

    def __init__(
        self,
        data_dir: Optional[Path] = None,
        souvenirs_dir: Optional[Path] = None,
        www_dir: Optional[Path] = None,
        companion_url: Optional[str] = None,
        pairing_code: str = "TOI-MOI-2711",
        port: int = 8765,
    ) -> None:
        if os.name == "nt":
            default_data = get_windows_data_dir()
            default_souvenirs = get_windows_souvenirs_dir()
        else:
            default_data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "babe-kde"
            default_souvenirs = Path.home() / "Images" / "Nos souvenirs"
        self.data_dir = Path(data_dir) if data_dir else default_data
        self.souvenirs_dir = Path(souvenirs_dir) if souvenirs_dir else default_souvenirs
        self.www_dir = Path(www_dir) if www_dir else (self.data_dir / "www")
        self.desktop_www_dir = self.data_dir / "desktop-win11"
        self.state_file = self.data_dir / "state.json"
        self.remote_config_file = self.data_dir / "remote_config.json"
        self.port = port
        self._lock = threading.RLock()
        # Mettre BABE_ALLOW_REMOTE_CONFIG=1 pour autoriser la configuration depuis le réseau (déconseillé)
        self.remote_config_allowed_from_lan = os.environ.get("BABE_ALLOW_REMOTE_CONFIG") == "1"

        self.data_dir.mkdir(parents=True, exist_ok=True)
        self.souvenirs_dir.mkdir(parents=True, exist_ok=True)

        self.tunnel = CloudflareQuickTunnelManager(local_port=self.port)
        self.remote_config: Dict[str, Any] = self._load_or_init_remote_config(pairing_code, companion_url)
        self.pairing_code = self.remote_config.get("pairingCode") or pairing_code

        self.state: Dict[str, Any] = self._load_or_init_state()
        self.supabase_poller = SupabaseByoPoller(self)

        # Si le mode "tunnel" était actif avec auto-start, on démarre le tunnel au lancement
        if self.remote_config.get("mode") == "tunnel" and self.remote_config.get("autoStartTunnel", False):
            self.tunnel.start(wait_seconds=8.0)

        self._refresh_pairing_urls()
        self.scan_local_souvenirs_folder()
        self.save_state()

    def _load_or_init_remote_config(
        self,
        default_pairing_code: str,
        explicit_companion_url: Optional[str],
    ) -> Dict[str, Any]:
        default_cfg: Dict[str, Any] = {
            "mode": "custom" if explicit_companion_url else "lan",  # 'lan' | 'tunnel' | 'supabase' | 'custom'
            "pairingCode": default_pairing_code,
            "customPublicUrl": (explicit_companion_url or "").rstrip("/"),
            "hostedCompanionBaseUrl": "",
            "supabaseUrl": "",
            "supabaseAnonKey": "",
            "autoStartTunnel": False,
        }
        if self.remote_config_file.exists():
            try:
                loaded = json.loads(self.remote_config_file.read_text(encoding="utf-8"))
                if isinstance(loaded, dict):
                    default_cfg.update(loaded)
            except Exception:
                pass
        if explicit_companion_url:
            default_cfg["customPublicUrl"] = explicit_companion_url.rstrip("/")
        return default_cfg

    def save_remote_config(self) -> None:
        tmp = self.remote_config_file.with_suffix(".tmp")
        tmp.write_text(json.dumps(self.remote_config, ensure_ascii=False, indent=2), encoding="utf-8")
        try:
            os.chmod(tmp, 0o600)
        except OSError:
            pass
        tmp.replace(self.remote_config_file)

    def _compute_companion_qr_url(self) -> str:
        """
        Construit l'URL finale encodée dans le QR Code selon le mode choisi par l'utilisateur :
        - 'lan'      -> http://<ip-locale>:8765/?pair=<CODE>
        - 'tunnel'   -> https://<id>.trycloudflare.com/?pair=<CODE> (ou Tailscale / URL tunnel)
        - 'custom'   -> <customPublicUrl>/?pair=<CODE>
        - 'supabase' -> <hostedCompanionBaseUrl ou tunnel ou LAN>/?pair=<CODE>&sbUrl=...&sbKey=...
        """
        mode = self.remote_config.get("mode", "lan")
        code = urllib.parse.quote(self.pairing_code)
        lan_base = f"http://{detect_lan_ip()}:{self.port}"
        ts_ip = detect_tailscale_ip_or_dns()
        ts_base = f"http://{ts_ip}:{self.port}" if ts_ip else ""

        if mode == "tunnel":
            base = self.tunnel.public_url or self.remote_config.get("customPublicUrl") or ts_base or lan_base
            base = base.rstrip("/")
            return f"{base}/?pair={code}"

        if mode == "custom":
            base = (self.remote_config.get("customPublicUrl") or ts_base or lan_base).rstrip("/")
            return f"{base}/?pair={code}"

        if mode == "supabase":
            hosted = (
                self.remote_config.get("hostedCompanionBaseUrl")
                or self.tunnel.public_url
                or self.remote_config.get("customPublicUrl")
                or lan_base
            ).rstrip("/")
            sb_url = urllib.parse.quote((self.remote_config.get("supabaseUrl") or "").strip().rstrip("/"), safe="")
            sb_key = urllib.parse.quote((self.remote_config.get("supabaseAnonKey") or "").strip(), safe="")
            if sb_url and sb_key:
                return f"{hosted}/?pair={code}&mode=supabase&sbUrl={sb_url}&sbKey={sb_key}"
            return f"{hosted}/?pair={code}"

        # Mode 'lan' par défaut
        base = (self.remote_config.get("customPublicUrl") or lan_base).rstrip("/")
        return f"{base}/?pair={code}"

    def _refresh_pairing_urls(self) -> None:
        lan_base = f"http://{detect_lan_ip()}:{self.port}"
        ts_ip = detect_tailscale_ip_or_dns()
        qr_url = self._compute_companion_qr_url()
        self.companion_url = qr_url.split("/?")[0]

        mode = self.remote_config.get("mode", "lan")
        mode_labels = {
            "lan": "Wi-Fi Local / Réseau domestique",
            "tunnel": "Tunnel HTTPS à distance (Cloudflare / Tailscale)",
            "supabase": "Cloud Personnel 24h/24 (Supabase BYO)",
            "custom": "Instance / Domaine personnalisé",
        }

        pairing = self.state.setdefault("pairing", {})
        pairing["code"] = self.pairing_code
        pairing["companionUrl"] = qr_url
        pairing["mode"] = mode
        pairing["modeLabel"] = mode_labels.get(mode, mode)
        pairing["lanUrl"] = f"{lan_base}/?pair={self.pairing_code}"
        pairing["tailscaleUrl"] = f"http://{ts_ip}:{self.port}/?pair={self.pairing_code}" if ts_ip else ""
        pairing["tunnelUrl"] = (
            f"{self.tunnel.public_url}/?pair={self.pairing_code}" if self.tunnel.public_url else ""
        )
        pairing["tunnelStatus"] = self.tunnel.status
        pairing["tunnelError"] = self.tunnel.last_error
        pairing["cloudflaredAvailable"] = self.tunnel.is_available()
        pairing["customPublicUrl"] = self.remote_config.get("customPublicUrl", "")
        pairing["hostedCompanionBaseUrl"] = self.remote_config.get("hostedCompanionBaseUrl", "")
        pairing["supabaseUrl"] = self.remote_config.get("supabaseUrl", "")
        pairing["supabaseConfigured"] = bool(
            self.remote_config.get("supabaseUrl") and self.remote_config.get("supabaseAnonKey")
        )

    def configure_remote_instance(self, payload: Dict[str, Any]) -> Dict[str, Any]:
        """
        Met à jour la méthode de connexion choisie par l'utilisateur et régénère l'URL du QR Code.
        Supporte aussi les actions :
          - action='start_tunnel' / 'stop_tunnel'
          - action='regenerate_code'
        """
        action = payload.get("action", "")

        if action == "regenerate_code":
            self.pairing_code = generate_strong_pairing_code()
            self.remote_config["pairingCode"] = self.pairing_code

        if "pairingCode" in payload and str(payload["pairingCode"]).strip():
            self.pairing_code = str(payload["pairingCode"]).strip().upper()
            self.remote_config["pairingCode"] = self.pairing_code

        if "mode" in payload and payload["mode"] in ("lan", "tunnel", "supabase", "custom"):
            self.remote_config["mode"] = payload["mode"]

        if "customPublicUrl" in payload:
            self.remote_config["customPublicUrl"] = str(payload["customPublicUrl"]).strip().rstrip("/")

        if "hostedCompanionBaseUrl" in payload:
            self.remote_config["hostedCompanionBaseUrl"] = str(payload["hostedCompanionBaseUrl"]).strip().rstrip("/")

        if "supabaseUrl" in payload:
            self.remote_config["supabaseUrl"] = str(payload["supabaseUrl"]).strip().rstrip("/")

        if "supabaseAnonKey" in payload:
            val = str(payload["supabaseAnonKey"]).strip()
            if val and not val.startswith("••"):
                self.remote_config["supabaseAnonKey"] = val

        if action == "start_tunnel" or (
            self.remote_config.get("mode") == "tunnel" and payload.get("startTunnel", False)
        ):
            self.remote_config["mode"] = "tunnel"
            self.remote_config["autoStartTunnel"] = True
            self.tunnel.start(wait_seconds=10.0)
        elif action == "stop_tunnel":
            self.remote_config["autoStartTunnel"] = False
            self.tunnel.stop()

        self.save_remote_config()
        self._refresh_pairing_urls()
        self.save_state()
        return self.state["pairing"]

    def _default_state(self) -> Dict[str, Any]:
        default_msg = {
            "id": "msg-initial-01",
            "body": (
                "Coucou mon amour,\n"
                "J'espère que tu as bien dormi.\n"
                "Un petit mot pour te rappeler que je t’aime.\n"
                "Passe une belle journée."
            ),
            "senderNote": "Un message d'elle, rien que pour toi.",
            "timeBadge": "Exemple · 07:30",
            "scheduledFor": "07:30",
            "dateLabel": format_french_date(),
            "createdAt": dt.datetime.now().isoformat(),
            "isDelivered": True,
        }
        return {
            "version": "2.1.0",
            "updatedAt": dt.datetime.now().isoformat(),
            "pairing": {
                "code": self.pairing_code,
                "companionUrl": f"http://localhost:{self.port}/?pair={self.pairing_code}",
                "isPaired": True,
                "partnerName": "Mon amour",
                "mode": self.remote_config.get("mode", "lan"),
            },
            "latestMessage": default_msg,
            "messages": [default_msg],
            "pendingScheduledMessages": [],
            "favoritePhoto": None,
            "photos": [],
            "wallpaperMode": "illustration",
            "palette": default_fluent_palette(),
        }

    def _load_or_init_state(self) -> Dict[str, Any]:
        if self.state_file.exists():
            try:
                loaded = json.loads(self.state_file.read_text(encoding="utf-8"))
                if isinstance(loaded, dict):
                    loaded.pop("googlePhotos", None)
                    loaded["photos"] = [
                        p
                        for p in loaded.get("photos", [])
                        if p.get("source") != "gphotos" and Path(p.get("localPath", "")).exists()
                    ]
                    return loaded
            except Exception:
                pass
        return self._default_state()

    def save_state(self) -> None:
        with self._lock:
            self._refresh_pairing_urls()
            self.state["updatedAt"] = dt.datetime.now().isoformat()
            tmp_file = self.state_file.with_suffix(".tmp")
            tmp_file.write_text(json.dumps(self.state, ensure_ascii=False, indent=2), encoding="utf-8")
            try:
                os.chmod(tmp_file, 0o600)
            except OSError:
                pass
            tmp_file.replace(self.state_file)

    def send_desktop_notification(self, title: str, message: str) -> None:
        if os.name == "nt":
            send_windows_toast(title, message)
            return
        try:
            subprocess.run(
                ["notify-send", "-a", "Toi & moi", "-i", "emblem-favorite-symbolic", title, message],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except Exception:
            pass

    def apply_wallpaper_mode(self, mode: str) -> Dict[str, Any]:
        repo_illus = Path(__file__).resolve().parent.parent / "kde-theme" / "wallpapers" / "NotrePetitUnivers" / "contents" / "images" / "3840x2160.png"
        result = generate_and_apply_windows_wallpaper(
            mode=mode,
            photos=self.state.get("photos", []),
            data_dir=self.data_dir,
            default_illus_path=repo_illus if repo_illus.is_file() else None,
        )
        self.state["wallpaperMode"] = result["mode"]
        self.state["palette"] = result["palette"]
        self.save_state()
        return result

    def toggle_photo_owner(self, photo_id: str) -> Optional[Dict[str, Any]]:
        for p in self.state.get("photos", []):
            if p.get("id") == photo_id:
                p["owner"] = "p2" if p.get("owner") == "p1" else "p1"
                self.save_state()
                return p
        return None

    def verify_code(self, candidate: Optional[str]) -> bool:
        # Comparaison en temps constant (anti timing-attack) ; code obligatoire pour tout accès distant
        if not candidate or not candidate.strip():
            return False
        a = candidate.strip().upper().encode("utf-8")
        b = self.pairing_code.strip().upper().encode("utf-8")
        return secrets.compare_digest(a, b)

    def add_morning_message(
        self,
        body: str,
        sender_note: str = "Un message d'elle, rien que pour toi.",
        scheduled_time: Optional[str] = None,
        deliver_immediately: bool = True,
    ) -> Dict[str, Any]:
        now = dt.datetime.now()
        clean_body = body.strip()
        if not clean_body:
            raise ValueError("Le message ne peut pas être vide.")
        if len(clean_body) > MAX_MESSAGE_CHARS:
            raise ValueError(f"Le message dépasse la limite autorisée ({MAX_MESSAGE_CHARS} caractères).")

        time_str = scheduled_time.strip() if scheduled_time else now.strftime("%H:%M")
        msg_entry: Dict[str, Any] = {
            "id": f"msg-{int(time.time() * 1000)}",
            "body": clean_body,
            "senderNote": sender_note.strip() or "Un message d'elle, rien que pour toi.",
            "timeBadge": f"Aujourd'hui · {now.strftime('%H:%M')}" if deliver_immediately else f"Programmé · {time_str}",
            "scheduledFor": time_str,
            "dateLabel": format_french_date(now),
            "createdAt": now.isoformat(),
            "isDelivered": deliver_immediately,
        }

        if deliver_immediately:
            self.state["latestMessage"] = msg_entry
            self.state.setdefault("messages", []).insert(0, msg_entry)
            self.save_state()
            self.send_desktop_notification("Le mot de ce matin", clean_body)
        else:
            deliver_after_date = now.date()
            if now.strftime("%H:%M") >= time_str:
                deliver_after_date = now.date() + dt.timedelta(days=1)
            msg_entry["deliverOnDate"] = deliver_after_date.isoformat()
            self.state.setdefault("pendingScheduledMessages", []).append(msg_entry)
            self.save_state()

        return msg_entry

    def check_due_scheduled_messages(
        self,
        current_hhmm: Optional[str] = None,
        current_date_iso: Optional[str] = None,
    ) -> List[Dict[str, Any]]:
        now = dt.datetime.now()
        hhmm = current_hhmm or now.strftime("%H:%M")
        today_iso = current_date_iso or now.date().isoformat()

        pending = self.state.get("pendingScheduledMessages", [])
        if not pending:
            return []

        delivered: List[Dict[str, Any]] = []
        remaining: List[Dict[str, Any]] = []

        for msg in pending:
            target_time = msg.get("scheduledFor", "07:30")
            target_date = msg.get("deliverOnDate")
            date_ready = (target_date is None) or (today_iso >= target_date)
            time_ready = (today_iso > target_date) if target_date else False
            if date_ready and (time_ready or hhmm >= target_time):
                msg["isDelivered"] = True
                msg["timeBadge"] = f"Ce matin · {target_time}"
                msg["dateLabel"] = format_french_date(now)
                self.state["latestMessage"] = msg
                self.state.setdefault("messages", []).insert(0, msg)
                delivered.append(msg)
                self.send_desktop_notification("Le mot de ce matin", msg["body"])
            else:
                remaining.append(msg)

        if delivered:
            self.state["pendingScheduledMessages"] = remaining
            self.save_state()

        return delivered

    def add_photo_from_companion(
        self,
        caption: str,
        image_data_url: str,
        set_as_favorite: bool = False,
        owner: str = "p2",
    ) -> Dict[str, Any]:
        if not image_data_url or not image_data_url.startswith("data:image/"):
            raise ValueError("Image invalide.")

        now = dt.datetime.now()
        photo_id = f"souvenir-{int(time.time() * 1000)}"
        header, b64_data = image_data_url.split(",", 1)
        ext = "png" if "png" in header else ("webp" if "webp" in header else "jpg")

        file_path = self.souvenirs_dir / f"{photo_id}.{ext}"
        file_path.write_bytes(base64.b64decode(b64_data))
        local_path = str(file_path.resolve()).replace("\\", "/")
        clean_owner = "p1" if str(owner).strip().lower() == "p1" else "p2"

        photo_entry: Dict[str, Any] = {
            "id": photo_id,
            "localPath": local_path,
            "caption": caption.strip() or "Notre petit coin à nous.",
            "source": "app",
            "owner": clean_owner,
            "dateLabel": format_french_date(now),
            "isFavorite": set_as_favorite,
        }

        photos = [p for p in self.state.get("photos", []) if p.get("localPath") != local_path]
        photos.insert(0, photo_entry)
        self.state["photos"] = photos

        if set_as_favorite:
            self.state["favoritePhoto"] = photo_entry

        self.save_state()
        self.send_desktop_notification("Nouveau souvenir partagé", photo_entry["caption"])
        return photo_entry

    def promote_photo(self, photo_id: str) -> Optional[Dict[str, Any]]:
        photos = self.state.get("photos", [])
        for idx, p in enumerate(photos):
            if p.get("id") == photo_id:
                item = photos.pop(idx)
                photos.insert(0, item)
                self.state["photos"] = photos
                self.state["favoritePhoto"] = item
                self.save_state()
                return item
        return None

    def remove_photo(self, photo_id: str) -> bool:
        photos = self.state.get("photos", [])
        remaining = [p for p in photos if p.get("id") != photo_id]
        if len(remaining) == len(photos):
            return False
        self.state["photos"] = remaining
        if self.state.get("favoritePhoto", {}) and self.state["favoritePhoto"].get("id") == photo_id:
            self.state["favoritePhoto"] = remaining[0] if remaining else None
        self.save_state()
        return True

    def scan_local_souvenirs_folder(self) -> int:
        if not self.souvenirs_dir.exists():
            return 0

        supported_exts = {".png", ".jpg", ".jpeg", ".webp"}
        valid_photos = [p for p in self.state.get("photos", []) if Path(p.get("localPath", "")).exists()]
        removed_count = len(self.state.get("photos", [])) - len(valid_photos)
        existing_paths = {p.get("localPath") for p in valid_photos}
        added = 0

        for img_file in sorted(self.souvenirs_dir.iterdir(), reverse=True):
            if img_file.is_file() and img_file.suffix.lower() in supported_exts:
                norm_path = str(img_file.resolve()).replace("\\", "/")
                if norm_path not in existing_paths:
                    entry = {
                        "id": f"local-{hashlib.md5(norm_path.encode('utf-8')).hexdigest()[:10]}",
                        "localPath": norm_path,
                        "caption": img_file.stem.replace("_", " ").replace("-", " "),
                        "source": "local",
                        "dateLabel": "Nos souvenirs",
                        "isFavorite": False,
                    }
                    valid_photos.append(entry)
                    existing_paths.add(norm_path)
                    added += 1

        self.state["photos"] = valid_photos
        if added > 0 or removed_count > 0:
            self.save_state()
        return added

    def set_couple_title(self, title: str) -> str:
        clean = str(title or "").strip()[:40] or "Toi & moi"
        with self._lock:
            self.state["coupleTitle"] = clean
            self.save_state()
        return clean

    def public_state_payload(self) -> Dict[str, Any]:
        """Retourne l'état enrichi d'URLs d'images HTTP locales authentifiées par code couple."""
        with self._lock:
            self._refresh_pairing_urls()
            payload = json.loads(json.dumps(self.state))
            payload.setdefault("coupleTitle", "Toi & moi")
            code_q = urllib.parse.quote(self.pairing_code)
        for p in payload.get("photos", []):
            p["imageUrl"] = f"/api/photo-file/{p['id']}?pair={code_q}"
        return payload


def start_background_scheduler(manager: BabeKdeStateManager, stop_event: threading.Event) -> threading.Thread:
    def _loop() -> None:
        while not stop_event.wait(12.0):
            try:
                manager.supabase_poller.pull_remote_updates()
                manager.check_due_scheduled_messages()
                manager.scan_local_souvenirs_folder()
            except Exception:
                pass

    t = threading.Thread(target=_loop, name="babe-kde-scheduler", daemon=True)
    t.start()
    return t


def create_http_handler(manager: BabeKdeStateManager, rate_limiter: Optional[AuthRateLimiter] = None):
    limiter = rate_limiter or AuthRateLimiter()

    class SyncRequestHandler(BaseHTTPRequestHandler):
        def _send_json(self, payload: Dict[str, Any], status: int = 200, extra_headers: Optional[Dict[str, str]] = None) -> None:
            raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("X-Frame-Options", "DENY")
            self.send_header("Referrer-Policy", "no-referrer")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type, X-Pairing-Code")
            if extra_headers:
                for k, v in extra_headers.items():
                    self.send_header(k, v)
            self.end_headers()
            self.wfile.write(raw)

        def _client_key(self) -> str:
            # Ne faire confiance aux en-têtes proxy que si la connexion TCP provient du loopback (reverse proxy local)
            peer = self.client_address[0] if self.client_address else "unknown"
            if peer in ("127.0.0.1", "::1", "::ffff:127.0.0.1"):
                cf_ip = (self.headers.get("Cf-Connecting-Ip") or "").strip()
                if cf_ip:
                    return cf_ip
                xff = (self.headers.get("X-Forwarded-For") or "").split(",")[0].strip()
                if xff:
                    return xff
            return peer

        def _check_auth_with_rate_limit(self, candidate: Optional[str]) -> bool:
            key = self._client_key()
            wait = limiter.retry_after(key)
            if wait > 0:
                self._send_json(
                    {"ok": False, "error": f"Trop de tentatives invalides. Réessaie dans {wait} s."},
                    status=429,
                    extra_headers={"Retry-After": str(wait)},
                )
                return False
            if manager.verify_code(candidate):
                limiter.record_success(key)
                return True
            lockout = limiter.record_failure(key)
            if lockout > 0:
                self._send_json(
                    {"ok": False, "error": f"Trop de tentatives invalides. Compte temporairement bloqué ({lockout} s)."},
                    status=429,
                    extra_headers={"Retry-After": str(lockout)},
                )
                return False
            self._send_json({"ok": False, "error": "Code couple invalide."}, status=403)
            return False

        def _serve_static_file(self, target: Path) -> None:
            data = target.read_bytes()
            mime, _ = mimetypes.guess_type(str(target))
            self.send_response(200)
            self.send_header("Content-Type", mime or "application/octet-stream")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def _is_direct_local_request(self) -> bool:
            """
            Vrai uniquement pour une requête émise sur le PC lui-même (Plasmoid KDE, CLI).
            Les requêtes relayées par un tunnel (cloudflared, ngrok, tailscale funnel) arrivent
            aussi depuis 127.0.0.1 mais portent des en-têtes de transfert : elles sont refusées.
            """
            host = self.client_address[0] if self.client_address else ""
            if host not in ("127.0.0.1", "::1", "::ffff:127.0.0.1"):
                return False
            forwarded_headers = ("X-Forwarded-For", "Cf-Connecting-Ip", "Forwarded", "X-Real-Ip")
            return not any(self.headers.get(h) for h in forwarded_headers)

        def _request_pairing_code(self, parsed) -> str:
            qs = urllib.parse.parse_qs(parsed.query)
            from_query = (qs.get("pair") or qs.get("code") or [""])[0]
            from_header = self.headers.get("X-Pairing-Code") or ""
            return (from_header or from_query).strip()

        def do_OPTIONS(self) -> None:
            self._send_json({"ok": True})

        def do_GET(self) -> None:
            parsed = urlparse(self.path)
            route = parsed.path

            if route == "/api/state":
                if not self._is_direct_local_request():
                    if not self._check_auth_with_rate_limit(self._request_pairing_code(parsed)):
                        return
                manager.supabase_poller.pull_remote_updates()
                manager.check_due_scheduled_messages()
                manager.scan_local_souvenirs_folder()
                self._send_json(manager.public_state_payload())
                return

            if route == "/api/windows/apps":
                if not self._is_direct_local_request():
                    self._send_json({"ok": False, "error": "Accès réservé au PC local."}, status=403)
                    return
                self._send_json({"ok": True, "apps": scan_windows_start_apps()})
                return

            if route == "/api/remote-config":
                if not manager.remote_config_allowed_from_lan and not self._is_direct_local_request():
                    self._send_json({"ok": False, "error": "Accès réservé au PC KDE local."}, status=403)
                    return
                manager._refresh_pairing_urls()
                self._send_json(
                    {
                        "ok": True,
                        "pairing": manager.state.get("pairing", {}),
                        "remoteConfig": {
                            **manager.remote_config,
                            "supabaseAnonKey": (
                                "••••••••" if manager.remote_config.get("supabaseAnonKey") else ""
                            ),
                        },
                    }
                )
                return

            if route.startswith("/api/photo-file/"):
                if not self._is_direct_local_request():
                    if not self._check_auth_with_rate_limit(self._request_pairing_code(parsed)):
                        return
                pid = route.split("/api/photo-file/", 1)[1]
                for p in manager.state.get("photos", []):
                    if p.get("id") == pid:
                        fp = Path(p.get("localPath", ""))
                        if fp.is_file():
                            self._serve_static_file(fp)
                            return
                self._send_json({"ok": False, "error": "Photo introuvable"}, status=404)
                return

            if route.startswith("/desktop"):
                rel_d = route[len("/desktop"):].lstrip("/") or "index.html"
                for base_dir in (
                    manager.desktop_www_dir,
                    Path(__file__).resolve().parent.parent / "windows-desktop" / "dist",
                ):
                    if base_dir.is_dir():
                        cand = (base_dir / rel_d).resolve()
                        if str(cand).startswith(str(base_dir.resolve())) and cand.is_file():
                            self._serve_static_file(cand)
                            return
                        idx = base_dir / "index.html"
                        if idx.is_file():
                            self._serve_static_file(idx)
                            return

            if manager.www_dir.is_dir():
                rel = route.lstrip("/") or "index.html"
                candidate = (manager.www_dir / rel).resolve()
                if str(candidate).startswith(str(manager.www_dir.resolve())) and candidate.is_file():
                    self._serve_static_file(candidate)
                    return
                index_html = manager.www_dir / "index.html"
                if index_html.is_file():
                    self._serve_static_file(index_html)
                    return

            self._send_json(
                {
                    "service": "babe-kde-syncd",
                    "status": "running",
                    "companionUrl": manager.state["pairing"]["companionUrl"],
                }
            )

        def do_POST(self) -> None:
            try:
                length = int(self.headers.get("Content-Length", "0"))
            except ValueError:
                self._send_json({"ok": False, "error": "En-tête Content-Length invalide"}, status=400)
                return

            if length < 0 or length > MAX_REQUEST_BODY_BYTES:
                self._send_json({"ok": False, "error": "Requête trop volumineuse (max 15 Mo)."}, status=413)
                return

            try:
                raw_body = self.rfile.read(length).decode("utf-8") if length > 0 else "{}"
                data = json.loads(raw_body)
            except Exception:
                self._send_json({"ok": False, "error": "Requête JSON invalide"}, status=400)
                return

            parsed = urlparse(self.path)

            # Configuration de l'instance à distance et génération du QR Code (appelé depuis KDE ou l'interface)
            if parsed.path == "/api/remote-config":
                if not manager.remote_config_allowed_from_lan and not self._is_direct_local_request():
                    self._send_json(
                        {
                            "ok": False,
                            "error": "La configuration à distance se fait uniquement depuis le PC KDE "
                            "(bouton « Relier nos appareils » ou scripts/configure-remote.sh).",
                        },
                        status=403,
                    )
                    return
                pairing_info = manager.configure_remote_instance(data)
                self._send_json(
                    {
                        "ok": True,
                        "pairing": pairing_info,
                        "state": manager.public_state_payload(),
                    }
                )
                return

            # Endpoints locaux réservés au bureau Windows 11 (actions OS, fond d'écran Win32, bascule/promo/suppr J1/J2)
            if parsed.path in (
                "/api/windows/launch",
                "/api/windows/launch-shortcut",
                "/api/windows/wallpaper",
                "/api/windows/local-message",
                "/api/couple-title",
                "/api/photos/toggle-owner",
                "/api/photos/promote",
                "/api/photos/remove",
            ):
                if not self._is_direct_local_request():
                    self._send_json({"ok": False, "error": "Action réservée au PC local."}, status=403)
                    return
                if parsed.path == "/api/windows/launch":
                    res = launch_windows_action(str(data.get("action", "")), manager.souvenirs_dir)
                    self._send_json(res, status=200 if res.get("ok") else 400)
                    return
                if parsed.path == "/api/windows/launch-shortcut":
                    res = launch_windows_shortcut(str(data.get("appId", "")))
                    self._send_json(res, status=200 if res.get("ok") else 400)
                    return
                if parsed.path == "/api/couple-title":
                    title = manager.set_couple_title(str(data.get("coupleTitle", "")))
                    self._send_json({"ok": True, "coupleTitle": title, "state": manager.public_state_payload()})
                    return
                if parsed.path == "/api/windows/local-message":
                    try:
                        msg = manager.add_morning_message(
                            body=data.get("body", ""),
                            sender_note=data.get("senderNote", "Un message d'elle, rien que pour toi."),
                            scheduled_time=data.get("scheduledTime", "07:30"),
                            deliver_immediately=bool(data.get("deliverImmediately", True)),
                        )
                        self._send_json({"ok": True, "message": msg, "state": manager.public_state_payload()})
                    except ValueError as exc:
                        self._send_json({"ok": False, "error": str(exc)}, status=400)
                    return
                if parsed.path == "/api/windows/wallpaper":
                    mode = str(data.get("mode", "illustration")).strip().lower()
                    res = manager.apply_wallpaper_mode(mode)
                    self._send_json({"ok": True, **res, "state": manager.public_state_payload()})
                    return
                if parsed.path == "/api/photos/toggle-owner":
                    updated = manager.toggle_photo_owner(str(data.get("photoId", "")))
                    if not updated:
                        self._send_json({"ok": False, "error": "Photo introuvable"}, status=404)
                        return
                    if manager.state.get("wallpaperMode") in ("duo", "mosaic"):
                        manager.apply_wallpaper_mode(manager.state["wallpaperMode"])
                    self._send_json({"ok": True, "photo": updated, "state": manager.public_state_payload()})
                    return
                if parsed.path == "/api/photos/promote":
                    promoted = manager.promote_photo(str(data.get("photoId", "")))
                    if not promoted:
                        self._send_json({"ok": False, "error": "Photo introuvable"}, status=404)
                        return
                    if manager.state.get("wallpaperMode") in ("duo", "mosaic"):
                        manager.apply_wallpaper_mode(manager.state["wallpaperMode"])
                    self._send_json({"ok": True, "photo": promoted, "state": manager.public_state_payload()})
                    return
                if parsed.path == "/api/photos/remove":
                    removed = manager.remove_photo(str(data.get("photoId", "")))
                    if not removed:
                        self._send_json({"ok": False, "error": "Photo introuvable"}, status=404)
                        return
                    if manager.state.get("wallpaperMode") in ("duo", "mosaic"):
                        manager.apply_wallpaper_mode(manager.state["wallpaperMode"])
                    self._send_json({"ok": True, "state": manager.public_state_payload()})
                    return

            candidate_code = data.get("pairingCode") or self.headers.get("X-Pairing-Code")
            if not self._check_auth_with_rate_limit(candidate_code):
                return

            if parsed.path == "/api/messages":
                try:
                    msg = manager.add_morning_message(
                        body=data.get("body", ""),
                        sender_note=data.get("senderNote", "Un message d'elle, rien que pour toi."),
                        scheduled_time=data.get("scheduledTime", "07:30"),
                        deliver_immediately=bool(data.get("deliverImmediately", True)),
                    )
                    self._send_json({"ok": True, "message": msg, "state": manager.public_state_payload()})
                except ValueError as exc:
                    self._send_json({"ok": False, "error": str(exc)}, status=400)
            elif parsed.path == "/api/photos":
                try:
                    photo = manager.add_photo_from_companion(
                        caption=data.get("caption", "Notre petit coin à nous."),
                        image_data_url=data.get("imageDataUrl", ""),
                        set_as_favorite=bool(data.get("setAsFavorite", False)),
                        owner=str(data.get("owner", "p2")),
                    )
                    self._send_json({"ok": True, "photo": photo, "state": manager.public_state_payload()})
                except ValueError as exc:
                    self._send_json({"ok": False, "error": str(exc)}, status=400)
            else:
                self._send_json({"ok": False, "error": "Endpoint inconnu"}, status=404)

        def log_message(self, format: str, *args: Any) -> None:
            return

    return SyncRequestHandler


def main() -> None:
    parser = argparse.ArgumentParser(description="Démon local & distant KDE Plasma 6 — Toi & moi")
    parser.add_argument("--port", type=int, default=8765, help="Port HTTP local (API + App Compagnon)")
    parser.add_argument("--pairing-code", type=str, default=os.environ.get("BABE_PAIRING_CODE", "TOI-MOI-2711"))
    parser.add_argument("--companion-url", type=str, default=os.environ.get("BABE_COMPANION_URL", ""))
    parser.add_argument(
        "--start-tunnel",
        action="store_true",
        help="Démarre immédiatement un tunnel public HTTPS gratuit (cloudflared) et génère le QR Code distant",
    )
    args = parser.parse_args()

    manager = BabeKdeStateManager(
        companion_url=args.companion_url or None,
        pairing_code=args.pairing_code,
        port=args.port,
    )

    if args.start_tunnel:
        manager.configure_remote_instance({"mode": "tunnel", "action": "start_tunnel"})

    stop_event = threading.Event()
    start_background_scheduler(manager, stop_event)

    server = ThreadingHTTPServer(("0.0.0.0", args.port), create_http_handler(manager))
    print(f"[babe-kde-syncd] Mode      : {manager.state['pairing'].get('modeLabel')}")
    print(f"[babe-kde-syncd] QR URL    : {manager.state['pairing']['companionUrl']}")
    print(f"[babe-kde-syncd] État KDE  : {manager.state_file}")
    print(f"[babe-kde-syncd] Souvenirs : {manager.souvenirs_dir}")

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        stop_event.set()
        manager.tunnel.stop()
        server.server_close()


if __name__ == "__main__":
    main()
