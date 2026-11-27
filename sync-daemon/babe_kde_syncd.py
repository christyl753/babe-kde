#!/usr/bin/env python3
"""
Démon local léger "Toi & moi · Notre petit univers" (babe-kde-syncd)
- Sert directement la Web App mobile compagnon sur http://0.0.0.0:8765 (QR code prêt à scanner sur Wi-Fi / Tailscale)
- Expose l'API REST locale (/api/state, /api/messages, /api/photos, /photos/<id>)
- Délivre automatiquement en arrière-plan les mots du matin programmés (ex: 07:30) avec notification KDE
- Synchronise le dossier local ~/Images/Nos souvenirs avec ~/.local/share/babe-kde/state.json
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import hashlib
import json
import mimetypes
import os
import socket
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any, Dict, List, Optional
from urllib.parse import urlparse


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


def format_french_date(when: Optional[dt.datetime] = None) -> str:
    now = when or dt.datetime.now()
    return f"{FRENCH_DAYS[now.weekday()]} {now.day} {FRENCH_MONTHS[now.month - 1]}"


def detect_lan_ip() -> str:
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("10.255.255.255", 1))
            ip = s.getsockname()[0]
            if ip and not ip.startswith("127."):
                return ip
    except Exception:
        pass
    try:
        out = subprocess.check_output(["hostname", "-I"], text=True, timeout=2).strip()
        for tok in out.split():
            if "." in tok and not tok.startswith("127."):
                return tok
    except Exception:
        pass
    return "localhost"


class BabeKdeStateManager:
    """Gère l'état unifié lu par les Plasmoids KDE et alimenté par la Web App mobile + ~/Images/Nos souvenirs."""

    def __init__(
        self,
        data_dir: Optional[Path] = None,
        souvenirs_dir: Optional[Path] = None,
        www_dir: Optional[Path] = None,
        companion_url: Optional[str] = None,
        pairing_code: str = "TOI-MOI-2711",
        port: int = 8765,
    ) -> None:
        default_data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "babe-kde"
        self.data_dir = Path(data_dir) if data_dir else default_data
        self.souvenirs_dir = Path(souvenirs_dir) if souvenirs_dir else (Path.home() / "Images" / "Nos souvenirs")
        self.www_dir = Path(www_dir) if www_dir else (self.data_dir / "www")
        self.state_file = self.data_dir / "state.json"
        self.pairing_code = pairing_code
        self.port = port

        base_url = (companion_url or f"http://{detect_lan_ip()}:{self.port}").rstrip("/")
        self.companion_url = base_url
        self._lock = threading.Lock()

        self.data_dir.mkdir(parents=True, exist_ok=True)
        self.souvenirs_dir.mkdir(parents=True, exist_ok=True)

        self.state: Dict[str, Any] = self._load_or_init_state()
        # Toujours garder l'URL d'appairage à jour avec l'IP actuelle du PC
        self.state.setdefault("pairing", {})["code"] = self.pairing_code
        self.state["pairing"]["companionUrl"] = f"{self.companion_url}/?pair={self.pairing_code}"
        self.scan_local_souvenirs_folder()
        self.save_state()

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
            "version": "2.0.0",
            "updatedAt": dt.datetime.now().isoformat(),
            "pairing": {
                "code": self.pairing_code,
                "companionUrl": f"{self.companion_url}/?pair={self.pairing_code}",
                "isPaired": True,
                "partnerName": "Mon amour",
            },
            "latestMessage": default_msg,
            "messages": [default_msg],
            "pendingScheduledMessages": [],
            "favoritePhoto": None,
            "photos": [],
        }

    def _load_or_init_state(self) -> Dict[str, Any]:
        if self.state_file.exists():
            try:
                loaded = json.loads(self.state_file.read_text(encoding="utf-8"))
                if isinstance(loaded, dict):
                    loaded.pop("googlePhotos", None)
                    loaded["photos"] = [
                        p for p in loaded.get("photos", [])
                        if p.get("source") != "gphotos" and Path(p.get("localPath", "")).exists()
                    ]
                    return loaded
            except Exception:
                pass
        return self._default_state()

    def save_state(self) -> None:
        with self._lock:
            self.state["updatedAt"] = dt.datetime.now().isoformat()
            tmp_file = self.state_file.with_suffix(".tmp")
            tmp_file.write_text(json.dumps(self.state, ensure_ascii=False, indent=2), encoding="utf-8")
            tmp_file.replace(self.state_file)

    def send_desktop_notification(self, title: str, message: str) -> None:
        try:
            subprocess.run(
                ["notify-send", "-a", "Toi & moi", "-i", "emblem-favorite-symbolic", title, message],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except Exception:
            pass

    def verify_code(self, candidate: Optional[str]) -> bool:
        if not candidate:
            return True
        return candidate.strip().upper() == self.pairing_code.strip().upper()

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
            # Si programmé pour une heure future (ou demain matin si l'heure est déjà passée aujourd'hui)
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
    ) -> Dict[str, Any]:
        if not image_data_url or not image_data_url.startswith("data:image/"):
            raise ValueError("Image invalide.")

        now = dt.datetime.now()
        photo_id = f"souvenir-{int(time.time() * 1000)}"
        header, b64_data = image_data_url.split(",", 1)
        ext = "png" if "png" in header else ("webp" if "webp" in header else "jpg")

        # Enregistré directement dans ~/Images/Nos souvenirs pour être aussi accessible dans Dolphin !
        file_path = self.souvenirs_dir / f"{photo_id}.{ext}"
        file_path.write_bytes(base64.b64decode(b64_data))
        local_path = str(file_path.resolve()).replace("\\", "/")

        photo_entry: Dict[str, Any] = {
            "id": photo_id,
            "localPath": local_path,
            "caption": caption.strip() or "Notre petit coin à nous.",
            "source": "app",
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

    def public_state_payload(self) -> Dict[str, Any]:
        """Retourne l'état enrichi d'URLs d'images HTTP locales pour l'aperçu mobile."""
        payload = json.loads(json.dumps(self.state))
        for p in payload.get("photos", []):
            p["imageUrl"] = f"/api/photo-file/{p['id']}"
        return payload


def start_background_scheduler(manager: BabeKdeStateManager, stop_event: threading.Event) -> threading.Thread:
    def _loop() -> None:
        while not stop_event.wait(15.0):
            try:
                manager.check_due_scheduled_messages()
                manager.scan_local_souvenirs_folder()
            except Exception:
                pass

    t = threading.Thread(target=_loop, name="babe-kde-scheduler", daemon=True)
    t.start()
    return t


def create_http_handler(manager: BabeKdeStateManager):
    class SyncRequestHandler(BaseHTTPRequestHandler):
        def _send_json(self, payload: Dict[str, Any], status: int = 200) -> None:
            raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(raw)))
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type")
            self.end_headers()
            self.wfile.write(raw)

        def _serve_static_file(self, target: Path) -> None:
            data = target.read_bytes()
            mime, _ = mimetypes.guess_type(str(target))
            self.send_response(200)
            self.send_header("Content-Type", mime or "application/octet-stream")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_OPTIONS(self) -> None:
            self._send_json({"ok": True})

        def do_GET(self) -> None:
            parsed = urlparse(self.path)
            route = parsed.path

            if route == "/api/state":
                manager.check_due_scheduled_messages()
                manager.scan_local_souvenirs_folder()
                self._send_json(manager.public_state_payload())
                return

            if route.startswith("/api/photo-file/"):
                pid = route.split("/api/photo-file/", 1)[1]
                for p in manager.state.get("photos", []):
                    if p.get("id") == pid:
                        fp = Path(p.get("localPath", ""))
                        if fp.is_file():
                            self._serve_static_file(fp)
                            return
                self._send_json({"ok": False, "error": "Photo introuvable"}, status=404)
                return

            # Sert la Web App mobile compagnon compilée dans ~/.local/share/babe-kde/www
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

            self._send_json({"service": "babe-kde-syncd", "status": "running", "companionUrl": manager.companion_url})

        def do_POST(self) -> None:
            try:
                length = int(self.headers.get("Content-Length", "0"))
                raw_body = self.rfile.read(length).decode("utf-8") if length > 0 else "{}"
                data = json.loads(raw_body)
            except Exception:
                self._send_json({"ok": False, "error": "Requête JSON invalide"}, status=400)
                return

            if not manager.verify_code(data.get("pairingCode")):
                self._send_json({"ok": False, "error": "Code couple invalide"}, status=403)
                return

            parsed = urlparse(self.path)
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
    parser = argparse.ArgumentParser(description="Démon local KDE Plasma 6 — Toi & moi")
    parser.add_argument("--port", type=int, default=8765, help="Port HTTP local (API + App Compagnon)")
    parser.add_argument("--pairing-code", type=str, default=os.environ.get("BABE_PAIRING_CODE", "TOI-MOI-2711"))
    parser.add_argument("--companion-url", type=str, default=os.environ.get("BABE_COMPANION_URL", ""))
    args = parser.parse_args()

    manager = BabeKdeStateManager(
        companion_url=args.companion_url or None,
        pairing_code=args.pairing_code,
        port=args.port,
    )

    stop_event = threading.Event()
    start_background_scheduler(manager, stop_event)

    server = ThreadingHTTPServer(("0.0.0.0", args.port), create_http_handler(manager))
    print(f"[babe-kde-syncd] Actif sur {manager.state['pairing']['companionUrl']}")
    print(f"[babe-kde-syncd] État KDE  : {manager.state_file}")
    print(f"[babe-kde-syncd] Souvenirs : {manager.souvenirs_dir}")

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        stop_event.set()
        server.server_close()


if __name__ == "__main__":
    main()
