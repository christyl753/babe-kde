# =============================================================================
# Lance le démon Windows 11 en arrière-plan et ouvre l'interface Fluent Mica
# en fenêtre d'application dédiée (Edge / Chrome --app) sans barre d'adresse.
# =============================================================================
$DataDir = Join-Path $env:LOCALAPPDATA "ToiEtMoi"
$DaemonPy = Join-Path $DataDir "bin\babe_kde_syncd.py"
if (-not (Test-Path $DaemonPy)) {
    $DaemonPy = Join-Path (Split-Path -Parent $PSScriptRoot) "sync-daemon\babe_kde_syncd.py"
}

# Démarre le démon uniquement s'il n'écoute pas déjà sur le port 8765
$listening = Get-NetTCPConnection -LocalPort 8765 -State Listen -ErrorAction SilentlyContinue
if (-not $listening) {
    $pyw = Get-Command pythonw.exe -ErrorAction SilentlyContinue
    $exe = if ($pyw) { $pyw.Source } else { "python.exe" }
    Start-Process -FilePath $exe -ArgumentList "`"$DaemonPy`"" -WindowStyle Hidden
    Start-Sleep -Seconds 2
}

$url = "http://127.0.0.1:8765/desktop"
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
$chrome = "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe"

if (Test-Path $edge) {
    Start-Process -FilePath $edge -ArgumentList "--app=$url", "--start-maximized"
} elseif (Test-Path $chrome) {
    Start-Process -FilePath $chrome -ArgumentList "--app=$url", "--start-maximized"
} else {
    Start-Process $url
}
