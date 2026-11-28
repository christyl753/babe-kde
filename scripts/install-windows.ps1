# =============================================================================
# Installation complete "Toi & moi · Notre petit univers" pour WINDOWS 11
# - Applique le vrai theme systeme Windows 11 (Dark Mode, Acrylic, Barre centree,
#   couleur d'accentuation DWM #EAB5CA, fond 4K 3840x2160.png + fichier .theme)
# - Compile la couche native de widgets de bureau transparents (ToiEtMoi.DesktopShell.exe)
#   qui s'ancre directement sur le fond d'ecran (derriere les fenetres, hors Alt+Tab)
# - Deploie le demon de synchro dans %LOCALAPPDATA%\ToiEtMoi (compatible ToiEtMoi.apk)
# =============================================================================
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$DataDir = Join-Path $env:LOCALAPPDATA "ToiEtMoi"
$BinDir = Join-Path $DataDir "bin"
$WwwDir = Join-Path $DataDir "www"
$DesktopWwwDir = Join-Path $DataDir "desktop-win11"
$ShellDir = Join-Path $DataDir "shell"
$WallpaperDst = Join-Path $DataDir "3840x2160.png"
$ThemeDir = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Themes"

Write-Host "=== Installation Theme & Bureau Windows 11 · Toi & moi ===" -ForegroundColor Magenta

# Arret propre d'une eventuelle ancienne instance & de l'ancien demon port 8765 avant mise a jour
Get-Process -Name "ToiEtMoi.DesktopShell" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
$oldConn = Get-NetTCPConnection -LocalPort 8765 -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
if ($oldConn -and $oldConn.OwningProcess -gt 0) {
    Stop-Process -Id $oldConn.OwningProcess -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 300
}

New-Item -ItemType Directory -Force -Path $BinDir, $WwwDir, $DesktopWwwDir, $ShellDir, $ThemeDir | Out-Null

# 1. Dependance Python Pillow
Write-Host "[1/6] Verification de Python & Pillow..."
python -m pip install --quiet pillow | Out-Null

# 2. Compilation des widgets bureau (windows-desktop)
Write-Host "[2/6] Compilation des widgets de bureau Windows 11..."
Push-Location (Join-Path $RepoRoot "windows-desktop")
if (-not (Test-Path "node_modules")) { npm install --no-audit --no-fund | Out-Null }
npm run build | Out-Null
Copy-Item -Path "dist\*" -Destination $DesktopWwwDir -Recurse -Force
Pop-Location

# 3. Compilation de la Web App Mobile Compagnon (companion-app)
Write-Host "[3/6] Compilation de la Web App Mobile Compagnon..."
Push-Location (Join-Path $RepoRoot "companion-app")
if (-not (Test-Path "node_modules")) { npm install --no-audit --no-fund | Out-Null }
npm run build | Out-Null
Copy-Item -Path "dist\*" -Destination $WwwDir -Recurse -Force
Pop-Location

# 4. Compilation du moteur natif WPF + WebView2 transparent (ToiEtMoi.DesktopShell.exe)
Write-Host "[4/6] Compilation du moteur natif de bureau transparent (.NET 8 WPF + WebView2)..."
dotnet publish (Join-Path $RepoRoot "windows-shell\ToiEtMoi.DesktopShell.csproj") -c Release -o $ShellDir --nologo -v q

# 5. Deploiement du demon & Application du vrai Theme Windows 11 + Fond 4K
Write-Host "[5/6] Application du theme systeme Windows 11, couleur d'accent & fond 4K..."
Copy-Item (Join-Path $RepoRoot "sync-daemon\babe_kde_syncd.py") $BinDir -Force
Copy-Item (Join-Path $RepoRoot "sync-daemon\windows_bridge.py") $BinDir -Force
Copy-Item (Join-Path $RepoRoot "kde-theme\wallpapers\NotrePetitUnivers\contents\images\3840x2160.png") $WallpaperDst -Force

$ApplyThemePy = @"
import sys
from pathlib import Path
sys.path.insert(0, r'$BinDir')
from windows_bridge import apply_windows11_system_theme, generate_windows_theme_file
wp = Path(r'$WallpaperDst')
apply_windows11_system_theme('#EAB5CA', wp)
generate_windows_theme_file(Path(r'$RepoRoot\windows-theme\ToiEtMoi.theme'), wp)
generate_windows_theme_file(Path(r'$ThemeDir\ToiEtMoi.theme'), wp)
"@
python -c $ApplyThemePy

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    $rule = Get-NetFirewallRule -DisplayName "Toi et moi Sync Daemon (8765)" -ErrorAction SilentlyContinue
    if (-not $rule) {
        New-NetFirewallRule -DisplayName "Toi et moi Sync Daemon (8765)" -Direction Inbound -Protocol TCP -LocalPort 8765 -Action Allow -Profile Private | Out-Null
    }
}

# 6. Raccourci Bureau + Demarrage automatique de l'environnement (aucune fenetre navigateur)
Write-Host "[6/6] Configuration du demarrage automatique Windows 11..."
$ShellExe = Join-Path $ShellDir "ToiEtMoi.DesktopShell.exe"
$WshShell = New-Object -ComObject WScript.Shell

$DesktopShortcut = $WshShell.CreateShortcut((Join-Path ([Environment]::GetFolderPath("Desktop")) "Toi & moi (Bureau Windows 11).lnk"))
$DesktopShortcut.TargetPath = $ShellExe
$DesktopShortcut.WorkingDirectory = $ShellDir
$DesktopShortcut.Save()

$StartupShortcut = $WshShell.CreateShortcut((Join-Path ([Environment]::GetFolderPath("Startup")) "ToiEtMoiDesktop.lnk"))
$StartupShortcut.TargetPath = $ShellExe
$StartupShortcut.WorkingDirectory = $ShellDir
$StartupShortcut.Save()

# Supprime l'ancien raccourci Daemon separe si present (Desormais lance directement par DesktopShell)
$OldDaemonLnk = Join-Path ([Environment]::GetFolderPath("Startup")) "Toi & moi Daemon.lnk"
if (Test-Path $OldDaemonLnk) { Remove-Item $OldDaemonLnk -Force }

Write-Host ""
Write-Host "Environnement de bureau Windows 11 Toi & moi installe !" -ForegroundColor Green
Write-Host "• Lance maintenant : .\scripts\launch-windows.ps1"
Write-Host "• Les widgets s'ancrent directement sur ton fond d'ecran (derriere tes fenetres, hors Alt+Tab)."
Write-Host "• Icone ♡ dans la zone de notification Windows + raccourci Ctrl+Shift+Espace pour le menu."
