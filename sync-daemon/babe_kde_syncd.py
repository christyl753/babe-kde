#!/usr/bin/env python3
"""
Démon de synchronisation "Toi & moi · Notre petit univers" (babe-kde-syncd)
Fait le pont entre :
  1. La PWA Mobile Compagnon (via Cloud Supabase OU via son API HTTP locale intégrée sur le port 8765)
  2. L'album partagé Google Photos (option Google Photos)
  3. Le dossier local ~/Images/Nos souvenirs (option Album Perso local)
  4. Les Plasmoids KDE Plasma 6 via le fichier d'état unifié ~/.local/share/babe-kde/state.json
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import hashlib
import json
import os
import subprocess
import threading
import time
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any, Dict, List, Optional

from google_photos_sync import sync_google_photos_shared_album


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
    day_name = FRENCH_DAYS[now.weekday()]
    month_name = FRENCH_MONTHS[now.month - 1]
    return f"{day_name} {now.day} {month_name}"


class BabeKdeStateManager:
    """Gère l'état unifié lu par les Plasmoids KDE et mis à jour par la PWA mobile, Google Photos et le dossier local."""

    def __init__(
        self,
        data_dir: Optional[Path] = None,
        souvenirs_dir: Optional[Path] = None,
        companion_url: str = "http://localhost:5173",
        pairing_code: str = "TOI-MOI-2711",
    ) -> None:
        default_data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "babe-kde"
        self.data_dir = Path(data_dir) if data_dir else default_data
        self.photos_cloud_dir = self.data_dir / "photos" / "cloud"
        self.photos_gphotos_dir = self.data_dir / "photos" / "gphotos"
        self.souvenirs_dir = Path(souvenirs_dir) if souvenirs_dir else (Path.home() / "Images" / "Nos souvenirs")
        self.state_file = self.data_dir / "state.json"
        self.companion_url = companion_url.rstrip("/")
        self.pairing_code = pairing_code
        self._lock = threading.Lock()

        self.data_dir.mkdir(parents=True, exist_ok=True)
        self.photos_cloud_dir.mkdir(parents=True, exist_ok=True)
        self.photos_gphotos_dir.mkdir(parents=True, exist_ok=True)
        self.souvenirs_dir.mkdir(parents=True, exist_ok=True)

        self.state: Dict[str, Any] = self._load_or_init_state()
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
            "isFavorite": True,
        }
        return {
            "version": "1.0.0",
            "updatedAt": dt.datetime.now().isoformat(),
            "pairing": {
                "code": self.pairing_code,
                "companionUrl": f"{self.companion_url}/?pair={self.pairing_code}",
                "qrImagePath": "",
                "isPaired": True,
                "partnerName": "Mon amour",
            },
            "latestMessage": default_msg,
            "messages": [default_msg],
            "pendingScheduledMessages": [],
            "favoritePhoto": None,
            "googlePhotos": {
                "sharedUrl": "",
                "albumTitle": "",
                "lastSyncAt": "",
            },
            "photos": [],
        }

    def _load_or_init_state(self) -> Dict[str, Any]:
        if self.state_file.exists():
            try:
                return json.loads(self.state_file.read_text(encoding="utf-8"))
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
        """Envoie une notification native KDE Plasma (via notify-send si disponible)."""
        try:
            subprocess.run(
                ["notify-send", "-a", "Toi & moi", "-i", "emblem-favorite", title, message],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        except Exception:
            pass

    def add_morning_message(
        self,
        body: str,
        sender_note: str = "Un message d'elle, rien que pour toi.",
        scheduled_time: Optional[str] = None,
        deliver_immediately: bool = True,
    ) -> Dict[str, Any]:
        """
        Ajoute un nouveau mot du matin.
        - Si `deliver_immediately` est True (ou si l'heure programmée est déjà atteinte),
          le message devient immédiatement `latestMessage` sur le bureau KDE.
        - Sinon, il est placé dans `pendingScheduledMessages` jusqu'à l'heure choisie (ex: 07:30).
        """
        now = dt.datetime.now()
        clean_body = body.strip()
        time_str = scheduled_time.strip() if scheduled_time else now.strftime("%H:%M")

        msg_entry: Dict[str, Any] = {
            "id": f"msg-{int(time.time() * 1000)}",
            "body": clean_body,
            "senderNote": sender_note.strip() or "Un message d'elle, rien que pour toi.",
            "timeBadge": f"Aujourd'hui · {time_str}",
            "scheduledFor": time_str,
            "dateLabel": format_french_date(now),
            "createdAt": now.isoformat(),
            "isDelivered": deliver_immediately,
            "isFavorite": False,
        }

        if deliver_immediately:
            self.state["latestMessage"] = msg_entry
            self.state.setdefault("messages", []).insert(0, msg_entry)
            self.save_state()
            self.send_desktop_notification("💌 Le mot de ce matin", clean_body)
        else:
            self.state.setdefault("pendingScheduledMessages", []).append(msg_entry)
            self.save_state()

        return msg_entry

    def check_due_scheduled_messages(self, current_hhmm: Optional[str] = None) -> List[Dict[str, Any]]:
        """Vérifie si des messages programmés pour le matin (ex: 07:30) doivent être délivrés."""
        now = dt.datetime.now()
        hhmm = current_hhmm or now.strftime("%H:%M")
        pending = self.state.get("pendingScheduledMessages", [])
        if not pending:
            return []

        delivered: List[Dict[str, Any]] = []
        remaining: List[Dict[str, Any]] = []

        for msg in pending:
            target = msg.get("scheduledFor", "07:30")
            if hhmm >= target:
                msg["isDelivered"] = True
                msg["timeBadge"] = f"Ce matin · {target}"
                self.state["latestMessage"] = msg
                self.state.setdefault("messages", []).insert(0, msg)
                delivered.append(msg)
                self.send_desktop_notification("💌 Le mot de ce matin est arrivé", msg["body"])
            else:
                remaining.append(msg)

        if delivered:
            self.state["pendingScheduledMessages"] = remaining
            self.save_state()

        return delivered

    def add_photo_from_companion(
        self,
        caption: str,
        image_data_url: Optional[str] = None,
        remote_url: Optional[str] = None,
        set_as_favorite: bool = False,
    ) -> Dict[str, Any]:
        """Enregistre une photo envoyée depuis l'application mobile dans l'album perso KDE."""
        now = dt.datetime.now()
        photo_id = f"app-{int(time.time() * 1000)}"
        local_path = ""

        if image_data_url and image_data_url.startswith("data:image/"):
            header, b64_data = image_data_url.split(",", 1)
            ext = "png" if "png" in header else ("webp" if "webp" in header else "jpg")
            file_path = self.photos_cloud_dir / f"{photo_id}.{ext}"
            file_path.write_bytes(base64.b64decode(b64_data))
            local_path = str(file_path.resolve()).replace("\\", "/")
        elif remote_url:
            digest = hashlib.sha256(remote_url.encode("utf-8")).hexdigest()[:12]
            file_path = self.photos_cloud_dir / f"{photo_id}_{digest}.jpg"
            try:
                req = urllib.request.Request(remote_url, headers={"User-Agent": "Mozilla/5.0"})
                with urllib.request.urlopen(req, timeout=10) as resp:
                    file_path.write_bytes(resp.read())
                local_path = str(file_path.resolve()).replace("\\", "/")
            except Exception:
                local_path = remote_url

        photo_entry: Dict[str, Any] = {
            "id": photo_id,
            "localPath": local_path,
            "dataUrl": image_data_url or "",
            "remoteUrl": remote_url or "",
            "caption": caption.strip() or "Notre petit coin à nous.",
            "source": "app",
            "dateLabel": format_french_date(now),
            "isFavorite": set_as_favorite,
        }

        self.state.setdefault("photos", []).insert(0, photo_entry)
        if set_as_favorite or not self.state.get("favoritePhoto"):
            self.state["favoritePhoto"] = photo_entry

        self.save_state()
        return photo_entry

    def configure_google_photos_album(self, shared_url: str) -> Dict[str, Any]:
        """Connecte et synchronise un album partagé Google Photos."""
        clean_url = shared_url.strip()
        self.state["googlePhotos"]["sharedUrl"] = clean_url
        if not clean_url:
            self.state["googlePhotos"]["albumTitle"] = ""
            # Retire les anciennes photos gphotos
            self.state["photos"] = [p for p in self.state.get("photos", []) if p.get("source") != "gphotos"]
            self.save_state()
            return self.state["googlePhotos"]

        sync_res = sync_google_photos_shared_album(clean_url, self.photos_gphotos_dir)
        self.state["googlePhotos"]["albumTitle"] = sync_res.get("albumTitle", "Album Google Photos")
        self.state["googlePhotos"]["lastSyncAt"] = dt.datetime.now().isoformat()

        existing_non_gphotos = [p for p in self.state.get("photos", []) if p.get("source") != "gphotos"]
        self.state["photos"] = sync_res.get("photos", []) + existing_non_gphotos
        if not self.state.get("favoritePhoto") and self.state["photos"]:
            self.state["favoritePhoto"] = self.state["photos"][0]

        self.save_state()
        return self.state["googlePhotos"]

    def scan_local_souvenirs_folder(self) -> int:
        """Synchronise les images présentes dans ~/Images/Nos souvenirs."""
        if not self.souvenirs_dir.exists():
            return 0

        supported_exts = {".png", ".jpg", ".jpeg", ".webp"}
        existing_paths = {p.get("localPath") for p in self.state.get("photos", [])}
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
                        "dateLabel": "Dossier Images",
                        "isFavorite": False,
                    }
                    self.state.setdefault("photos", []).append(entry)
                    existing_paths.add(norm_path)
                    added += 1

        if not self.state.get("favoritePhoto") and self.state.get("photos"):
            self.state["favoritePhoto"] = self.state["photos"][0]

        if added > 0:
            self.save_state()
        return added


