#!/usr/bin/env bash
# =============================================================================
# Assistant CLI de configuration de l'instance à distance & génération du QR Code
# Chaque utilisateur qui clone le dépôt choisit son propre moyen de connexion
# (zéro frais partagés) et obtient immédiatement son lien + QR Code en terminal
# et dans le bouton KDE "Relier nos appareils".
# =============================================================================
set -euo pipefail

API_URL="http://127.0.0.1:8765/api/remote-config"

echo "╭──────────────────────────────────────────────────────────────────╮"
echo "│  ♡ Configuration de l'accès à distance — Toi & moi (KDE Plasma)  │"
echo "╰──────────────────────────────────────────────────────────────────╯"
echo ""
echo "Choisis comment ta partenaire se connectera pour t'envoyer des mots doux :"
echo "  1) Tunnel HTTPS gratuit en 1 clic (Cloudflare Quick Tunnel — sans compte)"
echo "  2) Cloud 24h/24 Personnel (Ton propre projet Supabase gratuit — fonctionne même PC éteint)"
echo "  3) URL personnalisée (Tailscale Funnel, Ngrok, VPS ou nom de domaine)"
echo "  4) Wi-Fi Local uniquement (Même réseau domestique)"
echo ""
read -rp "Ton choix [1-4] (défaut: 1) : " CHOICE
CHOICE="${CHOICE:-1}"

read -rp "Code secret couple (défaut: conserver le code actuel) : " PAIR_CODE

if [ "$CHOICE" = "1" ]; then
    if ! command -v cloudflared >/dev/null 2>&1; then
        echo "→ 'cloudflared' n'est pas installé (absent des dépôts Fedora par défaut)."
        echo "  Ajout du dépôt officiel Cloudflare puis installation via dnf..."
        if command -v dnf >/dev/null 2>&1; then
            sudo curl -fsSL https://pkg.cloudflare.com/cloudflared.repo -o /etc/yum.repos.d/cloudflared.repo || true
            sudo dnf install -y cloudflared || true
        fi
    fi
    echo "→ Démarrage du tunnel HTTPS public et génération du QR Code..."
    RESP=$(curl -sS -X POST "$API_URL" -H "Content-Type: application/json" \
        -d "{\"mode\":\"tunnel\",\"action\":\"start_tunnel\",\"pairingCode\":\"$PAIR_CODE\"}")
elif [ "$CHOICE" = "2" ]; then
    echo "→ Renseigne les identifiants de ton projet Supabase (après avoir exécuté supabase/schema.sql) :"
    read -rp "  Supabase Project URL (ex: https://xyz.supabase.co) : " SB_URL
    read -rp "  Supabase Anon Public Key (eyJ...) : " SB_KEY
    read -rp "  URL de la PWA hébergée (optionnel, ex: https://ton-pseudo.github.io/babe-kde) : " HOSTED_URL
    RESP=$(curl -sS -X POST "$API_URL" -H "Content-Type: application/json" \
        -d "{\"mode\":\"supabase\",\"pairingCode\":\"$PAIR_CODE\",\"supabaseUrl\":\"$SB_URL\",\"supabaseAnonKey\":\"$SB_KEY\",\"hostedCompanionBaseUrl\":\"$HOSTED_URL\"}")
elif [ "$CHOICE" = "3" ]; then
    read -rp "  Entre ton URL publique (ex: https://mon-pc.ts.net ou https://xxx.ngrok.app) : " CUSTOM_URL
    RESP=$(curl -sS -X POST "$API_URL" -H "Content-Type: application/json" \
        -d "{\"mode\":\"custom\",\"pairingCode\":\"$PAIR_CODE\",\"customPublicUrl\":\"$CUSTOM_URL\"}")
else
    RESP=$(curl -sS -X POST "$API_URL" -H "Content-Type: application/json" \
        -d "{\"mode\":\"lan\",\"pairingCode\":\"$PAIR_CODE\"}")
fi

QR_URL=$(python3 -c "import sys, json; d=json.loads(sys.stdin.read()); print(d.get('pairing',{}).get('companionUrl',''))" <<< "$RESP")
FINAL_CODE=$(python3 -c "import sys, json; d=json.loads(sys.stdin.read()); print(d.get('pairing',{}).get('code',''))" <<< "$RESP")
TUNNEL_ERR=$(python3 -c "import sys, json; d=json.loads(sys.stdin.read()); print(d.get('pairing',{}).get('tunnelError',''))" <<< "$RESP")

if [ -n "$TUNNEL_ERR" ]; then
    echo "⚠️  $TUNNEL_ERR"
fi

echo ""
echo "╭──────────────────────────────────────────────────────────────────╮"
echo "│  ✨ Configuration active & synchronisée avec ton bureau KDE !    │"
echo "╰──────────────────────────────────────────────────────────────────╯"
echo "• Code couple : $FINAL_CODE"
echo "• Lien direct à envoyer à ta petite amie :"
echo "  $QR_URL"
echo ""

if command -v qrencode >/dev/null 2>&1 && [ -n "$QR_URL" ]; then
    echo "• Scanne ce QR Code (ou clique sur « Relier nos appareils » sur ton bureau KDE) :"
    qrencode -t ANSIUTF8 "$QR_URL" || true
fi
