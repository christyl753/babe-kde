#!/usr/bin/env python3
"""
Pont natif Windows 11 pour "Toi & moi · Notre petit univers"
- Changement réel du fond d'écran Windows 11 via Win32 SystemParametersInfoW(SPI_SETDESKWALLPAPER)
- Modes Illustration 4K / Duo (J1·Moi + J2·Elle) / Mosaïque (génération rapide Pillow)
- Extraction adaptative de la palette de couleurs en temps réel (theme-palette.json)
- Notifications Toast natives Windows 11 (PowerShell WinRT)
- Lancement d'applications Windows 11 (Navigateur, Explorateur, Terminal, Musique, Photos, Paramètres, Verrouillage, Veille)
"""

from __future__ import annotations

import colorsys
import ctypes
import json
import os
import subprocess
import time
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple


def get_windows_data_dir() -> Path:
    base = os.environ.get("LOCALAPPDATA")
    if base:
        return Path(base) / "ToiEtMoi"
    return Path.home() / "AppData" / "Local" / "ToiEtMoi"


def get_windows_souvenirs_dir() -> Path:
    pics = Path.home() / "Pictures" / "Nos souvenirs"
    if (Path.home() / "Pictures").exists():
        return pics
    return Path.home() / "Images" / "Nos souvenirs"


def send_windows_toast(title: str, message: str) -> None:
    """Affiche une vraie notification Windows 11 Toast (silencieux si hors Windows)."""
    if os.name != "nt":
        return
    safe_title = title.replace("'", "''").replace("\n", " ")[:120]
    safe_msg = message.replace("'", "''").replace("\r", "").replace("\n", " ")[:240]
    ps_script = (
        "[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null; "
        "[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null; "
        f"$xml = '<toast><visual><binding template=\"ToastGeneric\"><text>{safe_title}</text><text>{safe_msg}</text></binding></visual></toast>'; "
        "$doc = New-Object Windows.Data.Xml.Dom.XmlDocument; $doc.LoadXml($xml); "
        "$toast = New-Object Windows.UI.Notifications.ToastNotification $doc; "
        "[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier('Toi & moi').Show($toast)"
    )
    try:
        subprocess.Popen(
            ["powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command", ps_script],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
        )
    except Exception:
        pass


def apply_windows_wallpaper(image_path: Path) -> bool:
    """Applique réellement le fond d'écran sur Windows 11 via user32.SystemParametersInfoW."""
    if os.name != "nt" or not image_path.is_file():
        return False
    SPI_SETDESKWALLPAPER = 0x0014
    SPIF_UPDATEINIFILE = 0x01
    SPIF_SENDWININICHANGE = 0x02
    try:
        res = ctypes.windll.user32.SystemParametersInfoW(
            SPI_SETDESKWALLPAPER,
            0,
            str(image_path.resolve()),
            SPIF_UPDATEINIFILE | SPIF_SENDWININICHANGE,
        )
        return bool(res)
    except Exception:
        return False


