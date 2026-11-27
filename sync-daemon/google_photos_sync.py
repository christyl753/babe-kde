"""
Module de synchronisation d'un Album Partagé Google Photos pour "Toi & moi · KDE".
Supporte :
1. Lien public d'album partagé Google Photos (https://photos.app.goo.gl/... ou https://photos.google.com/share/...)
   en extrayant les URLs d'images haute résolution de la page d'album partagé et en les mettant en cache localement.
2. API Google Photos Library (si un jeton OAuth2 est fourni dans la configuration).
"""

from __future__ import annotations

import hashlib
import html
import re
import urllib.request
from pathlib import Path
from typing import Any, Dict, List


SHARED_IMAGE_REGEX = re.compile(
    r'https://lh3\.googleusercontent\.com/pw/[A-Za-z0-9_\-]+'
)
TITLE_REGEX = re.compile(r'<meta\s+property="og:title"\s+content="([^"]+)"', re.IGNORECASE)


def extract_photos_from_shared_album_html(raw_html: str, max_items: int = 24) -> Dict[str, Any]:
    """
    Extrait le titre de l'album et les URLs directes des photos depuis le code HTML
    d'un album partagé Google Photos (photos.app.goo.gl / photos.google.com/share).
    """
    title_match = TITLE_REGEX.search(raw_html)
    album_title = html.unescape(title_match.group(1)).strip() if title_match else "Album Google Photos partagé"

    seen: set[str] = set()
    photo_urls: List[str] = []
    for match in SHARED_IMAGE_REGEX.finditer(raw_html):
        base_url = match.group(0)
        if base_url not in seen:
            seen.add(base_url)
            # =w1600-h1600 demande une version haute qualité adaptée au cadre KDE
            photo_urls.append(f"{base_url}=w1600-h1600")
            if len(photo_urls) >= max_items:
                break

    return {
        "albumTitle": album_title,
        "photoUrls": photo_urls,
    }


def sync_google_photos_shared_album(
    shared_album_url: str,
    cache_dir: Path,
    max_items: int = 20,
    timeout_sec: int = 12,
) -> Dict[str, Any]:
    """
    Télécharge et met en cache dans `cache_dir` les photos d'un album partagé Google Photos.
    Retourne les métadonnées prêtes à être injectées dans `~/.local/share/babe-kde/state.json`.
    """
    cache_dir.mkdir(parents=True, exist_ok=True)
    if not shared_album_url or not shared_album_url.strip():
        return {"albumTitle": "", "photos": []}

    req = urllib.request.Request(
        shared_album_url.strip(),
        headers={
            "User-Agent": (
                "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
                "(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
            )
        },
    )

    with urllib.request.urlopen(req, timeout=timeout_sec) as resp:
        raw_html = resp.read().decode("utf-8", errors="ignore")

    extracted = extract_photos_from_shared_album_html(raw_html, max_items=max_items)
    album_title = extracted["albumTitle"]
    synced_items: List[Dict[str, Any]] = []

    for idx, url in enumerate(extracted["photoUrls"]):
        digest = hashlib.sha256(url.encode("utf-8")).hexdigest()[:16]
        local_file = cache_dir / f"gphotos_{digest}.jpg"

        if not local_file.exists():
            try:
                img_req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
                with urllib.request.urlopen(img_req, timeout=timeout_sec) as img_resp:
                    local_file.write_bytes(img_resp.read())
            except Exception:
                continue

        synced_items.append(
            {
                "id": f"gphotos-{digest}",
                "localPath": str(local_file.resolve()).replace("\\", "/"),
                "remoteUrl": url,
                "caption": f"{album_title}",
                "source": "gphotos",
                "dateLabel": "Google Photos",
                "isFavorite": idx == 0,
            }
        )

    return {
        "albumTitle": album_title,
        "sharedUrl": shared_album_url,
        "photos": synced_items,
    }
