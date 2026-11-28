using System;
using System.Collections.Generic;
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
using System.Windows.Threading;
using Microsoft.Web.WebView2.Core;
using Microsoft.Win32;

namespace ToiEtMoi.DesktopShell;

public partial class MainWindow : Window
{
    private const int WM_HOTKEY = 0x0312;
    private const int WM_SYSCOMMAND = 0x0112;
    private const int SC_MINIMIZE = 0xF020;

    private const int HOTKEY_ID_TOGGLE_START = 0x4242;
    private const uint MOD_CONTROL = 0x0002;
    private const uint MOD_SHIFT = 0x0004;
    private const uint VK_SPACE = 0x20;

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool RegisterHotKey(IntPtr hWnd, int id, uint fsModifiers, uint vk);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern bool UnregisterHotKey(IntPtr hWnd, int id);

    private sealed class HitRect
    {
        public double L { get; set; }
        public double T { get; set; }
        public double R { get; set; }
        public double B { get; set; }
    }

    private IntPtr _hwnd;
    private HwndSource? _hwndSource;
    private CoreWebView2Environment? _sharedEnv;
    private DockWindow? _dockWindow;
    private NotifyIcon? _trayIcon;
    private System.Drawing.Icon? _generatedHeartIcon;
    private readonly DispatcherTimer _hitTestTimer;
    private List<HitRect> _hitRects = new();
    private bool _hasReceivedHitRects;
    private bool _overlayOpen;
    private bool _isClosing;

    public IntPtr Handle => _hwnd;