def launch_windows_action(action: str, souvenirs_dir: Optional[Path] = None) -> Dict[str, Any]:
    """Lance les applications natives Windows 11 ou actions de session depuis le Menu Démarrer Fluent."""
    if os.name != "nt":
        return {"ok": False, "error": "Actions Windows 11 disponibles uniquement sous Windows."}

    creation = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    act = action.strip().lower()
    try:
        if act == "browser":
            os.startfile("https://www.google.com")  # type: ignore[attr-defined]
        elif act == "files":
            subprocess.Popen(["explorer.exe"], creationflags=creation)
        elif act == "souvenirs":
            target = souvenirs_dir or get_windows_souvenirs_dir()
            target.mkdir(parents=True, exist_ok=True)
            subprocess.Popen(["explorer.exe", str(target)], creationflags=creation)
        elif act == "terminal":
            try:
                subprocess.Popen(["wt.exe"], creationflags=creation)
            except FileNotFoundError:
                subprocess.Popen(["powershell.exe"])
        elif act == "music":
            os.startfile("mswindowsmusic:")  # type: ignore[attr-defined]
        elif act == "photos":
            os.startfile("ms-photos:")  # type: ignore[attr-defined]
        elif act == "settings":
            os.startfile("ms-settings:")  # type: ignore[attr-defined]
        elif act == "lock":
            ctypes.windll.user32.LockWorkStation()
        elif act == "sleep":
            ctypes.windll.powrprof.SetSuspendState(0, 1, 0)
        elif act == "media_play_pause":
            # Simule la touche multimédia VK_MEDIA_PLAY_PAUSE (0xB3)
            ctypes.windll.user32.keybd_event(0xB3, 0, 0, 0)
            ctypes.windll.user32.keybd_event(0xB3, 0, 2, 0)
        elif act == "media_next":
            ctypes.windll.user32.keybd_event(0xB0, 0, 0, 0)
            ctypes.windll.user32.keybd_event(0xB0, 0, 2, 0)
        elif act == "media_prev":
            ctypes.windll.user32.keybd_event(0xB1, 0, 0, 0)
            ctypes.windll.user32.keybd_event(0xB1, 0, 2, 0)
        else:
            return {"ok": False, "error": f"Action inconnue : {act}"}
        return {"ok": True, "action": act}
    except Exception as exc:
        return {"ok": False, "error": str(exc)}


def _hex(rgb: Tuple[int, int, int]) -> str:
    return f"#{rgb[0]:02X}{rgb[1]:02X}{rgb[2]:02X}"


def _hsv_rgb255(h: float, s: float, v: float) -> Tuple[int, int, int]:
    r, g, b = colorsys.hsv_to_rgb(h % 1.0, max(0.0, min(1.0, s)), max(0.0, min(1.0, v)))
    return int(round(r * 255)), int(round(g * 255)), int(round(b * 255))


def default_fluent_palette() -> Dict[str, str]:
    return {
        "cardBg": "#211926",
        "cardBgAlt": "#281E30",
        "cardBorder": "#483752",
        "pillBg": "#352840",
        "pillHover": "#433250",
        "accent": "#F2B8CC",
        "accentHover": "#F7CADB",
        "accentText": "#231826",
        "textPrimary": "#FAF5F7",
        "textSecondary": "#C4AEBA",
        "windowBg": "#1C1522",
    }


def extract_palette_from_photo(img_path: Path) -> Dict[str, str]:
    """Extrait une palette Fluent Mica adaptative depuis une photo (Pillow)."""
    try:
        from PIL import Image

        im = Image.open(img_path).convert("RGB").resize((96, 96))
        quant = im.quantize(colors=8, method=Image.Quantize.MEDIANCUT).convert("RGB")
        colors = quant.getcolors(96 * 96) or []
        colors.sort(key=lambda x: x[0], reverse=True)

        best_hue = 0.92
        best_score = -1.0
        for count, (r, g, b) in colors:
            h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            score = count * (0.35 + s * 1.6) * (0.4 + v)
            if score > best_score and v > 0.12:
                best_score = score
                best_hue = h

        return {
            "cardBg": _hex(_hsv_rgb255(best_hue, 0.26, 0.14)),
            "cardBgAlt": _hex(_hsv_rgb255(best_hue, 0.28, 0.18)),
            "cardBorder": _hex(_hsv_rgb255(best_hue, 0.30, 0.30)),
            "pillBg": _hex(_hsv_rgb255(best_hue, 0.30, 0.23)),
            "pillHover": _hex(_hsv_rgb255(best_hue, 0.30, 0.28)),
            "accent": _hex(_hsv_rgb255(best_hue, 0.32, 0.93)),
            "accentHover": _hex(_hsv_rgb255(best_hue, 0.36, 0.97)),
            "accentText": _hex(_hsv_rgb255(best_hue, 0.32, 0.14)),
            "textPrimary": "#FAF5F7",
            "textSecondary": _hex(_hsv_rgb255(best_hue, 0.14, 0.76)),
            "windowBg": _hex(_hsv_rgb255(best_hue, 0.28, 0.11)),
        }
    except Exception:
        return default_fluent_palette()


