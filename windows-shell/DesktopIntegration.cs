using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

namespace ToiEtMoi.DesktopShell;

internal sealed class DesktopTaskItem
{
    public long Hwnd { get; set; }
    public string Title { get; set; } = string.Empty;
    public string ProcessName { get; set; } = string.Empty;
    public bool IsActive { get; set; }
    public bool IsMinimized { get; set; }
    public string IconDataUrl { get; set; } = string.Empty;
}

internal static class DesktopIntegration
{
    private const int GWL_EXSTYLE = -20;
    private const long WS_EX_TOOLWINDOW = 0x00000080L;
    private const long WS_EX_APPWINDOW = 0x00040000L;
    private const long WS_EX_TRANSPARENT = 0x00000020L;
    private const long WS_EX_LAYERED = 0x00080000L;

    private const uint SWP_NOSIZE = 0x0001;
    private const uint SWP_NOMOVE = 0x0002;
    private const uint SWP_NOACTIVATE = 0x0010;
    private const uint GW_HWNDPREV = 3;
    private const uint GW_OWNER = 4;

    private const int SW_HIDE = 0;
    private const int SW_SHOW = 5;
    private const int SW_MINIMIZE = 6;
    private const int SW_RESTORE = 9;
    private const uint WM_CLOSE = 0x0010;

    private const int DWMWA_CLOAKED = 14;
    private const int DWMWA_WINDOW_CORNER_PREFERENCE = 33;
    private const int DWMWA_BORDER_COLOR = 34;
    private const uint DWMWA_COLOR_NONE = 0xFFFFFFFE;
    private const uint PROCESS_QUERY_LIMITED_INFORMATION = 0x1000;

    [StructLayout(LayoutKind.Sequential)]
    private struct MARGINS
    {
        public int Left;
        public int Right;
        public int Top;
        public int Bottom;
    }

    private const uint ABM_NEW = 0x00000000;
    private const uint ABM_REMOVE = 0x00000001;
    private const uint ABM_QUERYPOS = 0x00000002;
    private const uint ABM_SETPOS = 0x00000003;
    private const uint ABM_GETSTATE = 0x00000004;
    private const uint ABM_SETSTATE = 0x0000000A;
    private const uint ABE_BOTTOM = 3;
    private const int ABS_AUTOHIDE = 0x1;

    [StructLayout(LayoutKind.Sequential)]
    internal struct POINT
    {
        public int X;
        public int Y;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct RECT
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct APPBARDATA
    {
        public uint cbSize;
        public IntPtr hWnd;
        public uint uCallbackMessage;
        public uint uEdge;
        public RECT rc;
        public IntPtr lParam;
    }

    private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr FindWindowW(string? lpClassName, string? lpWindowName);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr FindWindowExW(IntPtr hWndParent, IntPtr hWndChildAfter, string? lpszClass, string? lpszWindow);

    [DllImport("user32.dll")]
    private static extern IntPtr GetWindow(IntPtr hWnd, uint uCmd);

