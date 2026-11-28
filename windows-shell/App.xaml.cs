using System;
using System.Threading;
using System.Windows;

namespace ToiEtMoi.DesktopShell;

public partial class App : System.Windows.Application
{
    private Mutex? _singleInstanceMutex;
    private MainWindow? _mainWindow;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);

        _singleInstanceMutex = new Mutex(true, "Global\\ToiEtMoi_Windows11_DesktopShell", out bool createdNew);
        if (!createdNew)
        {
            Shutdown(0);
            return;
        }

        AppDomain.CurrentDomain.ProcessExit += (_, _) =>
        {
            DesktopIntegration.RestoreStockTaskbar();
            DesktopIntegration.RestoreDesktopIconsIfNeeded();
        };

        _mainWindow = new MainWindow();
        MainWindow = _mainWindow;
        _mainWindow.Show();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        DesktopIntegration.RestoreStockTaskbar();
        DesktopIntegration.RestoreDesktopIconsIfNeeded();
        try
        {
            _singleInstanceMutex?.ReleaseMutex();
            _singleInstanceMutex?.Dispose();
        }
        catch
        {
            // Ignore mutex cleanup errors on exit
        }
        base.OnExit(e);
    }
}
