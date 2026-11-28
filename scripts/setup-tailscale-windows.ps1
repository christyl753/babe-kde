# =============================================================================
# Configuration Tailscale HTTPS sur Windows 11 pour ToiEtMoi.apk (Android)
# Active `tailscale serve --bg 8765`, génère un code secret haute entropie
# et affiche l'URL d'invitation HTTPS prête à coller dans l'APK Android.
# =============================================================================
$ErrorActionPreference = "Stop"

Write-Host "=== Configuration Tailscale HTTPS (Windows 11) pour Toi & moi ===" -ForegroundColor Magenta

if (-not (Get-Command tailscale -ErrorAction SilentlyContinue)) {
    Write-Host "Tailscale n'est pas installé. Installe-le via winget : winget install Tailscale.Tailscale" -ForegroundColor Yellow
    exit 1
}

$statusJson = tailscale status --json | ConvertFrom-Json
$tsDns = ($statusJson.Self.DNSName).TrimEnd('.')
$tsIp = (tailscale ip -4 | Select-Object -First 1).Trim()

if ($tsDns) {
    Write-Host "Activation de Tailscale Serve HTTPS (https://$tsDns -> http://127.0.0.1:8765)..."
    tailscale serve --bg 8765 | Out-Null
    $targetUrl = "https://$tsDns"
} else {
    $targetUrl = "http://${tsIp}:8765"
}

$body = @{
    action = "regenerate_code"
    mode = "custom"
    customPublicUrl = $targetUrl
} | ConvertTo-Json

$resp = Invoke-RestMethod -Uri "http://127.0.0.1:8765/api/remote-config" -Method Post -ContentType "application/json" -Body $body

Write-Host ""
Write-Host "Configuration Windows 11 <-> ToiEtMoi.apk terminée !" -ForegroundColor Green
Write-Host "URL d'invitation : $($resp.pairing.companionUrl)" -ForegroundColor Cyan
Write-Host "Code couple      : $($resp.pairing.code)" -ForegroundColor Cyan
Write-Host ""
Write-Host "Sur le téléphone de ta copine :"
Write-Host "  1. Installe Tailscale (Play Store) et connecte-la à ton réseau Tailscale."
Write-Host "  2. Installe releases/ToiEtMoi.apk et colle l'URL d'invitation ci-dessus dans « Lien & Aide »."
