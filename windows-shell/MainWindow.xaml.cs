using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text.Json;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Forms;
using System.Windows.Interop;
using Microsoft.Web.WebView2.Core;
using Microsoft.Win32;

namespace ToiEtMoi.DesktopShell;

public partial class MainWindow : Window
{
    private const int GWL_EXSTYLE = -20;
    private const int WS_EX_TOOLWINDOW = 0x00000080;
    private const int WS_EX_APPWINDOW = 0x00040000;
    private const int WS_EX_NOACTIVATE = 0x08000000;

    private const uint SWP_NOSIZE = 0x0001;
    private const uint SWP_NOMOVE = 0x0002;
    private const uint SWP_NOACTIVATE = 0x0010;
    private static readonly IntPtr HWND_BOTTOM = new(1);

    private const int WM_WINDOWPOSCHANGING = 0x0046;
    private const int WM_HOTKEY = 0x0312;
    private const int WM_SYSCOMMAND = 0x0112;
    private const int SC_MINIMIZE = 0xF020;

    private const int HOTKEY_ID_TOGGLE_START = 0x4242;
    private const uint MOD_CONTROL = 0x0002;
    private const uint MOD_SHIFT = 0x0004;
    private const uint VK_SPACE = 0x20;

    [StructLayout(LayoutKind.Sequential)]
    private struct WINDOWPOS
    {
        public IntPtr hwnd;
        public IntPtr hwndInsertAfter;
        public int x;
        public int y;
        public int cx;
        public int cy;
        public uint flags;
    }

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    private static extern IntPtr GetWindowLongPtr64(IntPtr hWnd, int nIndex);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")]
    private static extern IntPtr SetWindowLongPtr64(IntPtr hWnd, int nIndex, IntPtr dwNewLong);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool UnregisterHotKey(IntPtr hWnd, int id);

    private IntPtr _hwnd;
    private HwndSource? _hwndSource;
    private NotifyIcon? _trayIcon;
    private Icon? _generatedHeartIcon;
    private bool _allowTemporaryForeground;
    private bool _isClosing;

    public MainWindow()
    {
        InitializeComponent();
        FitToWorkArea();
        SystemEvents.DisplaySettingsChanged += OnDisplaySettingsChanged;
        Loaded += MainWindow_Loaded;
        Closing += MainWindow_Closing;
    }

    private void OnDisplaySettingsChanged(object? sender, EventArgs e)
    {
        Dispatcher.Invoke(FitToWorkArea);
    }

    private void FitToWorkArea()
    {
        var wa = SystemParameters.WorkArea;
        Left = wa.Left;
        Top = wa.Top;
        Width = wa.Width;
        Height = wa.Height;
    }

    protected override void OnSourceInitialized(EventArgs e)
    {
        base.OnSourceInitialized(e);
        _hwnd = new WindowInteropHelper(this).Handle;
        if (_hwnd == IntPtr.Zero) return;

        // Masquer de Alt+Tab et de la barre des tâches
        long exStyle = GetWindowLongPtr64(_hwnd, GWL_EXSTYLE).ToInt64();
        exStyle |= WS_EX_TOOLWINDOW;
        exStyle &= ~WS_EX_APPWINDOW;
        SetWindowLongPtr64(_hwnd, GWL_EXSTYLE, new IntPtr(exStyle));

        PinToDesktopBottom();

        _hwndSource = HwndSource.FromHwnd(_hwnd);
        _hwndSource?.AddHook(WndProc);

        // Raccourci global Ctrl + Shift + Espace pour ouvrir/fermer le menu flottant Toi & moi
        RegisterHotKey(_hwnd, HOTKEY_ID_TOGGLE_START, MOD_CONTROL | MOD_SHIFT, VK_SPACE);
    }

