#!/usr/bin/env python3
"""
Verrouille hors-ligne (pendant l'arrêt bref de plasmashell) la géométrie exacte
des 4 widgets 'Toi & moi' dans ~/.config/plasma-org.kde.plasma.desktop-appletsrc,
active org.kde.desktopcontainment (zéro icônes bureau sur Notre espace), et lie
Alt+F1 / touche Windows (Meta) exclusivement à org.babe.toiEtMoi.launcher.
"""

from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Dict, Tuple


def snap16(val: float) -> int:
    return max(16, int(round(val / 16.0) * 16))


def detect_screen_resolution() -> Tuple[int, int]:
    # 1. kscreen-doctor (Wayland / KDE Plasma 6)
    try:
        out = subprocess.check_output(["kscreen-doctor", "-o"], text=True, stderr=subprocess.DEVNULL, timeout=3)
        clean = re.sub(r"\x1b\[[0-9;]*m", "", out)
        # Cherche Geometry: 0,0 1920x1080 (taille logique exacte utilisée par Plasma !)
        m = re.search(r"Geometry:\s*\d+,\d+\s+(\d+)x(\d+)", clean)
        if m:
            return int(m.group(1)), int(m.group(2))
        m2 = re.search(r"(\d{3,5})x(\d{3,5})\*", clean)
        if m2:
            return int(m2.group(1)), int(m2.group(2))
    except Exception:
        pass

    # 2. xrandr
    try:
        out = subprocess.check_output(["xrandr", "--current"], text=True, stderr=subprocess.DEVNULL, timeout=3)
        m = re.search(r"current\s+(\d+)\s*x\s*(\d+)", out)
        if m:
            return int(m.group(1)), int(m.group(2))
    except Exception:
        pass

    return 1920, 1080


def compute_maquette_geometries(W: int, H: int) -> Dict[str, Tuple[int, int, int, int]]:
    left_x = snap16(W * 0.035)
    right_edge = snap16(W * 0.952)
    header_y = snap16(H * 0.042)
    header_h = snap16(H * 0.192)
    header_w = snap16(right_edge - left_x)

    cards_top_y = max(header_y + header_h + 16, snap16(H * 0.268))
    cards_bottom_y = snap16(H - 88)
    cards_total_h = max(320, cards_bottom_y - cards_top_y)

    left_w = snap16(W * 0.542)
    right_w = snap16(W * 0.256)
    right_x = snap16(right_edge - right_w)

    gap_y = 32
    music_h = max(96, snap16(cards_total_h * 0.215))
    photo_h = max(224, cards_total_h - music_h - gap_y)
    music_y = cards_top_y + photo_h + gap_y

    return {
        "org.babe.toiEtMoi.header": (left_x, header_y, header_w, header_h),
        "org.babe.toiEtMoi.morningmessage": (left_x, cards_top_y, left_w, cards_total_h),
        "org.babe.toiEtMoi.photoframe": (right_x, cards_top_y, right_w, photo_h),
        "org.babe.toiEtMoi.music": (right_x, music_y, right_w, music_h),
    }