    [DllImport("user32.dll")]
    private static extern bool IsWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    internal static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    internal static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    private static extern bool PostMessageW(IntPtr hWnd, uint msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    private static extern IntPtr GetWindowLongPtr64(IntPtr hWnd, int nIndex);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")]
    private static extern IntPtr SetWindowLongPtr64(IntPtr hWnd, int nIndex, IntPtr dwNewLong);

    [DllImport("user32.dll")]
    internal static extern bool GetCursorPos(out POINT lpPoint);

    [DllImport("user32.dll")]
    internal static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetClassNameW(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetWindowTextLengthW(IntPtr hWnd);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern int GetWindowTextW(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("user32.dll")]
    private static extern int GetSystemMetrics(int nIndex);

    [DllImport("dwmapi.dll")]
    private static extern int DwmGetWindowAttribute(IntPtr hwnd, int dwAttribute, out int pvAttribute, int cbAttribute);

    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int dwAttribute, ref uint pvAttribute, int cbAttribute);

    [DllImport("dwmapi.dll")]
    private static extern int DwmExtendFrameIntoClientArea(IntPtr hWnd, ref MARGINS pMarInset);

    [DllImport("shell32.dll")]
    private static extern IntPtr SHAppBarMessage(uint dwMessage, ref APPBARDATA pData);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern IntPtr OpenProcess(uint dwDesiredAccess, bool bInheritHandle, uint dwProcessId);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool QueryFullProcessImageNameW(IntPtr hProcess, uint dwFlags, StringBuilder lpExeName, ref int lpdwSize);

    [DllImport("kernel32.dll", SetLastError = true)]
    private static extern bool CloseHandle(IntPtr hObject);

    [DllImport("user32.dll")]
    private static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

    private const uint KEYEVENTF_KEYUP = 0x0002;
    private const byte VK_LWIN = 0x5B;
    private const byte VK_CONTROL = 0x11;
    private const byte VK_LEFT = 0x25;
    private const byte VK_RIGHT = 0x27;
    private const byte VK_TAB = 0x09;

    public static void SendWinShortcut(string shortcut)
    {
        switch (shortcut)
        {
            case "quick_settings": // Win + A
                PressCombo(VK_LWIN, (byte)'A');
                break;
            case "notifications": // Win + N
                PressCombo(VK_LWIN, (byte)'N');
                break;
            case "task_view": // Win + Tab
                PressCombo(VK_LWIN, VK_TAB);
                break;
            case "vdesk_new": // Ctrl + Win + D
                PressCombo(VK_CONTROL, VK_LWIN, (byte)'D');
                break;
            case "vdesk_prev": // Ctrl + Win + Left
                PressCombo(VK_CONTROL, VK_LWIN, VK_LEFT);
                break;
            case "vdesk_next": // Ctrl + Win + Right
                PressCombo(VK_CONTROL, VK_LWIN, VK_RIGHT);
                break;
        }
    }

    private static void PressCombo(params byte[] keys)
    {
        for (int i = 0; i < keys.Length; i++)
            keybd_event(keys[i], 0, 0, UIntPtr.Zero);
        for (int i = keys.Length - 1; i >= 0; i--)
            keybd_event(keys[i], 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
    }

    public static object GetBatteryStatus()
    {
        try
        {
            var ps = System.Windows.Forms.SystemInformation.PowerStatus;
            bool hasBattery = ps.BatteryChargeStatus != System.Windows.Forms.BatteryChargeStatus.NoSystemBattery
                && ps.BatteryChargeStatus != System.Windows.Forms.BatteryChargeStatus.Unknown;
            int percent = hasBattery ? Math.Clamp((int)Math.Round(ps.BatteryLifePercent * 100f), 0, 100) : 100;
            bool isCharging = ps.PowerLineStatus == System.Windows.Forms.PowerLineStatus.Online;
            return new { hasBattery, percent, isCharging };
        }
        catch
        {
            return new { hasBattery = false, percent = 100, isCharging = true };
        }
    }

    private static readonly Dictionary<IntPtr, bool> _clickThroughState = new();
    private static readonly Dictionary<string, string> _iconCache = new(StringComparer.OrdinalIgnoreCase);

    private static bool _initialIconsRecorded;
    private static bool _initialIconsVisible = true;
    private static bool _initialTaskbarRecorded;
    private static int _initialTaskbarState;
    private static IntPtr _registeredAppBarHwnd = IntPtr.Zero;

    public static void PrepareToolWindowStyle(IntPtr hwnd)
    {
        if (hwnd == IntPtr.Zero) return;
        long exStyle = GetWindowLongPtr64(hwnd, GWL_EXSTYLE).ToInt64();
        exStyle |= WS_EX_TOOLWINDOW;
        exStyle &= ~WS_EX_APPWINDOW;
        exStyle &= ~WS_EX_TRANSPARENT;
        SetWindowLongPtr64(hwnd, GWL_EXSTYLE, new IntPtr(exStyle));
    }

    public static void EnableDwmGlassTransparency(IntPtr hwnd)
    {
        if (hwnd == IntPtr.Zero) return;
        try
        {
            var margins = new MARGINS { Left = -1, Right = -1, Top = -1, Bottom = -1 };
            DwmExtendFrameIntoClientArea(hwnd, ref margins);

            uint noBorder = DWMWA_COLOR_NONE;
            DwmSetWindowAttribute(hwnd, DWMWA_BORDER_COLOR, ref noBorder, sizeof(uint));

            uint noRound = 1; // DWMWCP_DONOTROUND
            DwmSetWindowAttribute(hwnd, DWMWA_WINDOW_CORNER_PREFERENCE, ref noRound, sizeof(uint));
        }
        catch
        {
            // Ignore on unsupported OS builds
        }
    }

    public static void SetWindowClickThrough(IntPtr hwnd, bool clickThrough)
    {
        if (hwnd == IntPtr.Zero) return;
        if (_clickThroughState.TryGetValue(hwnd, out bool current) && current == clickThrough)
            return;

        long exStyle = GetWindowLongPtr64(hwnd, GWL_EXSTYLE).ToInt64();
        if (clickThrough)
        {
            exStyle |= WS_EX_TRANSPARENT | WS_EX_LAYERED;
        }
        else
        {
            exStyle &= ~WS_EX_TRANSPARENT;
        }
        SetWindowLongPtr64(hwnd, GWL_EXSTYLE, new IntPtr(exStyle));
        _clickThroughState[hwnd] = clickThrough;
    }

    private static (IntPtr desktopTop, IntPtr defView) FindDesktopHandles()
    {
        IntPtr progman = FindWindowW("Progman", null);
        if (progman != IntPtr.Zero)
        {
            IntPtr def = FindWindowExW(progman, IntPtr.Zero, "SHELLDLL_DefView", null);
            if (def != IntPtr.Zero)
                return (progman, def);
        }

        IntPtr foundTop = IntPtr.Zero;
        IntPtr foundDef = IntPtr.Zero;
        EnumWindows((h, _) =>
        {
            IntPtr def = FindWindowExW(h, IntPtr.Zero, "SHELLDLL_DefView", null);
            if (def != IntPtr.Zero)
            {
                foundTop = h;
                foundDef = def;
                return false;
            }
            return true;
        }, IntPtr.Zero);

        return (foundTop != IntPtr.Zero ? foundTop : progman, foundDef);
    }

    public static void PlaceAboveDesktop(IntPtr widgetHwnd)
    {
        if (widgetHwnd == IntPtr.Zero) return;
        var (desktopTop, _) = FindDesktopHandles();
        if (desktopTop == IntPtr.Zero) return;

        // Place la fenêtre juste au-dessus du fond/icônes du bureau, donc toujours DERRIÈRE toutes les fenêtres normales
        IntPtr prevAboveDesktop = GetWindow(desktopTop, GW_HWNDPREV);
        if (prevAboveDesktop == widgetHwnd) return;

        IntPtr insertAfter = prevAboveDesktop != IntPtr.Zero ? prevAboveDesktop : IntPtr.Zero;
        SetWindowPos(widgetHwnd, insertAfter, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    }

    private static IntPtr FindDesktopListView()
    {
        var (_, defView) = FindDesktopHandles();
        if (defView == IntPtr.Zero) return IntPtr.Zero;
        return FindWindowExW(defView, IntPtr.Zero, "SysListView32", null);
    }

    public static bool IsDesktopIconsVisible()
    {
        IntPtr listView = FindDesktopListView();
        return listView == IntPtr.Zero || IsWindowVisible(listView);
    }

    public static void SetDesktopIconsVisible(bool visible)
    {
        IntPtr listView = FindDesktopListView();
        if (listView == IntPtr.Zero) return;

        if (!_initialIconsRecorded)
        {
            _initialIconsVisible = IsWindowVisible(listView);
            _initialIconsRecorded = true;
        }
        ShowWindow(listView, visible ? SW_SHOW : SW_HIDE);
    }

    public static void RestoreDesktopIconsIfNeeded()
    {
        if (!_initialIconsRecorded || !_initialIconsVisible) return;
        IntPtr listView = FindDesktopListView();
        if (listView != IntPtr.Zero)
            ShowWindow(listView, SW_SHOW);
    }

    public static void SetStockTaskbarAutoHide(bool autoHide)
    {
        IntPtr tray = FindWindowW("Shell_TrayWnd", null);
        if (tray == IntPtr.Zero) return;

        var abd = new APPBARDATA
        {
            cbSize = (uint)Marshal.SizeOf<APPBARDATA>(),
            hWnd = tray
        };

        if (!_initialTaskbarRecorded)
        {
            _initialTaskbarState = (int)SHAppBarMessage(ABM_GETSTATE, ref abd).ToInt64();
            _initialTaskbarRecorded = true;
        }

        int targetState = autoHide ? ABS_AUTOHIDE : (_initialTaskbarState & ~ABS_AUTOHIDE);
        abd.lParam = new IntPtr(targetState);
        SHAppBarMessage(ABM_SETSTATE, ref abd);
    }

    public static void RestoreStockTaskbar()
    {
        UnregisterDockAppBar(_registeredAppBarHwnd);
        if (!_initialTaskbarRecorded) return;

        IntPtr tray = FindWindowW("Shell_TrayWnd", null);
        if (tray == IntPtr.Zero) return;

        var abd = new APPBARDATA
        {
            cbSize = (uint)Marshal.SizeOf<APPBARDATA>(),
            hWnd = tray,
            lParam = new IntPtr(_initialTaskbarState)
        };
        SHAppBarMessage(ABM_SETSTATE, ref abd);
    }

    public static void RegisterDockAppBar(IntPtr dockHwnd, int heightPx)
    {
        if (dockHwnd == IntPtr.Zero) return;
        int sw = GetSystemMetrics(0);
        int sh = GetSystemMetrics(1);

        var abd = new APPBARDATA
        {
            cbSize = (uint)Marshal.SizeOf<APPBARDATA>(),
            hWnd = dockHwnd,
            uEdge = ABE_BOTTOM,
            rc = new RECT { Left = 0, Top = Math.Max(0, sh - heightPx), Right = sw, Bottom = sh }
        };

        if (_registeredAppBarHwnd != dockHwnd)
        {
            SHAppBarMessage(ABM_NEW, ref abd);
            _registeredAppBarHwnd = dockHwnd;
        }

        SHAppBarMessage(ABM_QUERYPOS, ref abd);
        abd.rc.Top = Math.Max(0, abd.rc.Bottom - heightPx);
        SHAppBarMessage(ABM_SETPOS, ref abd);
    }

    public static void UnregisterDockAppBar(IntPtr dockHwnd)
    {
        if (dockHwnd == IntPtr.Zero) return;
        var abd = new APPBARDATA
        {
            cbSize = (uint)Marshal.SizeOf<APPBARDATA>(),
            hWnd = dockHwnd
        };
        SHAppBarMessage(ABM_REMOVE, ref abd);
        if (_registeredAppBarHwnd == dockHwnd)
            _registeredAppBarHwnd = IntPtr.Zero;
    }

    public static List<DesktopTaskItem> GetOpenAppWindows(IntPtr ignoreHwnd1, IntPtr ignoreHwnd2, IntPtr activeCandidateHwnd)
    {
        var items = new List<DesktopTaskItem>();
        IntPtr fg = GetForegroundWindow();
        IntPtr effectiveActive = (fg == ignoreHwnd1 || fg == ignoreHwnd2) ? activeCandidateHwnd : fg;

        EnumWindows((h, _) =>
        {
            if (h == ignoreHwnd1 || h == ignoreHwnd2) return true;
            if (!IsWindowVisible(h)) return true;

            int len = GetWindowTextLengthW(h);
            if (len <= 0) return true;

            var clsSb = new StringBuilder(64);
            GetClassNameW(h, clsSb, clsSb.Capacity);
            string cls = clsSb.ToString();
            if (cls is "Progman" or "WorkerW" or "Shell_TrayWnd" or "Shell_SecondaryTrayWnd" or "Windows.UI.Core.CoreWindow")
                return true;

            if (DwmGetWindowAttribute(h, DWMWA_CLOAKED, out int cloaked, sizeof(int)) == 0 && cloaked != 0)
                return true;

            long ex = GetWindowLongPtr64(h, GWL_EXSTYLE).ToInt64();
            if ((ex & WS_EX_TOOLWINDOW) != 0) return true;
            if (GetWindow(h, GW_OWNER) != IntPtr.Zero && (ex & WS_EX_APPWINDOW) == 0) return true;

            var titleSb = new StringBuilder(len + 2);
            GetWindowTextW(h, titleSb, titleSb.Capacity);
            string title = titleSb.ToString().Trim();
            if (string.IsNullOrEmpty(title)) return true;

            string exePath = GetExecutablePath(h);
            string procName = string.IsNullOrEmpty(exePath) ? "" : Path.GetFileNameWithoutExtension(exePath);

            items.Add(new DesktopTaskItem
            {
                Hwnd = h.ToInt64(),
                Title = title,
                ProcessName = procName,
                IsActive = h == effectiveActive && !IsIconic(h),
                IsMinimized = IsIconic(h),
                IconDataUrl = GetCachedIconDataUrl(exePath),
            });
            return true;
        }, IntPtr.Zero);

        return items;
    }

    public static void ToggleOrActivateWindow(long hwndVal, IntPtr lastExternalForeground)
    {
        IntPtr h = new(hwndVal);
        if (!IsWindow(h)) return;

        if (IsIconic(h))
        {
            ShowWindow(h, SW_RESTORE);
            SetForegroundWindow(h);
            return;
        }

        IntPtr fg = GetForegroundWindow();
        if (fg == h || h == lastExternalForeground)
        {
            ShowWindow(h, SW_MINIMIZE);
            return;
        }

        SetForegroundWindow(h);
    }

    public static void CloseWindow(long hwndVal)
    {
        IntPtr h = new(hwndVal);
        if (IsWindow(h))
            PostMessageW(h, WM_CLOSE, IntPtr.Zero, IntPtr.Zero);
    }

    public static void MinimizeAllNormalWindows(IntPtr ignoreHwnd1, IntPtr ignoreHwnd2)
    {
        foreach (var item in GetOpenAppWindows(ignoreHwnd1, ignoreHwnd2, IntPtr.Zero))
        {
            if (!item.IsMinimized)
                ShowWindow(new IntPtr(item.Hwnd), SW_MINIMIZE);
        }
    }

    private static string GetExecutablePath(IntPtr hwnd)
    {
        GetWindowThreadProcessId(hwnd, out uint pid);
        if (pid == 0) return string.Empty;

        IntPtr hProc = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
        if (hProc != IntPtr.Zero)
        {
            try
            {
                var sb = new StringBuilder(1024);
                int size = sb.Capacity;
                if (QueryFullProcessImageNameW(hProc, 0, sb, ref size))
                    return sb.ToString();
            }
            finally
            {
                CloseHandle(hProc);
            }
        }

        try
        {
            using var p = Process.GetProcessById((int)pid);
            return p.MainModule?.FileName ?? string.Empty;
        }
        catch
        {
            return string.Empty;
        }
    }

    private static string GetCachedIconDataUrl(string exePath)
    {
        if (string.IsNullOrEmpty(exePath) || !File.Exists(exePath))
            return string.Empty;

        if (_iconCache.TryGetValue(exePath, out string? cached))
            return cached;

        try
        {
            using var icon = Icon.ExtractAssociatedIcon(exePath);
            if (icon == null)
            {
                _iconCache[exePath] = string.Empty;
                return string.Empty;
            }
            using var srcBmp = icon.ToBitmap();
            using var resized = new Bitmap(24, 24);
            using (var g = Graphics.FromImage(resized))
            {
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.DrawImage(srcBmp, 0, 0, 24, 24);
            }
            using var ms = new MemoryStream();
            resized.Save(ms, ImageFormat.Png);
            string url = "data:image/png;base64," + Convert.ToBase64String(ms.ToArray());
            _iconCache[exePath] = url;
            return url;
        }
        catch
        {
            _iconCache[exePath] = string.Empty;
            return string.Empty;
        }
    }
}