def create_http_handler(manager: BabeKdeStateManager):
    """Serveur HTTP REST local (port 8765) permettant à la PWA Mobile et aux Plasmoids de communiquer en direct."""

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

        def do_OPTIONS(self) -> None:
            self._send_json({"ok": True})

        def do_GET(self) -> None:
            if self.path.startswith("/api/state"):
                manager.check_due_scheduled_messages()
                manager.scan_local_souvenirs_folder()
                self._send_json(manager.state)
            else:
                self._send_json({"service": "babe-kde-syncd", "status": "running"})

        def do_POST(self) -> None:
            length = int(self.headers.get("Content-Length", "0"))
            raw_body = self.rfile.read(length).decode("utf-8") if length > 0 else "{}"
            data = json.loads(raw_body)

            if self.path == "/api/messages":
                msg = manager.add_morning_message(
                    body=data.get("body", ""),
                    sender_note=data.get("senderNote", "Un message d'elle, rien que pour toi."),
                    scheduled_time=data.get("scheduledTime", "07:30"),
                    deliver_immediately=bool(data.get("deliverImmediately", True)),
                )
                self._send_json({"ok": True, "message": msg, "state": manager.state})
            elif self.path == "/api/photos":
                photo = manager.add_photo_from_companion(
                    caption=data.get("caption", "Notre petit coin à nous."),
                    image_data_url=data.get("imageDataUrl"),
                    remote_url=data.get("remoteUrl"),
                    set_as_favorite=bool(data.get("setAsFavorite", False)),
                )
                self._send_json({"ok": True, "photo": photo, "state": manager.state})
            elif self.path == "/api/google-photos":
                info = manager.configure_google_photos_album(data.get("sharedUrl", ""))
                self._send_json({"ok": True, "googlePhotos": info, "state": manager.state})
            else:
                self._send_json({"ok": False, "error": "Unknown endpoint"}, status=404)

        def log_message(self, format: str, *args: Any) -> None:
            return

    return SyncRequestHandler


def main() -> None:
    parser = argparse.ArgumentParser(description="Démon de synchronisation KDE Toi & moi")
    parser.add_argument("--port", type=int, default=8765, help="Port de l'API locale")
    parser.add_argument("--pairing-code", type=str, default="TOI-MOI-2711", help="Code couple")
    parser.add_argument("--companion-url", type=str, default="http://localhost:5173", help="URL de la PWA compagnon")
    args = parser.parse_args()

    manager = BabeKdeStateManager(
        companion_url=args.companion_url,
        pairing_code=args.pairing_code,
    )

    server = ThreadingHTTPServer(("0.0.0.0", args.port), create_http_handler(manager))
    print(f"[babe-kde-syncd] Synchronisation active sur http://localhost:{args.port}")
    print(f"[babe-kde-syncd] Fichier d'état KDE : {manager.state_file}")
    print(f"[babe-kde-syncd] Dossier souvenirs  : {manager.souvenirs_dir}")

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        server.server_close()


if __name__ == "__main__":
    main()
