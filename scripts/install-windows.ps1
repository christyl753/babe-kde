# =============================================================================
# Installation complète "Toi & moi · Notre petit univers" pour WINDOWS 11
# - Installe Pillow (fond adaptatif) et compile les interfaces Fluent & Mobile
# - Déploie le démon dans %LOCALAPPDATA%\ToiEtMoi (100% compatible ToiEtMoi.apk)
# - Crée le raccourci Bureau + Démarrage automatique Windows 11
# - Ouvre le pare-feu Windows local sur le port 8765 (profil Privé uniquement)
# =============================================================================
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$DataDir = Join-Path $env:LOCALAPPDATA "ToiEtMoi"
$BinDir = Join-Path $DataDir "bin"
$WwwDir = Join-Path $DataDir "www"
$DesktopWwwDir = Join-Path $DataDir "desktop-win11"

Write-Host "=== Installation Toi & moi · Windows 11 Fluent Edition ===" -ForegroundColor Magenta

New-Item -ItemType Directory -Force -Path $BinDir, $WwwDir, $DesktopWwwDir | Out-Null

# 1. Dépendance Python Pillow (pour les fonds Duo / Mosaïque + Palette Mica)
Write-Host "[1/5] Vérification de Python & Pillow..."
python -m pip install --quiet pillow | Out-Null

# 2. Compilation de l'interface Bureau Windows 11 Fluent (windows-desktop)
Write-Host "[2/5] Compilation de l'interface Bureau Windows 11 Fluent..."
Push-Location (Join-Path $RepoRoot "windows-desktop")
if (-not (Test-Path "node_modules")) { npm install --no-audit --no-fund | Out-Null }
npm run build | Out-Null
Copy-Item -Path "dist\*" -Destination $DesktopWwwDir -Recurse -Force
Pop-Location

# 3. Compilation de la PWA Mobile Compagnon (companion-app)
Write-Host "[3/5] Compilation de la Web App Mobile Compagnon..."
Push-Location (Join-Path $RepoRoot "companion-app")
if (-not (Test-Path "node_modules")) { npm install --no-audit --no-fund | Out-Null }
npm run build | Out-Null
Copy-Item -Path "dist\*" -Destination $WwwDir -Recurse -Force
Pop-Location

# 4. Déploiement du démon Windows 11 & génération d'un code couple fort
Write-Host "[4/5] Déploiement du démon de synchronisation (port 8765)..."
Copy-Item (Join-Path $RepoRoot "sync-daemon\babe_kde_syncd.py") $BinDir -Force
Copy-Item (Join-Path $RepoRoot "sync-daemon\windows_bridge.py") $BinDir -Force

# Regle pare-feu Windows (reseau Prive uniquement, executee seulement si terminal Administrateur)
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    $rule = Get-NetFirewallRule -DisplayName "Toi et moi Sync Daemon (8765)" -ErrorAction SilentlyContinue
    if (-not $rule) {
        New-NetFirewallRule -DisplayName "Toi et moi Sync Daemon (8765)" -Direction Inbound -Protocol TCP -LocalPort 8765 -Action Allow -Profile Private | Out-Null
    }
} else {
    Write-Host "  (Info : pare-feu Wi-Fi local ignore sans droits Admin ; localhost, Tailscale et Tunnel HTTPS fonctionnent sans Admin)" -ForegroundColor Yellow
}

# 5. Création des raccourcis Bureau + Démarrage automatique Windows 11
Write-Host "[5/5] Création du raccourci Bureau & Démarrage automatique..."
$LaunchScript = Join-Path $RepoRoot "scripts\launch-windows.ps1"
$WshShell = New-Object -ComObject WScript.Shell

$DesktopShortcut = $WshShell.CreateShortcut((Join-Path ([Environment]::GetFolderPath("Desktop")) "Toi & moi (Windows 11).lnk"))
$DesktopShortcut.TargetPath = "powershell.exe"
$DesktopShortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$LaunchScript`""
$DesktopShortcut.WorkingDirectory = $RepoRoot
$DesktopShortcut.Save()

$StartupShortcut = $WshShell.CreateShortcut((Join-Path ([Environment]::GetFolderPath("Startup")) "Toi & moi Daemon.lnk"))
$StartupShortcut.TargetPath = "pythonw.exe"
$StartupShortcut.Arguments = "`"$(Join-Path $BinDir 'babe_kde_syncd.py')`""
$StartupShortcut.WorkingDirectory = $BinDir
$StartupShortcut.Save()

Write-Host ""
Write-Host "Installation Windows 11 terminée !" -ForegroundColor Green
Write-Host "• Lance maintenant : .\scripts\launch-windows.ps1"
Write-Host "• Pour activer l'accès à distance HTTPS (Tailscale) avec ToiEtMoi.apk : .\scripts\setup-tailscale-windows.ps1"