def generate_and_apply_windows_wallpaper(
    mode: str,
    photos: List[Dict[str, Any]],
    data_dir: Path,
    default_illus_path: Optional[Path] = None,
) -> Dict[str, Any]:
    """
    Génère le fond Windows 11 (Illustration / Duo J1+J2 / Mosaïque) et l'applique via Win32 API.
    Retourne la nouvelle palette adaptative pour recolorer le bureau Fluent en temps réel.
    """
    data_dir.mkdir(parents=True, exist_ok=True)
    p1 = [Path(p["localPath"]) for p in photos if p.get("owner") == "p1" and Path(p.get("localPath", "")).is_file()]
    p2 = [Path(p["localPath"]) for p in photos if p.get("owner") != "p1" and Path(p.get("localPath", "")).is_file()]

    if mode == "illustration" or (not p1 and not p2):
        pal = default_fluent_palette()
        applied = False
        if default_illus_path and default_illus_path.is_file():
            applied = apply_windows_wallpaper(default_illus_path)
        return {"mode": "illustration", "palette": pal, "applied": applied}

    try:
        from PIL import Image, ImageOps

        W, H = 1920, 1080
        stamp = int(time.time() * 1000)

        if mode == "duo":
            left_img = p1[0] if p1 else p2[0]
            right_img = p2[0] if p2 else (p1[1] if len(p1) > 1 else p1[0])
            pal = extract_palette_from_photo(right_img if p2 else left_img)

            img1 = ImageOps.fit(Image.open(left_img).convert("RGBA"), (W // 2 + 120, H), method=Image.Resampling.LANCZOS)
            img2 = ImageOps.fit(Image.open(right_img).convert("RGBA"), (W // 2 + 120, H), method=Image.Resampling.LANCZOS)
            canvas = Image.new("RGBA", (W, H), (28, 21, 34, 255))
            canvas.paste(img1, (0, 0))

            blend_w = 240
            mask = Image.new("L", img2.size, 255)
            grad = Image.linear_gradient("L").rotate(90, expand=True).resize((blend_w, H), Image.Resampling.BILINEAR)
            mask.paste(grad, (0, 0))
            canvas.paste(img2, (W // 2 - 120, 0), mask)

            tint = Image.new("RGBA", (W, H), (28, 21, 34, 120))
            out_path = data_dir / f"win11-wallpaper-duo-{stamp}.jpg"
            Image.alpha_composite(canvas, tint).convert("RGB").save(out_path, "JPEG", quality=92)
        else:
            all_imgs: List[Path] = []
            for i in range(max(len(p1), len(p2))):
                if i < len(p1):
                    all_imgs.append(p1[i])
                if i < len(p2):
                    all_imgs.append(p2[i])
            pal = extract_palette_from_photo(all_imgs[0])

            cols, rows = 3, 2
            cw, ch = W // cols, H // rows
            canvas = Image.new("RGBA", (W, H), (28, 21, 34, 255))
            for i in range(cols * rows):
                tile = ImageOps.fit(Image.open(all_imgs[i % len(all_imgs)]).convert("RGBA"), (cw, ch), method=Image.Resampling.LANCZOS)
                canvas.paste(tile, ((i % cols) * cw, (i // cols) * ch))
            tint = Image.new("RGBA", (W, H), (28, 21, 34, 128))
            out_path = data_dir / f"win11-wallpaper-mosaic-{stamp}.jpg"
            Image.alpha_composite(canvas, tint).convert("RGB").save(out_path, "JPEG", quality=92)

        # Nettoyage des anciens fonds générés
        for old in data_dir.glob("win11-wallpaper-*.jpg"):
            if old.resolve() != out_path.resolve():
                old.unlink(missing_ok=True)

        applied = apply_windows_wallpaper(out_path)
        return {"mode": mode, "palette": pal, "applied": applied, "wallpaperPath": str(out_path)}
    except Exception:
        return {"mode": mode, "palette": default_fluent_palette(), "applied": False}
