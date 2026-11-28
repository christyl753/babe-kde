# =============================================================================
# Demarre le moteur natif de bureau transparent ToiEtMoi.DesktopShell.exe
# (aucune fenetre de navigateur : les widgets s'affichent directement sur le fond
# d'ecran Windows 11, derriere toutes tes fenetres normales).
# =============================================================================
$DataDir = Join-Path $env:LOCALAPPDATA "ToiEtMoi"
$ShellExe = Join-Path $DataDir "shell\ToiEtMoi.DesktopShell.exe"
$DaemonPy = Join-Path $DataDir "bin\babe_kde_syncd.py"

if (-not (Test-Path $ShellExe)) {
    Write-Host "ToiEtMoi.DesktopShell.exe introuvable. Lance d'abord .\scripts\install-windows.ps1" -ForegroundColor Red
    exit 1
}

Get-Process -Name "ToiEtMoi.DesktopShell" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

$listening = Get-NetTCPConnection -LocalPort 8765 -State Listen -ErrorAction SilentlyContinue
if (-not $listening -and (Test-Path $DaemonPy)) {
    $pyw = Get-Command pythonw.exe -ErrorAction SilentlyContinue
    $exe = if ($pyw) { $pyw.Source } else { "python.exe" }
    Start-Process -FilePath $exe -ArgumentList "`"$DaemonPy`"" -WindowStyle Hidden
    Start-Sleep -Seconds 1
}

Start-Process -FilePath $ShellExe -WorkingDirectory (Split-Path -Parent $ShellExe)
Write-Host "Bureau Windows 11 Toi & moi actif (icone ♡ en bas a droite dans la barre systeme)." -ForegroundColor Green
