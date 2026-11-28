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
from ctypes import wintypes
import hashlib
import json
import os
import re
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


def _parse_hex_rgb(accent_hex: str) -> Tuple[int, int, int]:
    clean = accent_hex.strip().lstrip("#")
    if len(clean) == 6:
        try:
            return int(clean[0:2], 16), int(clean[2:4], 16), int(clean[4:6], 16)
        except ValueError:
            pass
    return 234, 181, 202


def _build_windows_accent_palette(r: int, g: int, b: int) -> bytes:
    """Construit les 8 nuances RGBA (32 octets) : lumières roses + nuances prune sombre pour la barre Windows 11."""
    h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
    plum_s = max(0.28, min(0.55, s))
    shades_sv = [
        (s, min(1.0, v * 1.12)),
        (s, min(1.0, v * 1.04)),
        (s, v),
        (max(s, 0.30), max(0.24, v * 0.65)),
        (plum_s, 0.22),
        (plum_s, 0.17),
        (plum_s, 0.13),
        (plum_s, 0.09),
    ]
    buf = bytearray()
    for ss, sv in shades_sv:
        sr, sg, sb = _hsv_rgb255(h, ss, sv)
        buf.extend((sr, sg, sb, 0xFF))
    return bytes(buf)


def apply_windows11_system_theme(
    accent_hex: str = "#EAB5CA",
    wallpaper_path: Optional[Path] = None,
) -> bool:
    """
    Applique le vrai thème sombre Windows 11 + transparence Mica/Acrylic + barre centrée
    + coloration prune-rose de la barre des tâches & DWM synchronisée avec les photos.
    """
    if wallpaper_path and wallpaper_path.is_file():
        apply_windows_wallpaper(wallpaper_path)

    if os.name != "nt":
        return False

    try:
        import winreg  # type: ignore[import-not-found]

        r, g, b = _parse_hex_rgb(accent_hex)
        abgr_dword = (0xFF << 24) | (b << 16) | (g << 8) | r
        argb_dword = (0xC4 << 24) | (r << 16) | (g << 8) | b
        palette_bytes = _build_windows_accent_palette(r, g, b)

        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize") as k:
            winreg.SetValueEx(k, "AppsUseLightTheme", 0, winreg.REG_DWORD, 0)
            winreg.SetValueEx(k, "SystemUsesLightTheme", 0, winreg.REG_DWORD, 0)
            winreg.SetValueEx(k, "EnableTransparency", 0, winreg.REG_DWORD, 1)
            winreg.SetValueEx(k, "ColorPrevalence", 0, winreg.REG_DWORD, 1)

        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced") as k:
            winreg.SetValueEx(k, "TaskbarAl", 0, winreg.REG_DWORD, 1)

        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\DWM") as k:
            winreg.SetValueEx(k, "AccentColor", 0, winreg.REG_DWORD, abgr_dword)
            winreg.SetValueEx(k, "ColorizationColor", 0, winreg.REG_DWORD, argb_dword)
            winreg.SetValueEx(k, "ColorizationAfterglow", 0, winreg.REG_DWORD, argb_dword)
            winreg.SetValueEx(k, "EnableWindowColorization", 0, winreg.REG_DWORD, 1)
            winreg.SetValueEx(k, "ColorPrevalence", 0, winreg.REG_DWORD, 1)

        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Software\Microsoft\Windows\CurrentVersion\Explorer\Accent") as k:
            winreg.SetValueEx(k, "AccentColorMenu", 0, winreg.REG_DWORD, abgr_dword)
            winreg.SetValueEx(k, "StartColorMenu", 0, winreg.REG_DWORD, abgr_dword)
            winreg.SetValueEx(k, "AccentPalette", 0, winreg.REG_BINARY, palette_bytes)

        # Signatures 64 bits explicites pour diffuser correctement WM_SETTINGCHANGE
        HWND_BROADCAST = 0xFFFF
        WM_SETTINGCHANGE = 0x001A
        SMTO_ABORTIFHUNG = 0x0002
        user32 = ctypes.windll.user32
        user32.SendMessageTimeoutW.argtypes = [
            wintypes.HWND,
            wintypes.UINT,
            wintypes.WPARAM,
            wintypes.LPCWSTR,
            wintypes.UINT,
            wintypes.UINT,
            ctypes.POINTER(ctypes.c_ulong),
        ]
        user32.SendMessageTimeoutW.restype = ctypes.c_ssize_t
        res_dw = ctypes.c_ulong(0)
        for msg_param in ("ImmersiveColorSet", "WindowsThemeElement"):
            user32.SendMessageTimeoutW(
                HWND_BROADCAST, WM_SETTINGCHANGE, 0, msg_param, SMTO_ABORTIFHUNG, 1000, ctypes.byref(res_dw)
            )
        return True
    except Exception:
        return False


