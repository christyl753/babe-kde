#!/usr/bin/env python3
"""Scanne les applications .desktop installées sur Linux/Nobara pour le menu KDE Toi & moi."""

import configparser
import glob
import json
import os
import shutil

dirs = [
    "/usr/share/applications",
    "/var/lib/flatpak/exports/share/applications",
    os.path.expanduser("~/.local/share/applications"),
]

seen = set()
apps = []

for d in dirs:
    for p in sorted(glob.glob(os.path.join(d, "*.desktop"))):
        bid = os.path.basename(p)[:-8]
        if bid in seen:
            continue
        cp = configparser.ConfigParser(interpolation=None)
        try:
            cp.read(p, encoding="utf-8")
            sec = cp["Desktop Entry"]
            if sec.get("Type") != "Application":
                continue
            if sec.get("NoDisplay", "").lower() == "true" or sec.get("Hidden", "").lower() == "true":
                continue
            name = sec.get("Name[fr]") or sec.get("Name", bid)
            sub = sec.get("GenericName[fr]") or sec.get("GenericName") or bid.split(".")[-1]
            icon = sec.get("Icon", "application-x-executable")
            seen.add(bid)
            apps.append({
                "title": name,
                "subtitle": sub,
                "desktopId": bid,
                "iconName": icon,
            })
        except Exception:
            pass

apps.sort(key=lambda x: x["title"].lower())

if shutil.which("firefox") or "firefox" in seen or "org.mozilla.firefox" in seen:
    browser = {"name": "Firefox", "cmd": "gtk-launch firefox || gtk-launch org.mozilla.firefox || firefox"}
elif "brave-browser" in seen or "com.brave.Browser" in seen or os.path.lexists("/usr/bin/brave-browser-stable"):
    browser = {"name": "Brave", "cmd": "gtk-launch brave-browser || gtk-launch com.brave.Browser || brave-browser-stable"}
else:
    browser = {"name": "Navigateur", "cmd": "xdg-open https://"}

if shutil.which("elisa") or "org.kde.elisa" in seen:
    music = {"name": "Elisa", "cmd": "gtk-launch org.kde.elisa || elisa"}
elif shutil.which("vlc") or "vlc" in seen:
    music = {"name": "VLC", "cmd": "gtk-launch vlc || vlc"}
else:
    music = {"name": "Lecteur", "cmd": "xdg-open ~/Musique"}

if shutil.which("gwenview"):
    photo = {"name": "Gwenview", "cmd": "gwenview"}
elif shutil.which("okular"):
    photo = {"name": "Okular", "cmd": "okular"}
else:
    photo = {"name": "Souvenirs", "cmd": f'xdg-open "{os.path.expanduser("~/Images/Nos souvenirs")}"'}

print(json.dumps({"browser": browser, "music": music, "photo": photo, "apps": apps}, ensure_ascii=False))
