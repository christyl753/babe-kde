#!/usr/bin/env python3
"""
Pont cloud Supabase sécurisé pour babe-kde-syncd (architecture hybride Tailscale + Supabase).

- PC allumé  : l'app Android parle directement au PC via Tailscale Funnel HTTPS.
- PC éteint  : l'app Android bascule automatiquement sur l'Edge Function `companion-api`.
- Au réveil  : ce module interroge Supabase toutes les N secondes (et dès le démarrage) pour
  livrer les messages du matin et télécharger les photos du bucket privé `souvenirs`.

Utilise uniquement la bibliothèque standard (urllib) et `SUPABASE_SECRET_KEY`,
stockée exclusivement sur le PC dans ~/.config/babe-kde/cloud.env (chmod 600).
"""

from __future__ import annotations

import datetime as dt
import json
import os
import threading
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional, Tuple

DEFAULT_ENV_FILE = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "babe-kde" / "cloud.env"
BUCKET = "souvenirs"

# (méthode, url, en-têtes, corps) -> (statut, octets de réponse)
HttpCall = Callable[[str, str, Dict[str, str], Optional[bytes]], Tuple[int, bytes]]


def load_env_file(path: Path = DEFAULT_ENV_FILE) -> None:
    """Charge un fichier KEY=VALUE dans os.environ sans écraser les variables existantes."""
    if not path.exists():
        return
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


def urllib_http_call(method: str, url: str, headers: Dict[str, str], body: Optional[bytes]) -> Tuple[int, bytes]:
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=20) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as err:
        return err.code, err.read()


