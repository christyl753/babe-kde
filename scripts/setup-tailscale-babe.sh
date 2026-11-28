#!/usr/bin/env bash
set -euo pipefail

echo "=== Configuration Tailscale HTTPS pour Toi & moi (babe-kde) ==="

if ! command -v tailscale >/dev/null 2>&1; then
  echo "[1/4] Installation de Tailscale..."
  curl -fsSL https://tailscale.com/install.sh | sh
fi

echo "[2/4] Activation du service tailscaled..."
sudo systemctl enable --now tailscaled

if ! tailscale status >/dev/null 2>&1; then
  echo "[3/4] Connexion à ton compte Tailscale (ouvre le lien affiché dans ton navigateur)..."
  sudo tailscale up
fi

# Récupère le nom MagicDNS (ex: nobara.tailXXXX.ts.net) ou l'IP 100.x.y.z
TS_DNS=$(tailscale status --json | python3 -c 'import json,sys; d=json.load(sys.stdin); print((d.get("Self",{}).get("DNSName","") or "").rstrip("."))')
TS_IP=$(tailscale ip -4 | head -n1 | tr -d '[:space:]')

if [[ -n "$TS_DNS" ]]; then
  echo "[4/4] Activation de Tailscale Funnel HTTPS (https://${TS_DNS} -> http://127.0.0.1:8765)..."
  echo "      (Aucun VPN Tailscale à installer sur le téléphone de ta copine !)"
  if ! sudo tailscale funnel --bg 8765; then
    echo "Funnel non activé sur le compte, bascule sur Tailscale Serve privé..."
    sudo tailscale serve --bg 8765 || true
  fi
  TARGET_URL="https://${TS_DNS}"
else
  TARGET_URL="http://${TS_IP}:8765"
fi

# Régénère un code couple fort et enregistre l'URL Tailscale dans babe-kde-syncd
RESP=$(curl -fsS -X POST http://127.0.0.1:8765/api/remote-config \
  -H "Content-Type: application/json" \
  -d "{\"action\":\"regenerate_code\",\"mode\":\"custom\",\"customPublicUrl\":\"${TARGET_URL}\"}")

echo ""
echo "Configuration terminée !"
python3 -c 'import json,sys; p=json.loads(sys.argv[1]).get("pairing",{}); print("URL d'\''invitation :", p.get("companionUrl")); print("Code couple      :", p.get("code"))' "$RESP"
echo ""
echo "Sur le téléphone de ta copine :"
echo "  1. Installe uniquement ToiEtMoi.apk (aucune app Tailscale requise avec Funnel !)."
echo "  2. Ouvre Toi et Moi -> appuie sur « Scanner le QR Code du PC » -> c'est relié à vie."
