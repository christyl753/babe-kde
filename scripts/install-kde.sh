#!/usr/bin/env bash
# =============================================================================
# Installation complète "Toi & moi · Notre petit univers" (KDE Plasma 6)
# - Installe les vraies polices (Playfair Display & Inter)
# - Applique le thème SVG sombre ToiEtMoi, les couleurs et le fond d'écran 4K
# - Installe les 6 Plasmoids natifs (Launcher, Dock, Header, Morning, Photo, Music)
# - Compile et sert localement la Web App Mobile Compagnon via babe-kde-syncd (:8765)
# - Configure KWin : 2 bureaux ("01 Notre espace" dédié + "02" libre) & touche Windows/Meta
# - Applique et verrouille automatiquement le cadrage exact selon la résolution d'écran
# =============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BABE_DIR="$DATA_HOME/babe-kde"
SOUVENIRS_DIR="$HOME/Images/Nos souvenirs"

KWRITECONFIG="kwriteconfig6"
command -v kwriteconfig6 >/dev/null 2>&1 || KWRITECONFIG="kwriteconfig5"

QDBUS_BIN="qdbus-qt6"
command -v qdbus-qt6 >/dev/null 2>&1 || QDBUS_BIN="qdbus"

echo "╭──────────────────────────────────────────────────────────────╮"
echo "│   ♡ Installation KDE Plasma 6 — Toi & moi · Notre univers    │"
echo "╰──────────────────────────────────────────────────────────────╯"

