# =============================================================================
# Desinstallation de l'environnement de bureau Windows 11 Toi & moi
# =============================================================================
$ErrorActionPreference = "SilentlyContinue"

Get-Process -Name "ToiEtMoi.DesktopShell" | Stop-Process -Force
Get-CimInstance Win32_Process -Filter "CommandLine LIKE '%babe_kde_syncd.py%'" | ForEach-Object {
    Stop-Process -Id $_.ProcessId -Force
}

$Startup = [Environment]::GetFolderPath("Startup")
$Desktop = [Environment]::GetFolderPath("Desktop")
Remove-Item (Join-Path $Startup "ToiEtMoiDesktop.lnk") -Force
Remove-Item (Join-Path $Startup "Toi & moi Daemon.lnk") -Force
Remove-Item (Join-Path $Desktop "Toi & moi (Bureau Windows 11).lnk") -Force
Remove-Item (Join-Path $Desktop "Toi & moi (Windows 11).lnk") -Force

Write-Host "Environnement de bureau Toi & moi arrete et raccourcis retires." -ForegroundColor Yellow