def generate_windows_theme_file(out_theme_path: Path, wallpaper_path: Path) -> Path:
    """Génère un vrai fichier .theme Windows 11 installable dans Personnalisation > Thèmes."""
    out_theme_path.parent.mkdir(parents=True, exist_ok=True)
    wp_str = str(wallpaper_path.resolve()) if wallpaper_path.exists() else str(wallpaper_path)
    content = f"""; Thème officiel Windows 11 — Toi & moi · Notre petit univers
[Theme]
DisplayName=Toi & moi · Notre petit univers
ThemeId={{9A7F2E14-4C3B-4A11-9E22-27112026BABA}}

[Control Panel\\Desktop]
Wallpaper={wp_str}
TileWallpaper=0
WallpaperStyle=10

[VisualStyles]
Path=%ResourceDir%\\Themes\\Aero\\Aero.msstyles
ColorStyle=NormalColor
Size=NormalSize
AutoColorization=0
ColorizationColor=0XC4EAB5CA
SystemMode=Dark
AppMode=Dark

[MasterThemeSelector]
MTSM=RJSPBS
"""
    out_theme_path.write_text(content, encoding="utf-8")
    return out_theme_path


def apply_windows_wallpaper(image_path: Path) -> bool:
    """Applique réellement le fond d'écran sur Windows 11 via registre + user32.SystemParametersInfoW (64 bits)."""
    if os.name != "nt" or not image_path.is_file():
        return False
    SPI_SETDESKWALLPAPER = 0x0014
    SPIF_UPDATEINIFILE = 0x01
    SPIF_SENDWININICHANGE = 0x02
    resolved_wp = str(image_path.resolve())
    try:
        import winreg  # type: ignore[import-not-found]

        with winreg.CreateKey(winreg.HKEY_CURRENT_USER, r"Control Panel\Desktop") as k:
            winreg.SetValueEx(k, "WallPaper", 0, winreg.REG_SZ, resolved_wp)
            winreg.SetValueEx(k, "WallpaperStyle", 0, winreg.REG_SZ, "10")
            winreg.SetValueEx(k, "TileWallpaper", 0, winreg.REG_SZ, "0")

        user32 = ctypes.windll.user32
        user32.SystemParametersInfoW.argtypes = [wintypes.UINT, wintypes.UINT, wintypes.LPCWSTR, wintypes.UINT]
        user32.SystemParametersInfoW.restype = wintypes.BOOL
        res = user32.SystemParametersInfoW(
            SPI_SETDESKWALLPAPER,
            0,
            resolved_wp,
            SPIF_UPDATEINIFILE | SPIF_SENDWININICHANGE,
        )
        return bool(res)
    except Exception:
        return False


_APPS_CACHE: Tuple[float, List[Dict[str, str]]] = (0.0, [])
_SKIP_SHORTCUT_RE = re.compile(r"(uninstall|désinstaller|readme|help|aide|manual|documentation|repair)", re.IGNORECASE)


def scan_windows_start_apps() -> List[Dict[str, str]]:
    """Recense les applications installées dans le Menu Démarrer Windows 11 (.lnk)."""
    global _APPS_CACHE
    if os.name != "nt":
        return []

    now = time.time()
    if _APPS_CACHE[1] and (now - _APPS_CACHE[0]) < 60.0:
        return _APPS_CACHE[1]

    roots: List[Path] = []
    appdata = os.environ.get("APPDATA")
    progdata = os.environ.get("ProgramData", r"C:\ProgramData")
    if appdata:
        roots.append(Path(appdata) / "Microsoft" / "Windows" / "Start Menu" / "Programs")
    if progdata:
        roots.append(Path(progdata) / "Microsoft" / "Windows" / "Start Menu" / "Programs")

    seen: set[str] = set()
    apps: List[Dict[str, str]] = []
    for root in roots:
        if not root.is_dir():
            continue
        for lnk in root.rglob("*.lnk"):
            stem = lnk.stem.strip()
            if not stem or _SKIP_SHORTCUT_RE.search(stem):
                continue
            key = stem.lower()
            if key in seen:
                continue
            seen.add(key)
            full_str = str(lnk.resolve())
            parent_name = lnk.parent.name if lnk.parent != root else "Application Windows"
            apps.append(
                {
                    "id": hashlib.sha1(full_str.encode("utf-8")).hexdigest()[:12],
                    "title": stem,
                    "subtitle": parent_name,
                    "lnkPath": full_str,
                }
            )

    apps.sort(key=lambda item: item["title"].lower())
    apps = apps[:180]
    _APPS_CACHE = (now, apps)
    return apps


def launch_windows_shortcut(app_id: str) -> Dict[str, Any]:
    """Lance de manière sécurisée une application Windows préalablement recensée dans scan_windows_start_apps()."""
    if os.name != "nt":
        return {"ok": False, "error": "Disponible uniquement sous Windows."}
    clean_id = app_id.strip()
    if not clean_id:
        return {"ok": False, "error": "Identifiant d'application manquant."}
    for entry in scan_windows_start_apps():
        if entry["id"] == clean_id and Path(entry["lnkPath"]).is_file():
            try:
                os.startfile(entry["lnkPath"])  # type: ignore[attr-defined]
                return {"ok": True, "title": entry["title"]}
            except Exception as exc:
                return {"ok": False, "error": str(exc)}
    return {"ok": False, "error": "Application introuvable dans le catalogue."}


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
        elif act == "volume_mute":
            ctypes.windll.user32.keybd_event(0xAD, 0, 0, 0)
            ctypes.windll.user32.keybd_event(0xAD, 0, 2, 0)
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
        applied = apply_windows11_system_theme(pal["accent"], default_illus_path)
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

        applied = apply_windows11_system_theme(pal["accent"], out_path)
        return {"mode": mode, "palette": pal, "applied": applied, "wallpaperPath": str(out_path)}
    except Exception:
        return {"mode": mode, "palette": default_fluent_palette(), "applied": False}