    public MainWindow()
    {
        InitializeComponent();
        FitToDesktopArea();

        SystemEvents.DisplaySettingsChanged += OnDisplaySettingsChanged;
        Loaded += MainWindow_Loaded;
        Deactivated += MainWindow_Deactivated;
        Closing += MainWindow_Closing;

        _hitTestTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(35) };
        _hitTestTimer.Tick += (_, _) => UpdateClickThrough();
    }

    private void OnDisplaySettingsChanged(object? sender, EventArgs e)
    {
        Dispatcher.Invoke(FitToDesktopArea);
    }

    private void FitToDesktopArea()
    {
        Left = 0;
        Top = 0;
        Width = SystemParameters.PrimaryScreenWidth;
        Height = Math.Max(480, SystemParameters.PrimaryScreenHeight - DockWindow.DockHeightDip);
    }

    protected override void OnSourceInitialized(EventArgs e)
    {
        base.OnSourceInitialized(e);
        _hwnd = new WindowInteropHelper(this).Handle;
        if (_hwnd == IntPtr.Zero) return;

        DesktopIntegration.PrepareToolWindowStyle(_hwnd);
        DesktopIntegration.PlaceAboveDesktop(_hwnd);

        _hwndSource = HwndSource.FromHwnd(_hwnd);
        _hwndSource?.AddHook(WndProc);

        // Raccourci global Ctrl + Shift + Espace pour ouvrir/fermer le menu Toi & moi
        RegisterHotKey(_hwnd, HOTKEY_ID_TOGGLE_START, MOD_CONTROL | MOD_SHIFT, VK_SPACE);
    }

    private IntPtr WndProc(IntPtr hwnd, int msg, IntPtr wParam, IntPtr lParam, ref bool handled)
    {
        if (msg == WM_SYSCOMMAND && (wParam.ToInt32() & 0xFFF0) == SC_MINIMIZE)
        {
            // Empêcher Win+D de minimiser la couche de widgets
            handled = true;
            return IntPtr.Zero;
        }
        if (msg == WM_HOTKEY && wParam.ToInt32() == HOTKEY_ID_TOGGLE_START)
        {
            TriggerOverlayAction("toggle_start");
            handled = true;
        }
        return IntPtr.Zero;
    }

    private void MainWindow_Deactivated(object? sender, EventArgs e)
    {
        if (!_overlayOpen)
        {
            DesktopIntegration.PlaceAboveDesktop(_hwnd);
        }
    }

    private void UpdateClickThrough()
    {
        if (_hwnd == IntPtr.Zero) return;

        IntPtr fg = DesktopIntegration.GetForegroundWindow();
        _dockWindow?.TrackExternalForeground(fg);

        if (_overlayOpen)
        {
            DesktopIntegration.SetWindowClickThrough(_hwnd, false);
            return;
        }

        if (!_hasReceivedHitRects)
        {
            DesktopIntegration.SetWindowClickThrough(_hwnd, false);
            return;
        }

        if (!DesktopIntegration.GetCursorPos(out var pt) || !DesktopIntegration.GetWindowRect(_hwnd, out var wr))
        {
            return;
        }

        double width = Math.Max(1, wr.Right - wr.Left);
        double height = Math.Max(1, wr.Bottom - wr.Top);
        double nx = (pt.X - wr.Left) / width;
        double ny = (pt.Y - wr.Top) / height;

        if (nx < 0 || nx > 1 || ny < 0 || ny >= 1)
        {
            DesktopIntegration.SetWindowClickThrough(_hwnd, true);
            return;
        }

        bool overWidget = false;
        for (int i = 0; i < _hitRects.Count; i++)
        {
            var r = _hitRects[i];
            if (nx >= r.L && nx <= r.R && ny >= r.T && ny <= r.B)
            {
                overWidget = true;
                break;
            }
        }

        DesktopIntegration.SetWindowClickThrough(_hwnd, !overWidget);
    }

    private async void MainWindow_Loaded(object sender, RoutedEventArgs e)
    {
        SetupTrayIcon();
        DesktopIntegration.SetDesktopIconsVisible(false);
        await EnsureDaemonRunningAsync();
        await InitializeWebViewAsync();

        if (_sharedEnv != null)
        {
            _dockWindow = new DockWindow(_sharedEnv, this);
            _dockWindow.Show();
        }

        DesktopIntegration.PlaceAboveDesktop(_hwnd);
        _hitTestTimer.Start();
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
                Process.Start(new ProcessStartInfo
                {
                    FileName = "pythonw.exe",
                    Arguments = $"\"{daemonPath}\"",
                    WorkingDirectory = Path.GetDirectoryName(daemonPath) ?? Environment.CurrentDirectory,
                    CreateNoWindow = true,
                    UseShellExecute = false,
                });
            }
            catch
            {
                try
                {
                    Process.Start(new ProcessStartInfo
                    {
                        FileName = "python.exe",
                        Arguments = $"\"{daemonPath}\"",
                        WorkingDirectory = Path.GetDirectoryName(daemonPath) ?? Environment.CurrentDirectory,
                        CreateNoWindow = true,
                        UseShellExecute = false,
                    });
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

            _sharedEnv = await CoreWebView2Environment.CreateAsync(null, userDataFolder);
            await DesktopWebView.EnsureCoreWebView2Async(_sharedEnv);

            DesktopWebView.DefaultBackgroundColor = System.Drawing.Color.Transparent;
            DesktopWebView.CoreWebView2.Settings.AreDefaultContextMenusEnabled = false;
            DesktopWebView.CoreWebView2.Settings.AreDevToolsEnabled = false;
            DesktopWebView.CoreWebView2.Settings.IsStatusBarEnabled = false;
            DesktopWebView.CoreWebView2.Settings.IsZoomControlEnabled = false;

            DesktopWebView.CoreWebView2.WebMessageReceived += (_, args) =>
            {
                try
                {
                    using var doc = JsonDocument.Parse(args.WebMessageAsJson);
                    var root = doc.RootElement;
                    if (!root.TryGetProperty("type", out var typeProp)) return;
                    string? msgType = typeProp.GetString();

                    if (msgType == "overlay_open")
                    {
                        _overlayOpen = true;
                        DesktopIntegration.SetWindowClickThrough(_hwnd, false);
                        Topmost = true;
                        Activate();
                        DesktopIntegration.SetForegroundWindow(_hwnd);
                        DesktopWebView.Focus();
                    }
                    else if (msgType == "overlay_closed")
                    {
                        _overlayOpen = false;
                        Topmost = false;
                        DesktopIntegration.PlaceAboveDesktop(_hwnd);
                    }
                    else if (msgType == "hit_rects" && root.TryGetProperty("rects", out var rectsProp) && rectsProp.ValueKind == JsonValueKind.Array)
                    {
                        var next = new List<HitRect>();
                        foreach (var el in rectsProp.EnumerateArray())
                        {
                            if (el.TryGetProperty("l", out var l) &&
                                el.TryGetProperty("t", out var t) &&
                                el.TryGetProperty("r", out var r) &&
                                el.TryGetProperty("b", out var b))
                            {
                                next.Add(new HitRect
                                {
                                    L = l.GetDouble(),
                                    T = t.GetDouble(),
                                    R = r.GetDouble(),
                                    B = b.GetDouble(),
                                });
                            }
                        }
                        _hitRects = next;
                        _hasReceivedHitRects = true;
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

    public void TriggerOverlayAction(string action)
    {
        Dispatcher.Invoke(() =>
        {
            if (action != "close_overlays")
            {
                _overlayOpen = true;
                DesktopIntegration.SetWindowClickThrough(_hwnd, false);
                Topmost = true;
                Activate();
                DesktopIntegration.SetForegroundWindow(_hwnd);
                DesktopWebView.Focus();
            }

            if (DesktopWebView.CoreWebView2 == null) return;
            string json = JsonSerializer.Serialize(new { type = "shell_action", action });
            DesktopWebView.CoreWebView2.PostWebMessageAsJson(json);
        });
    }

    private void SetupTrayIcon()
    {
        _generatedHeartIcon = CreateHeartTrayIcon();
        var menu = new ContextMenuStrip();

        menu.Items.Add("♡ Ouvrir le menu Toi & moi (Ctrl+Shift+Espace)", null, (_, _) => TriggerOverlayAction("toggle_start"));
        menu.Items.Add("🎨 Personnaliser le décor (J1 / J2)", null, (_, _) => TriggerOverlayAction("toggle_decor"));
        menu.Items.Add("✥ Déplacer / Verrouiller les widgets", null, (_, _) => TriggerOverlayAction("toggle_edit_mode"));
        menu.Items.Add("📱 Relier nos appareils (QR Code)", null, (_, _) => TriggerOverlayAction("open_pairing"));
        menu.Items.Add("🗂 Afficher / Masquer les icônes du bureau", null, (_, _) =>
        {
            DesktopIntegration.SetDesktopIconsVisible(!DesktopIntegration.IsDesktopIconsVisible());
        });
        menu.Items.Add(new ToolStripSeparator());
        menu.Items.Add("↻ Recharger les widgets", null, (_, _) => Dispatcher.Invoke(() =>
        {
            DesktopWebView.Reload();
            _dockWindow?.ReloadDock();
        }));
        menu.Items.Add("✕ Quitter l'environnement Toi & moi", null, (_, _) =>
        {
            _isClosing = true;
            Dispatcher.Invoke(() =>
            {
                _dockWindow?.ForceClose();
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
        _trayIcon.DoubleClick += (_, _) => TriggerOverlayAction("toggle_start");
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

        _hitTestTimer.Stop();
        SystemEvents.DisplaySettingsChanged -= OnDisplaySettingsChanged;
        DesktopIntegration.RestoreStockTaskbar();
        DesktopIntegration.RestoreDesktopIconsIfNeeded();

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