class SupabaseCloudBridge:
    def __init__(
        self,
        manager: Any,
        supabase_url: str,
        secret_key: str,
        poll_seconds: int = 30,
        http_call: HttpCall = urllib_http_call,
    ) -> None:
        self.manager = manager
        self.base_url = supabase_url.rstrip("/")
        self.secret_key = secret_key
        self.poll_seconds = max(10, poll_seconds)
        self.http_call = http_call
        self.couple_id: Optional[str] = None
        self._last_pairing_code: Optional[str] = None
        self._stop = threading.Event()

    def _headers(self, extra: Optional[Dict[str, str]] = None) -> Dict[str, str]:
        headers = {"apikey": self.secret_key, "Content-Type": "application/json"}
        if extra:
            headers.update(extra)
        return headers

    def _rest(
        self,
        method: str,
        table: str,
        params: Dict[str, str],
        payload: Optional[Dict[str, Any]] = None,
        prefer: Optional[str] = None,
    ) -> Any:
        url = f"{self.base_url}/rest/v1/{table}?{urllib.parse.urlencode(params)}"
        body = json.dumps(payload).encode("utf-8") if payload is not None else None
        status, raw = self.http_call(method, url, self._headers({"Prefer": prefer} if prefer else None), body)
        if status >= 300:
            raise RuntimeError(f"{method} {table} -> HTTP {status}: {raw[:200]!r}")
        return json.loads(raw) if raw else None

    def _download(self, storage_path: str) -> bytes:
        quoted = urllib.parse.quote(storage_path, safe="/")
        status, raw = self.http_call(
            "GET",
            f"{self.base_url}/storage/v1/object/{BUCKET}/{quoted}",
            self._headers(),
            None,
        )
        if status >= 300:
            raise RuntimeError(f"Téléchargement {storage_path} -> HTTP {status}")
        return raw

    def ensure_couple(self) -> str:
        """Crée (si besoin) la ligne du couple pour le code courant et mémorise son id."""
        current_code = str(self.manager.pairing_code).strip().upper()
        if self.couple_id and self._last_pairing_code == current_code:
            return self.couple_id

        self._rest(
            "POST",
            "couples",
            {"on_conflict": "pairing_code"},
            {"pairing_code": current_code},
            prefer="resolution=ignore-duplicates,return=minimal",
        )
        rows = self._rest("GET", "couples", {"select": "id", "pairing_code": f"eq.{current_code}"})
        if not rows:
            raise RuntimeError("Ligne couple introuvable après création")
        self.couple_id = rows[0]["id"]
        self._last_pairing_code = current_code
        return self.couple_id

    def pull_messages(self) -> int:
        now_iso = dt.datetime.now(dt.timezone.utc).isoformat()
        rows: List[Dict[str, Any]] = self._rest(
            "GET",
            "morning_messages",
            {
                "select": "id,body,sender_note,scheduled_time,deliver_immediately",
                "couple_id": f"eq.{self.couple_id}",
                "delivered_to_desktop": "is.false",
                "deliver_at": f"lte.{now_iso}",
                "order": "deliver_at.asc",
                "limit": "50",
            },
        )
        with self.manager._lock:
            known_ids = {m.get("id") for m in self.manager.state.get("messages", [])}
            known_ids.update(m.get("id") for m in self.manager.state.get("pendingScheduledMessages", []))

        for row in rows:
            msg_id = f"cloud-{row['id']}"
            if msg_id not in known_ids:
                self.manager.add_morning_message(
                    body=row["body"],
                    sender_note=row.get("sender_note") or "Un message d'elle, rien que pour toi.",
                    scheduled_time=row.get("scheduled_time"),
                    deliver_immediately=bool(row.get("deliver_immediately", True)),
                    msg_id=msg_id,
                )
            self._rest("PATCH", "morning_messages", {"id": f"eq.{row['id']}"}, {"delivered_to_desktop": True})
        return len(rows)

    def pull_photos(self) -> int:
        rows: List[Dict[str, Any]] = self._rest(
            "GET",
            "album_photos",
            {
                "select": "id,storage_path,caption,is_menu_cover",
                "couple_id": f"eq.{self.couple_id}",
                "synced_to_desktop": "is.false",
                "order": "created_at.asc",
                "limit": "20",
            },
        )
        with self.manager._lock:
            known_ids = {p.get("id") for p in self.manager.state.get("photos", [])}

        for row in rows:
            photo_id = f"cloud-{row['id']}"
            if photo_id not in known_ids:
                image = self._download(row["storage_path"])
                self.manager.add_photo_from_companion(
                    caption=row.get("caption") or "Notre petit coin à nous.",
                    image_data_url="",
                    set_as_favorite=bool(row.get("is_menu_cover")),
                    image_bytes=image,
                    image_ext=Path(row["storage_path"]).suffix.lstrip(".") or "jpg",
                    photo_id=photo_id,
                )
            self._rest("PATCH", "album_photos", {"id": f"eq.{row['id']}"}, {"synced_to_desktop": True})
        return len(rows)

    def sync_once(self) -> Dict[str, Any]:
        self.ensure_couple()
        result: Dict[str, Any] = {}
        for name, step in (("messages", self.pull_messages), ("photos", self.pull_photos)):
            try:
                result[name] = step()
            except Exception as exc:
                result[name] = f"erreur: {exc}"
                print(f"[babe-kde-syncd] Cloud ({name}) : {exc}")
        return result

    def run_forever(self) -> None:
        print(f"[babe-kde-syncd] Pont cloud Supabase 24h/24 actif (toutes les {self.poll_seconds}s)")
        while not self._stop.is_set():
            try:
                self.sync_once()
            except Exception as exc:
                print(f"[babe-kde-syncd] Cloud indisponible : {exc}")
            self._stop.wait(self.poll_seconds)

    def start(self) -> threading.Thread:
        thread = threading.Thread(target=self.run_forever, name="supabase-cloud-bridge", daemon=True)
        thread.start()
        return thread

    def stop(self) -> None:
        self._stop.set()


def bridge_from_env(manager: Any) -> Optional[SupabaseCloudBridge]:
    url = os.environ.get("SUPABASE_URL", "").strip()
    secret = os.environ.get("SUPABASE_SECRET_KEY", "").strip()
    if not url or not secret:
        return None
    poll = int(os.environ.get("BABE_CLOUD_POLL_SECONDS", "30") or 30)
    return SupabaseCloudBridge(manager, url, secret, poll_seconds=poll)
