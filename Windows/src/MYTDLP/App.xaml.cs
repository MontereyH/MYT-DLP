using System.Windows;
using MYTDLP.Views;
using MYTDLPCore.Models;
using MYTDLPCore.Services;

namespace MYTDLP;

public partial class App : Application
{
    public SettingsStore SettingsStore { get; private set; } = null!;
    public DependencyManager DependencyManager { get; private set; } = null!;
    public DownloadManager DownloadManager { get; private set; } = null!;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);

        SettingsStore = new SettingsStore();
        DependencyManager = new DependencyManager();
        DownloadManager = new DownloadManager(SettingsStore, DependencyManager);

        var mainWindow = new MainWindow(SettingsStore, DependencyManager, DownloadManager);
        MainWindow = mainWindow;
        mainWindow.Show();

        // Startup grace delay: refresh dependency status and wait 1.5s concurrently
        // so already-installed tools never flash a false "SETUP NEEDED" banner.
        _ = RunStartupDependencyChecksAsync();
    }

    private async Task RunStartupDependencyChecksAsync()
    {
        var statusTask = DependencyManager.RefreshStatusAsync();
        var graceTask = DependencyManager.WaitForInstallPromptGracePeriodAsync();
        await Task.WhenAll(statusTask, graceTask);
        await DependencyManager.CheckLatestVersionsAsync();
    }

    protected override void OnExit(ExitEventArgs e)
    {
        DownloadManager?.CancelAll();
        base.OnExit(e);
    }
}