    private void PinToDesktopBottom()
    {
        if (_hwnd == IntPtr.Zero || _allowTemporaryForeground) return;
        SetWindowPos(_hwnd, HWND_BOTTOM, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    }

    private IntPtr WndProc(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled)
    {
        if (msg == WM_WINDOWPOSCHANGING && !_allowTemporaryForeground)
        {
            var pos = Marshal.PtrToStructure<WINDOWPOS>(lParam);
            if (pos.hwndInsertAfter != HWND_BOTTOM)
            {
                pos.hwndInsertAfter = HWND_BOTTOM;
                Marshal.StructureToPtr(pos, lParam, false);
            }
        }
        else if (msg == WM_SYSCOMMAND && (wParam.ToInt32() & 0xFFF0) == SC_MINIMIZE)
        {
            // Empêcher Win+D de minimiser la couche de widgets
            handled = true;
            return IntPtr.Zero;
        }
        else if (msg == WM_HOTKEY && wParam.ToInt32() == HOTKEY_ID_TOGGLE_START)
        {
            SendShellAction("toggle_start");
            handled = true;
        }
        return IntPtr.Zero;
    }

    private async void MainWindow_Loaded(object sender, RoutedEventArgs e)
    {
        SetupTrayIcon();
        await EnsureDaemonRunningAsync();
        await InitializeWebViewAsync();
        PinToDesktopBottom();
    }

    private async Task EnsureDaemonRunningAsync()
    {
        if (IsPortListening(8765)) return;

        string localData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        string daemonPath = Path.Combine(localData, "ToiEtMoi", "bin", "babe_kde_syncd.py");
        if (!File.Exists(daemonPath))
        {
            string fallback = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "..", "..", "sync-daemon", "babe_kde_syncd.py"));
            if (File.Exists(fallback)) daemonPath = fallback;
        }

