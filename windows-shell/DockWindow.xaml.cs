using System;
using System.Drawing;
using System.Text.Json;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using Microsoft.Web.WebView2.Core;
using Microsoft.Win32;

namespace ToiEtMoi.DesktopShell;

public partial class DockWindow : Window
{
    public const double DockHeightDip = 62.0;

    private readonly CoreWebView2Environment _env;
    private readonly MainWindow _desktopWindow;
    private readonly DispatcherTimer _tasksTimer;
    private readonly JsonSerializerOptions _jsonOptions = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase };

    private IntPtr _hwnd;
    private IntPtr _lastExternalForeground;
    private bool _closing;

    public IntPtr Handle => _hwnd;

    public DockWindow(CoreWebView2Environment env, MainWindow desktopWindow)
    {
        _env = env;
        _desktopWindow = desktopWindow;

        InitializeComponent();
        FitToBottom();

        SystemEvents.DisplaySettingsChanged += OnDisplaySettingsChanged;
        Loaded += DockWindow_Loaded;
        Closing += DockWindow_Closing;

        _tasksTimer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(900) };
        _tasksTimer.Tick += (_, _) => PublishDockState();
    }

    private void OnDisplaySettingsChanged(object? sender, EventArgs e)
    {
        Dispatcher.Invoke(() =>
        {
            FitToBottom();
            if (_hwnd != IntPtr.Zero)
            {
                var dpi = VisualTreeHelper.GetDpi(this);
                DesktopIntegration.RegisterDockAppBar(_hwnd, (int)Math.Round(DockHeightDip * dpi.DpiScaleY));
            }
        });
    }

    private void FitToBottom()
    {
        double screenW = SystemParameters.PrimaryScreenWidth;
        double screenH = SystemParameters.PrimaryScreenHeight;
        Left = 0;
        Top = Math.Max(0, screenH - DockHeightDip);
        Width = screenW;
        Height = DockHeightDip;
    }

    protected override void OnSourceInitialized(EventArgs e)
    {
        base.OnSourceInitialized(e);
        _hwnd = new WindowInteropHelper(this).Handle;
        if (_hwnd == IntPtr.Zero) return;

        var src = HwndSource.FromHwnd(_hwnd);
        if (src?.CompositionTarget != null)
        {
            src.CompositionTarget.BackgroundColor = System.Windows.Media.Colors.Transparent;
        }
        DesktopIntegration.EnableDwmGlassTransparency(_hwnd);
        DesktopIntegration.PrepareToolWindowStyle(_hwnd);
        var dpi = VisualTreeHelper.GetDpi(this);
        DesktopIntegration.RegisterDockAppBar(_hwnd, (int)Math.Round(DockHeightDip * dpi.DpiScaleY));
        DesktopIntegration.SetStockTaskbarAutoHide(true);
    }

    private async void DockWindow_Loaded(object sender, RoutedEventArgs e)
    {
        try
        {
            await DockWebView.EnsureCoreWebView2Async(_env);
            DockWebView.DefaultBackgroundColor = System.Drawing.Color.Transparent;
            DockWebView.CoreWebView2.Settings.AreDefaultContextMenusEnabled = false;
            DockWebView.CoreWebView2.Settings.AreDevToolsEnabled = false;
            DockWebView.CoreWebView2.Settings.IsStatusBarEnabled = false;
            DockWebView.CoreWebView2.Settings.IsZoomControlEnabled = false;

            DockWebView.CoreWebView2.WebMessageReceived += (_, args) =>
            {
                try
                {
                    using var doc = JsonDocument.Parse(args.WebMessageAsJson);
                    var root = doc.RootElement;
                    if (!root.TryGetProperty("type", out var tProp)) return;
                    string? msgType = tProp.GetString();

                    if (msgType == "dock_cmd" && root.TryGetProperty("action", out var aProp))
                    {
                        string action = aProp.GetString() ?? "";
                        if (action == "toggle_desktop_icons")
                        {
                            DesktopIntegration.SetDesktopIconsVisible(!DesktopIntegration.IsDesktopIconsVisible());
                            PublishDockState();
                        }
                        else if (action == "show_desktop")
                        {
                            DesktopIntegration.MinimizeAllNormalWindows(_desktopWindow.Handle, _hwnd);
                            _desktopWindow.TriggerOverlayAction("close_overlays");
                            PublishDockState();
                        }
                        else if (action is "quick_settings" or "notifications" or "task_view" or "vdesk_new" or "vdesk_prev" or "vdesk_next")
                        {
                            DesktopIntegration.SendWinShortcut(action);
                        }
                        else
                        {
                            _desktopWindow.TriggerOverlayAction(action);
                        }
                    }
                    else if (msgType == "task_click" && root.TryGetProperty("hwnd", out var hProp) && hProp.TryGetInt64(out long targetHwnd))
                    {
                        DesktopIntegration.ToggleOrActivateWindow(targetHwnd, _lastExternalForeground);
                        PublishDockState();
                    }
                    else if (msgType == "task_close" && root.TryGetProperty("hwnd", out var cProp) && cProp.TryGetInt64(out long closeHwnd))
                    {
                        DesktopIntegration.CloseWindow(closeHwnd);
                        PublishDockState();
                    }
                }
                catch
                {
                    // Ignore malformed messages from WebView2
                }
            };

            DockWebView.CoreWebView2.NavigationCompleted += (_, _) => PublishDockState();
            DockWebView.CoreWebView2.Navigate("http://127.0.0.1:8765/desktop?mode=dock");
            _tasksTimer.Start();
        }
        catch (Exception ex)
        {
            System.Windows.MessageBox.Show(
                $"Erreur Dock WebView2 :\n{ex.Message}",
                "Toi & moi · Dock Windows 11",
                MessageBoxButton.OK,
                MessageBoxImage.Warning
            );
        }
    }

    internal void TrackExternalForeground(IntPtr fg)
    {
        if (fg != IntPtr.Zero && fg != _hwnd && fg != _desktopWindow.Handle)
            _lastExternalForeground = fg;
    }

    public void ReloadDock()
    {
        Dispatcher.Invoke(() => DockWebView.Reload());
    }

    private void PublishDockState()
    {
        if (DockWebView.CoreWebView2 == null) return;
        IntPtr fg = DesktopIntegration.GetForegroundWindow();
        TrackExternalForeground(fg);

        var tasks = DesktopIntegration.GetOpenAppWindows(_desktopWindow.Handle, _hwnd, _lastExternalForeground);
        string json = JsonSerializer.Serialize(new
        {
            type = "dock_state",
            tasks,
            iconsVisible = DesktopIntegration.IsDesktopIconsVisible(),
            battery = DesktopIntegration.GetBatteryStatus(),
        }, _jsonOptions);
        DockWebView.CoreWebView2.PostWebMessageAsJson(json);
    }

    public void ForceClose()
    {
        _closing = true;
        Close();
    }

    private void DockWindow_Closing(object? sender, System.ComponentModel.CancelEventArgs e)
    {
        if (!_closing)
        {
            e.Cancel = true;
            return;
        }
        _tasksTimer.Stop();
        SystemEvents.DisplaySettingsChanged -= OnDisplaySettingsChanged;
        DesktopIntegration.UnregisterDockAppBar(_hwnd);
        DesktopIntegration.RestoreStockTaskbar();
    }
}