def patch_appletsrc(config_home: Path, W: int, H: int) -> str:
    appletsrc = config_home / "plasma-org.kde.plasma.desktop-appletsrc"
    if not appletsrc.exists():
        return ""

    raw = appletsrc.read_text(encoding="utf-8", errors="ignore")
    lines = raw.splitlines()

    # Repère les IDs de conteneur et d'applets Toi & moi
    applet_Header = re.compile(r"^\[Containments\]\[(\d+)\]\[Applets\]\[(\d+)\]$")
    containment_Header = re.compile(r"^\[Containments\]\[(\d+)\]$")

    current_section = ""
    containment_plugins: Dict[str, str] = {}
    applet_plugins: Dict[Tuple[str, str], str] = {}
    launcher_applet_id = ""

    for line in lines:
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            current_section = s
            continue
        if s.startswith("plugin="):
            plugin_val = s.split("=", 1)[1].strip()
            mc = containment_Header.match(current_section)
            if mc:
                containment_plugins[mc.group(1)] = plugin_val
            ma = applet_Header.match(current_section)
            if ma:
                containment_id, applet_id = ma.group(1), ma.group(2)
                applet_plugins[(containment_id, applet_id)] = plugin_val
                if plugin_val == "org.babe.toiEtMoi.launcher":
                    launcher_applet_id = applet_id

    geoms = compute_maquette_geometries(W, H)

    # Trouve les conteneurs bureau contenant nos widgets
    desktop_geom_strings: Dict[str, str] = {}
    for (cid, aid), plug in applet_plugins.items():
        if plug in geoms:
            x, y, w, h = geoms[plug]
            spec = f"Applet-{aid}:{x},{y},{w},{h},0"
            desktop_geom_strings.setdefault(cid, "")
            desktop_geom_strings[cid] = (desktop_geom_strings[cid] + " " + spec).strip()

    # Passe org.kde.plasma.folder -> org.kde.desktopcontainment sur les bureaux Toi & moi
    new_lines = []
    current_section = ""
    injected_general_for: set[str] = set()

    for line in lines:
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            current_section = s
            new_lines.append(line)
            for cid, gstr in desktop_geom_strings.items():
                if current_section == f"[Containments][{cid}][General]":
                    injected_general_for.add(cid)
                    new_lines.append(f"ItemGeometries-{W}x{H}={gstr}")
                    new_lines.append(f"ItemGeometriesHorizontal={gstr}")
            continue

        mc = containment_Header.match(current_section)
        if mc and mc.group(1) in desktop_geom_strings and s.startswith("plugin=org.kde.plasma.folder"):
            new_lines.append("plugin=org.kde.desktopcontainment")
            continue

        # Évite les doublons d'ItemGeometries sur nos bureaux
        is_target_general = any(current_section == f"[Containments][{cid}][General]" for cid in desktop_geom_strings)
        if is_target_general and s.startswith("ItemGeometries"):
            continue

        new_lines.append(line)

    for cid, gstr in desktop_geom_strings.items():
        if cid not in injected_general_for:
            new_lines.append("")
            new_lines.append(f"[Containments][{cid}][General]")
            new_lines.append(f"ItemGeometries-{W}x{H}={gstr}")
            new_lines.append(f"ItemGeometriesHorizontal={gstr}")

    appletsrc.write_text("\n".join(new_lines) + "\n", encoding="utf-8")
    return launcher_applet_id


def patch_shortcuts_for_meta_key(config_home: Path, launcher_applet_id: str) -> None:
    if not launcher_applet_id:
        return

    kglobal = config_home / "kglobalshortcutsrc"
    if not kglobal.exists():
        return

    raw = kglobal.read_text(encoding="utf-8", errors="ignore")
    out_lines = []
    in_plasmashell = False
    wrote_target = False
    target_key = f"activate widget {launcher_applet_id}"

    for line in raw.splitlines():
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            if in_plasmashell and not wrote_target:
                out_lines.append(f"{target_key}=Alt+F1,Alt+F1,Activer le composant graphique Menu KDE · Toi & moi")
                wrote_target = True
            in_plasmashell = s == "[plasmashell]"
            out_lines.append(line)
            continue

        if in_plasmashell and s.startswith("activate widget "):
            k = s.split("=", 1)[0].strip()
            if k == target_key:
                out_lines.append(f"{target_key}=Alt+F1,Alt+F1,Activer le composant graphique Menu KDE · Toi & moi")
                wrote_target = True
            else:
                # Libère Alt+F1 des anciens widgets Kickoff supprimés
                rhs = s.split("=", 1)[1]
                cleaned = re.sub(r"\bAlt\+F1\b", "none", rhs)
                out_lines.append(f"{k}={cleaned}")
            continue

        out_lines.append(line)

    if in_plasmashell and not wrote_target:
        out_lines.append(f"{target_key}=Alt+F1,Alt+F1,Activer le composant graphique Menu KDE · Toi & moi")

    kglobal.write_text("\n".join(out_lines) + "\n", encoding="utf-8")


def main() -> int:
    config_home = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
    W, H = detect_screen_resolution()
    launcher_id = patch_appletsrc(config_home, W, H)
    patch_shortcuts_for_meta_key(config_home, launcher_id)
    print(f"[Toi & moi] Cadrage verrouillé pour {W}x{H} (launcher id={launcher_id or 'auto'})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