        if (File.Exists(daemonPath))
        {
            try
            {
                var psi = new ProcessStartInfo
                {
                    FileName = "pythonw.exe",
                    Arguments = $"\"{daemonPath}\"",
                    WorkingDirectory = Path.GetDirectoryName(daemonPath) ?? Environment.CurrentDirectory,
                    CreateNoWindow = true,
                    UseShellExecute = false,
                };
                Process.Start(psi);
            }
            catch
            {
                try
                {
                    var psi = new ProcessStartInfo
                    {
                        FileName = "python.exe",
                        Arguments = $"\"{daemonPath}\"",
                        WorkingDirectory = Path.GetDirectoryName(daemonPath) ?? Environment.CurrentDirectory,
                        CreateNoWindow = true,
                        UseShellExecute = false,
                    };
                    Process.Start(psi);
                }
                catch { }
            }

            for (int i = 0; i < 20; i++)
            {
                await Task.Delay(250);
                if (IsPortListening(8765)) break;
            }
        }
    }

    private static bool IsPortListening(int port)
    {
        try
        {
            using var client = new TcpClient();
            var task = client.ConnectAsync("127.0.0.1", port);
            return task.Wait(250) && client.Connected;
        }
        catch
        {
            return false;
        }
    }

    private async Task InitializeWebViewAsync()
    {
        try
        {
            string userDataFolder = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "ToiEtMoi",
                "WebView2Cache"
            );
            Directory.CreateDirectory(userDataFolder);

            var env = await CoreWebView2Environment.CreateAsync(null, userDataFolder);
            await DesktopWebView.EnsureCoreWebView2Async(env);

            DesktopWebView.DefaultBackgroundColor = Color.Transparent;
            DesktopWebView.CoreWebView2.Settings.AreDefaultContextMenusEnabled = false;
            DesktopWebView.CoreWebView2.Settings.AreDevToolsEnabled = false;
            DesktopWebView.CoreWebView2.Settings.IsStatusBarEnabled = false;
            DesktopWebView.CoreWebView2.Settings.IsZoomControlEnabled = false;

            DesktopWebView.CoreWebView2.WebMessageReceived += (_, args) =>
            {
                try
                {
                    using var doc = JsonDocument.Parse(args.WebMessageAsJson);
                    if (doc.RootElement.TryGetProperty("type", out var typeProp))
                    {
                        string? msgType = typeProp.GetString();
                        if (msgType == "overlay_open")
                        {
                            _allowTemporaryForeground = true;
                            Activate();
                        }
                        else if (msgType == "overlay_closed")
                        {
                            _allowTemporaryForeground = false;
                            PinToDesktopBottom();
                        }
                    }
                }
                catch
                {
                    // Ignore malformed web messages
                }
            };

            DesktopWebView.CoreWebView2.Navigate("http://127.0.0.1:8765/desktop?mode=shell");
        }
        catch (Exception ex)
        {
            System.Windows.MessageBox.Show(
                $"Impossible d'initialiser le moteur de bureau WebView2 :\n{ex.Message}",
                "Toi & moi · Bureau Windows 11",
                MessageBoxButton.OK,
                MessageBoxImage.Warning
            );
        }
    }

    private void SendShellAction(string action)
    {
        Dispatcher.Invoke(() =>
        {
            if (DesktopWebView.CoreWebView2 == null) return;
            string json = JsonSerializer.Serialize(new { type = "shell_action", action });
            DesktopWebView.CoreWebView2.PostWebMessageAsJson(json);
        });
    }

    private void SetupTrayIcon()
    {
        _generatedHeartIcon = CreateHeartTrayIcon();
        var menu = new ContextMenuStrip();

        menu.Items.Add("♡ Ouvrir le menu Toi & moi (Ctrl+Shift+Espace)", null, (_, _) => SendShellAction("toggle_start"));
        menu.Items.Add("🎨 Personnaliser le décor (J1 / J2)", null, (_, _) => SendShellAction("toggle_decor"));
        menu.Items.Add("✥ Déplacer / Verrouiller les widgets", null, (_, _) => SendShellAction("toggle_edit_mode"));
        menu.Items.Add("📱 Relier nos appareils (QR Code)", null, (_, _) => SendShellAction("open_pairing"));
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add("↻ Recharger les widgets", null, (_, _) => Dispatcher.Invoke(() => DesktopWebView.Reload()));
        menu.Items.Add("✕ Quitter l'environnement Toi & moi", null, (_, _) =>
        {
            _isClosing = true;
            Dispatcher.Invoke(() =>
            {
                Close();
                System.Windows.Application.Current.Shutdown();
            });
        });

        _trayIcon = new NotifyIcon
        {
            Icon = _generatedHeartIcon,
            Text = "Toi & moi · Bureau Windows 11",
            Visible = true,
            ContextMenuStrip = menu
        };
        _trayIcon.DoubleClick += (_, _) => SendShellAction("toggle_start");
    }

    private static System.Drawing.Icon CreateHeartTrayIcon()
    {
        using var bmp = new Bitmap(32, 32);
        using (var g = Graphics.FromImage(bmp))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.Clear(Color.Transparent);

            using var bgBrush = new SolidBrush(Color.FromArgb(255, 234, 181, 202));
            using var path = new GraphicsPath();
            int r = 8;
            path.AddArc(1, 1, r * 2, r * 2, 180, 90);
            path.AddArc(31 - r * 2, 1, r * 2, r * 2, 270, 90);
            path.AddArc(31 - r * 2, 31 - r * 2, r * 2, r * 2, 0, 90);
            path.AddArc(1, 31 - r * 2, r * 2, r * 2, 90, 90);
            path.CloseFigure();
            g.FillPath(bgBrush, path);

            using var heartPath = new GraphicsPath();
            heartPath.AddBezier(16f, 24f, 6f, 18f, 6f, 10f, 11.5f, 9f);
            heartPath.AddBezier(11.5f, 9f, 14f, 8.5f, 15.5f, 10.5f, 16f, 12f);
            heartPath.AddBezier(16f, 12f, 16.5f, 10.5f, 18f, 8.5f, 20.5f, 9f);
            heartPath.AddBezier(20.5f, 9f, 26f, 10f, 26f, 18f, 16f, 24f);
            using var heartBrush = new SolidBrush(Color.FromArgb(255, 35, 24, 38));
            g.FillPath(heartBrush, heartPath);
        }
        return System.Drawing.Icon.FromHandle(bmp.GetHicon());
    }

    private void MainWindow_Closing(object? sender, System.ComponentModel.CancelEventArgs e)
    {
        if (!_isClosing)
        {
            e.Cancel = true;
            return;
        }

        SystemEvents.DisplaySettingsChanged -= OnDisplaySettingsChanged;
        if (_hwnd != IntPtr.Zero)
        {
            UnregisterHotKey(_hwnd, HOTKEY_ID_TOGGLE_START);
            _hwndSource?.RemoveHook(WndProc);
        }
        if (_trayIcon != null)
        {
            _trayIcon.Visible = false;
            _trayIcon.Dispose();
            _trayIcon = null;
        }
        _generatedHeartIcon?.Dispose();
    }
}
