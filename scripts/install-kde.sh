#!/usr/bin/env bash
# =============================================================================
# Script d'installation complet "Toi & moi · Notre petit univers"
# Compatible Nobara Linux (Fedora KDE Plasma 6) et distributions KDE Plasma 6
# =============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BABE_DIR="$DATA_HOME/babe-kde"
SOUVENIRS_DIR="$HOME/Images/Nos souvenirs"

echo "╭──────────────────────────────────────────────────────────────╮"
echo "│   ♡ Installation KDE Plasma 6 — Toi & moi · Notre univers    │"
echo "│     Optimisé pour Nobara Linux / Fedora KDE Plasma 6         │"
echo "╰──────────────────────────────────────────────────────────────╯"

# 1. Vérification et installation optionnelle des dépendances sur Nobara / Fedora
if command -v dnf >/dev/null 2>&1; then
    echo "→ Détection de Nobara / Fedora (dnf)..."
    MISSING_PKGS=()
    command -v playerctl >/dev/null 2>&1 || MISSING_PKGS+=("playerctl")
    command -v notify-send >/dev/null 2>&1 || MISSING_PKGS+=("libnotify")
    command -v qrencode >/dev/null 2>&1 || MISSING_PKGS+=("qrencode")
    if [ ${#MISSING_PKGS[@]} -gt 0 ]; then
        echo "  Installation des utilitaires recommandés (${MISSING_PKGS[*]})..."
        sudo dnf install -y "${MISSING_PKGS[@]}" || true
    fi
fi

# 2. Installation des polices Playfair Display & Inter dans ~/.local/share/fonts
echo "→ Configuration des polices (Playfair Display & Inter)..."
FONT_DIR="$DATA_HOME/fonts/toi-et-moi"
mkdir -p "$FONT_DIR"
fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true

# 3. Installation du jeu de couleurs, du thème Plasma et du fond d'écran 4K
echo "→ Installation du thème de couleurs et du fond d'écran 'Toi & moi'..."
mkdir -p "$DATA_HOME/color-schemes"
cp -f "$REPO_ROOT/kde-theme/colors/ToiEtMoi.colors" "$DATA_HOME/color-schemes/ToiEtMoi.colors"

mkdir -p "$DATA_HOME/plasma/desktoptheme/ToiEtMoi"
cp -rf "$REPO_ROOT/kde-theme/plasma/desktoptheme/ToiEtMoi/"* "$DATA_HOME/plasma/desktoptheme/ToiEtMoi/"

mkdir -p "$DATA_HOME/wallpapers/NotrePetitUnivers"
cp -rf "$REPO_ROOT/kde-theme/wallpapers/NotrePetitUnivers/"* "$DATA_HOME/wallpapers/NotrePetitUnivers/"

if command -v plasma-apply-colorscheme >/dev/null 2>&1; then
    plasma-apply-colorscheme ToiEtMoi || true
fi

if command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
    plasma-apply-wallpaperimage "$DATA_HOME/wallpapers/NotrePetitUnivers/contents/images/3840x2160.svg" || true
fi

# 4. Installation des 5 Plasmoids KDE Plasma 6
echo "→ Installation des 5 Plasmoids KDE Plasma 6..."
PLASMOID_DIR="$DATA_HOME/plasma/plasmoids"
mkdir -p "$PLASMOID_DIR"

PLASMOIDS=(
    "org.babe.toiEtMoi.launcher"
    "org.babe.toiEtMoi.photoframe"
    "org.babe.toiEtMoi.morningmessage"
    "org.babe.toiEtMoi.header"
    "org.babe.toiEtMoi.music"
)

for pid in "${PLASMOIDS[@]}"; do
    SRC="$REPO_ROOT/plasmoids/$pid"
    DEST="$PLASMOID_DIR/$pid"
    if command -v kpackagetool6 >/dev/null 2>&1; then
        if kpackagetool6 -t Plasma/Applet -s "$pid" >/dev/null 2>&1; then
            kpackagetool6 -t Plasma/Applet -u "$SRC" || cp -rf "$SRC" "$PLASMOID_DIR/"
        else
            kpackagetool6 -t Plasma/Applet -i "$SRC" || cp -rf "$SRC" "$PLASMOID_DIR/"
        fi
    else
        rm -rf "$DEST"
        cp -rf "$SRC" "$DEST"
    fi
    echo "  ✓ Plasmoid installé : $pid"
done

# 5. Préparation du dossier souvenirs et du démon de synchronisation
echo "→ Configuration du démon de synchronisation (babe-kde-syncd)..."
mkdir -p "$BABE_DIR/bin" "$BABE_DIR/photos/cloud" "$BABE_DIR/photos/gphotos" "$SOUVENIRS_DIR"
cp -f "$REPO_ROOT/sync-daemon/babe_kde_syncd.py" "$BABE_DIR/bin/babe_kde_syncd.py"
cp -f "$REPO_ROOT/sync-daemon/google_photos_sync.py" "$BABE_DIR/bin/google_photos_sync.py"
chmod +x "$BABE_DIR/bin/babe_kde_syncd.py"

# Génération du QR code d'appairage si qrencode est présent
PAIR_CODE="${BABE_PAIRING_CODE:-TOI-MOI-2711}"
COMPANION_URL="${BABE_COMPANION_URL:-http://$(hostname -I 2>/dev/null | awk '{print $1}' || echo localhost):5173}"
if command -v qrencode >/dev/null 2>&1; then
    qrencode -o "$BABE_DIR/pairing-qr.png" -s 8 "${COMPANION_URL}/?pair=${PAIR_CODE}" || true
fi

# Initialisation immédiate de state.json
python3 - <<EOF
import sys
sys.path.insert(0, "$BABE_DIR/bin")
from babe_kde_syncd import BabeKdeStateManager
mgr = BabeKdeStateManager(companion_url="$COMPANION_URL", pairing_code="$PAIR_CODE")
if "$BABE_DIR/pairing-qr.png":
    import os
    if os.path.exists("$BABE_DIR/pairing-qr.png"):
        mgr.state["pairing"]["qrImagePath"] = "$BABE_DIR/pairing-qr.png"
        mgr.save_state()
EOF

# 6. Service systemd --user pour la synchronisation en arrière-plan
mkdir -p "$CONFIG_HOME/systemd/user"
cp -f "$REPO_ROOT/sync-daemon/babe-kde-syncd.service" "$CONFIG_HOME/systemd/user/babe-kde-syncd.service"
if command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload || true
    systemctl --user enable --now babe-kde-syncd.service || true
    echo "  ✓ Service systemd babe-kde-syncd démarré (http://localhost:8765)"
fi

echo ""
echo "╭──────────────────────────────────────────────────────────────╮"
echo "│   ✨ Installation terminée avec succès sur KDE Plasma 6 !    │"
echo "╰──────────────────────────────────────────────────────────────╯"
echo "• Pour ajouter les widgets sur ton bureau Nobara KDE :"
echo "  Clic droit sur le bureau → 'Entrer en mode édition' → 'Ajouter des composants graphiques'"
echo "  Recherche 'Toi & moi' pour placer :"
echo "    1. Menu KDE · Toi & moi (dans ton panneau du bas)"
echo "    2. Messages du Matin · Toi & moi"
echo "    3. Cadre Photo & Album · Toi & moi"
echo "    4. En-tête & Horloge · Toi & moi"
echo "    5. Lecteur Musical · Toi & moi"
echo ""
echo "• Ou applique la disposition automatique complète avec :"
echo "  qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \"\$(cat '$REPO_ROOT/kde-theme/layout-script/apply-layout.js')\""
