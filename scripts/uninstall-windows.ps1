# =============================================================================
# Desinstallation de l'environnement de bureau Windows 11 Toi & moi
# Restaure la barre des taches Windows 11 d'origine + icones du bureau
# =============================================================================
$ErrorActionPreference = "SilentlyContinue"

Get-Process -Name "ToiEtMoi.DesktopShell" | Stop-Process -Force

$conn = Get-NetTCPConnection -LocalPort 8765 -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
if ($conn -and $conn.OwningProcess -gt 0) {
    Stop-Process -Id $conn.OwningProcess -Force -ErrorAction SilentlyContinue
}

# Restaure la barre des taches Windows 11 (desactive auto-hide) et re-affiche les icones du bureau si besoin
python -c "import ctypes
from ctypes import wintypes
u = ctypes.windll.user32
sh = ctypes.windll.shell32
u.FindWindowW.argtypes = [wintypes.LPCWSTR, wintypes.LPCWSTR]; u.FindWindowW.restype = wintypes.HWND
u.FindWindowExW.argtypes = [wintypes.HWND, wintypes.HWND, wintypes.LPCWSTR, wintypes.LPCWSTR]; u.FindWindowExW.restype = wintypes.HWND
u.ShowWindow.argtypes = [wintypes.HWND, ctypes.c_int]; u.ShowWindow.restype = wintypes.BOOL
class APPBARDATA(ctypes.Structure):
    _fields_ = [('cbSize', wintypes.UINT), ('hWnd', wintypes.HWND), ('uCallbackMessage', wintypes.UINT), ('uEdge', wintypes.UINT), ('rc', wintypes.RECT), ('lParam', ctypes.c_ssize_t)]
tray = u.FindWindowW('Shell_TrayWnd', None)
if tray:
    abd = APPBARDATA(); abd.cbSize = ctypes.sizeof(APPBARDATA); abd.hWnd = tray; abd.lParam = 0
    sh.SHAppBarMessage(0x0A, ctypes.byref(abd))
prog = u.FindWindowW('Progman', None)
defv = u.FindWindowExW(prog, None, 'SHELLDLL_DefView', None) if prog else None
lv = u.FindWindowExW(defv, None, 'SysListView32', None) if defv else None
if lv: u.ShowWindow(lv, 5)
"

$Startup = [Environment]::GetFolderPath("Startup")
$Desktop = [Environment]::GetFolderPath("Desktop")
Remove-Item (Join-Path $Startup "ToiEtMoiDesktop.lnk") -Force
Remove-Item (Join-Path $Startup "Toi & moi Daemon.lnk") -Force
Remove-Item (Join-Path $Desktop "Toi & moi (Bureau Windows 11).lnk") -Force
Remove-Item (Join-Path $Desktop "Toi & moi (Windows 11).lnk") -Force

Write-Host "Environnement de bureau Toi & moi arrete, barre Windows 11 et icones restaures." -ForegroundColor Yellow