# 1. Utilitaires système recommandés sur Nobara / Fedora
if command -v dnf >/dev/null 2>&1; then
    MISSING_PKGS=()
    command -v playerctl >/dev/null 2>&1 || MISSING_PKGS+=("playerctl")
    command -v notify-send >/dev/null 2>&1 || MISSING_PKGS+=("libnotify")
    if [ ${#MISSING_PKGS[@]} -gt 0 ]; then
        echo "→ Installation des utilitaires manquants (${MISSING_PKGS[*]})..."
        sudo dnf install -y "${MISSING_PKGS[@]}" || true
    fi
fi

# 2. Téléchargement et activation réelle de la police éditoriale Playfair Display
echo "→ Installation de la typographie Playfair Display..."
FONT_DIR="$DATA_HOME/fonts/toi-et-moi"
mkdir -p "$FONT_DIR"
if ! fc-list : family | grep -qi "Playfair Display"; then
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "https://raw.githubusercontent.com/google/fonts/main/ofl/playfairdisplay/PlayfairDisplay%5Bwght%5D.ttf" \
            -o "$FONT_DIR/PlayfairDisplay-Variable.ttf" || true
        curl -fsSL "https://raw.githubusercontent.com/google/fonts/main/ofl/playfairdisplay/PlayfairDisplay-Italic%5Bwght%5D.ttf" \
            -o "$FONT_DIR/PlayfairDisplay-Italic-Variable.ttf" || true
    fi
fi
fc-cache -f "$FONT_DIR" >/dev/null 2>&1 || true

# 3. Installation du thème de couleurs, du vrai thème Plasma SVG et du fond d'écran 4K
echo "→ Installation du thème Plasma SVG 'ToiEtMoi' et du fond d'écran..."
mkdir -p "$DATA_HOME/color-schemes" "$DATA_HOME/plasma/desktoptheme/ToiEtMoi" "$DATA_HOME/wallpapers/NotrePetitUnivers" "$BABE_DIR/empty-desktop"
cp -f "$REPO_ROOT/kde-theme/colors/ToiEtMoi.colors" "$DATA_HOME/color-schemes/ToiEtMoi.colors"
rm -rf "$DATA_HOME/plasma/desktoptheme/ToiEtMoi/"*
cp -rf "$REPO_ROOT/kde-theme/plasma/desktoptheme/ToiEtMoi/"* "$DATA_HOME/plasma/desktoptheme/ToiEtMoi/"
cp -rf "$REPO_ROOT/kde-theme/wallpapers/NotrePetitUnivers/"* "$DATA_HOME/wallpapers/NotrePetitUnivers/"

command -v plasma-apply-colorscheme >/dev/null 2>&1 && plasma-apply-colorscheme ToiEtMoi >/dev/null 2>&1 || true
command -v plasma-apply-desktoptheme >/dev/null 2>&1 && plasma-apply-desktoptheme ToiEtMoi >/dev/null 2>&1 || true
"$KWRITECONFIG" --file plasmarc --group Theme --key name "ToiEtMoi" || true

# 4. Installation propre des 6 Plasmoids KDE Plasma 6
echo "→ Installation des 6 Plasmoids KDE Plasma 6..."
PLASMOID_DIR="$DATA_HOME/plasma/plasmoids"
mkdir -p "$PLASMOID_DIR"

PLASMOIDS=(
    "org.babe.toiEtMoi.launcher"
    "org.babe.toiEtMoi.dock"
    "org.babe.toiEtMoi.photoframe"
    "org.babe.toiEtMoi.morningmessage"
    "org.babe.toiEtMoi.header"
    "org.babe.toiEtMoi.music"
)

for pid in "${PLASMOIDS[@]}"; do
    SRC="$REPO_ROOT/plasmoids/$pid"
    DEST="$PLASMOID_DIR/$pid"
    rm -rf "$DEST"
    if command -v kpackagetool6 >/dev/null 2>&1; then
        kpackagetool6 -t Plasma/Applet -r "$pid" >/dev/null 2>&1 || true
        kpackagetool6 -t Plasma/Applet -i "$SRC" >/dev/null 2>&1 || cp -rf "$SRC" "$DEST"
    else
        cp -rf "$SRC" "$DEST"
    fi
    echo "  ✓ $pid"
done

# 5. Déploiement de la Web App Mobile Compagnon dans ~/.local/share/babe-kde/www
echo "→ Déploiement de l'application mobile compagnon..."
mkdir -p "$BABE_DIR/bin" "$BABE_DIR/www" "$SOUVENIRS_DIR"
cp -f "$REPO_ROOT/sync-daemon/static/index.html" "$BABE_DIR/www/index.html"
if command -v npm >/dev/null 2>&1; then
    if (
        cd "$REPO_ROOT/companion-app"
        [ -d node_modules ] || npm install --no-audit --no-fund >/dev/null 2>&1
        npm run build >/dev/null 2>&1
    ); then
        rm -rf "$BABE_DIR/www/"*
        cp -rf "$REPO_ROOT/companion-app/dist/"* "$BABE_DIR/www/"
    fi
fi
echo "  ✓ Application mobile prête sur le port 8765"

# 6. Démon local babe-kde-syncd (API + Serveur PWA + Planificateur 07:30)
cp -f "$REPO_ROOT/sync-daemon/babe_kde_syncd.py" "$BABE_DIR/bin/babe_kde_syncd.py"
cp -f "$REPO_ROOT/sync-daemon/cloud_sync.py" "$BABE_DIR/bin/cloud_sync.py"
chmod +x "$BABE_DIR/bin/babe_kde_syncd.py" "$BABE_DIR/bin/cloud_sync.py"

PAIR_CODE="${BABE_PAIRING_CODE:-TOI-MOI-2711}"
python3 - <<EOF
import sys
sys.path.insert(0, "$BABE_DIR/bin")
from babe_kde_syncd import BabeKdeStateManager
BabeKdeStateManager(pairing_code="$PAIR_CODE")
EOF

mkdir -p "$CONFIG_HOME/systemd/user"
cp -f "$REPO_ROOT/sync-daemon/babe-kde-syncd.service" "$CONFIG_HOME/systemd/user/babe-kde-syncd.service"
if command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload || true
    systemctl --user enable --now babe-kde-syncd.service || true
    systemctl --user restart babe-kde-syncd.service || true
fi

# 7. Configuration KWin : 2 Bureaux virtuels ("Notre espace" + "02") & Touche Windows (Meta)
echo "→ Configuration des bureaux virtuels KWin (01 Notre espace / 02) et touche Windows..."
"$KWRITECONFIG" --file kwinrc --group Desktops --key Number 2 || true
"$KWRITECONFIG" --file kwinrc --group Desktops --key Rows 1 || true
"$KWRITECONFIG" --file kwinrc --group Desktops --key Name_1 "Notre espace" || true
"$KWRITECONFIG" --file kwinrc --group Desktops --key Name_2 "02" || true
"$KWRITECONFIG" --file kwinrc --group ModifierOnlyShortcuts --key Meta "org.kde.plasmashell,/PlasmaShell,org.kde.PlasmaShell,activateLauncherMenu" || true

# 8. Application automatique de la disposition exacte et verrouillage du cadrage
if "$QDBUS_BIN" org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; then
    echo "→ Application automatique de la mise en page 'Toi & moi'..."
    "$QDBUS_BIN" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$(cat "$REPO_ROOT/kde-theme/layout-script/apply-layout.js")" || true
    sleep 1

    # Arrêt propre de plasmashell pour verrouiller les coordonnées exactes sans réécriture mémoire
    if command -v kquitapp6 >/dev/null 2>&1; then
        kquitapp6 plasmashell >/dev/null 2>&1 || true
    else
        killall plasmashell >/dev/null 2>&1 || true
    fi
    sleep 1

    python3 "$REPO_ROOT/scripts/configure-plasma-exact.py" || true

    # Purge le cache SVG Plasma pour charger immédiatement les icônes vectorielles ToiEtMoi
    rm -f "$HOME/.cache/plasma_theme_ToiEtMoi"*.kcache "$HOME/.cache/icon-cache.kcache" 2>/dev/null || true

    # Recharge kglobalaccel pour que la touche Windows (Meta / Alt+F1) active immédiatement le nouveau menu
    if command -v systemctl >/dev/null 2>&1; then
        systemctl --user restart plasma-kglobalaccel.service >/dev/null 2>&1 || true
    fi
    "$QDBUS_BIN" org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
    "$QDBUS_BIN" org.kde.KWin /KWin setCurrentDesktop 1 >/dev/null 2>&1 || true

    if command -v systemctl >/dev/null 2>&1 && systemctl --user list-unit-files plasma-plasmashell.service >/dev/null 2>&1; then
        systemctl --user restart plasma-plasmashell.service || nohup plasmashell >/dev/null 2>&1 &
    else
        nohup plasmashell >/dev/null 2>&1 &
    fi

    if command -v plasma-apply-wallpaperimage >/dev/null 2>&1; then
        sleep 2
        plasma-apply-wallpaperimage "$DATA_HOME/wallpapers/NotrePetitUnivers/contents/images/3840x2160.png" >/dev/null 2>&1 || true
    fi
fi

echo ""
echo "╭──────────────────────────────────────────────────────────────╮"
echo "│   ✨ Bureau 'Toi & moi · Notre petit univers' prêt !         │"
echo "╰──────────────────────────────────────────────────────────────╯"
echo "• Bureau 01 « Notre espace » : cadré automatiquement selon ta maquette."
echo "• Bureau 02 : espace libre sans widgets ni icônes parasites pour tes fenêtres."
echo "• Touche Windows (Meta) : ouvre et ferme directement le menu « Toi & moi »."
echo "• Appareils reliés : clique sur « Relier nos appareils » pour scanner le QR code."
