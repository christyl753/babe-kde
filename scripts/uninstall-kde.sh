#!/usr/bin/env bash
set -euo pipefail

DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

echo "→ Désinstallation des composants KDE 'Toi & moi'..."

systemctl --user disable --now babe-kde-syncd.service 2>/dev/null || true
rm -f "$CONFIG_HOME/systemd/user/babe-kde-syncd.service"
systemctl --user daemon-reload 2>/dev/null || true

PLASMOIDS=(
    "org.babe.toiEtMoi.launcher"
    "org.babe.toiEtMoi.dock"
    "org.babe.toiEtMoi.photoframe"
    "org.babe.toiEtMoi.morningmessage"
    "org.babe.toiEtMoi.header"
    "org.babe.toiEtMoi.music"
)

for pid in "${PLASMOIDS[@]}"; do
    kpackagetool6 -t Plasma/Applet -r "$pid" 2>/dev/null || true
    rm -rf "$DATA_HOME/plasma/plasmoids/$pid"
done

rm -f "$DATA_HOME/color-schemes/ToiEtMoi.colors"
rm -rf "$DATA_HOME/plasma/desktoptheme/ToiEtMoi"
rm -rf "$DATA_HOME/wallpapers/NotrePetitUnivers"

echo "✓ Désinstallation terminée."
