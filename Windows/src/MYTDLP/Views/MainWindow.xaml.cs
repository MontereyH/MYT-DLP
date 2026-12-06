using System.Collections.Specialized;
using System.ComponentModel;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media.Imaging;
using MYTDLP.Theme;
using MYTDLPCore.Models;
using MYTDLPCore.Services;

namespace MYTDLP.Views;

public enum AppTab
{
    Download,
    Batch,
    Queue,
    Settings
}

public partial class MainWindow : Window
{
    private readonly SettingsStore _settingsStore;
    private readonly DependencyManager _dependencyManager;
    private readonly DownloadManager _downloadManager;

    private AppTab _selectedTab = AppTab.Download;

    public MainWindow(
        SettingsStore settingsStore,
        DependencyManager dependencyManager,
        DownloadManager downloadManager)
    {
        InitializeComponent();

        _settingsStore = settingsStore;
        _dependencyManager = dependencyManager;
        _downloadManager = downloadManager;

        TryLoadWindowIcon();

        DownloadView.Initialize(_settingsStore, _dependencyManager, _downloadManager, SelectTab);
        BatchView.Initialize(_settingsStore, _dependencyManager, _downloadManager, SelectTab);
        QueueTabView.Initialize(_downloadManager, SelectTab);
        SettingsTabView.Initialize(_settingsStore, _dependencyManager);

        _dependencyManager.PropertyChanged += OnDependencyManagerChanged;
        _downloadManager.PropertyChanged += OnDownloadManagerChanged;
        _downloadManager.BatchEntries.CollectionChanged += OnBatchEntriesChanged;

        PreviewKeyDown += OnWindowPreviewKeyDown;

        SelectTab(AppTab.Download);
        UpdateDependencyPill();
        UpdateTabBadges();
    }

    private void TryLoadWindowIcon()
    {
        try
        {
            Icon = BitmapFrame.Create(new Uri("pack://application:,,,/Assets/AppIcon.ico", UriKind.Absolute));
        }
        catch
        {
            // Fallback to embedded Win32 ApplicationIcon
        }
    }

    public void SelectTab(AppTab tab)
    {
        _selectedTab = tab;

        DownloadView.Visibility = tab == AppTab.Download ? Visibility.Visible : Visibility.Collapsed;
        BatchView.Visibility = tab == AppTab.Batch ? Visibility.Visible : Visibility.Collapsed;
        QueueTabView.Visibility = tab == AppTab.Queue ? Visibility.Visible : Visibility.Collapsed;
        SettingsTabView.Visibility = tab == AppTab.Settings ? Visibility.Visible : Visibility.Collapsed;

        ApplyTabStyle(TabDownloadBtn, tab == AppTab.Download);
        ApplyTabStyle(TabBatchBtn, tab == AppTab.Batch);
        ApplyTabStyle(TabQueueBtn, tab == AppTab.Queue);
        ApplyTabStyle(TabSettingsBtn, tab == AppTab.Settings);
    }

    private static void ApplyTabStyle(NeoButton button, bool isSelected)
    {
        button.Fill = isSelected ? NeoPalette.Yellow : NeoPalette.Surface;
        button.ShadowOffset = isSelected ? 4.0 : 2.0;
    }

    private void OnTabClick(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement { Tag: string tag } && Enum.TryParse<AppTab>(tag, out var tab))
        {
            SelectTab(tab);
        }
    }

    private void OnDependencyPillClick(object sender, RoutedEventArgs e)
    {
        SelectTab(AppTab.Settings);
    }

    private void OnWindowPreviewKeyDown(object sender, KeyEventArgs e)
    {
        // Ctrl+, opens Settings (Windows counterpart to macOS Cmd+,)
        if (Keyboard.Modifiers == ModifierKeys.Control && e.Key == Key.OemComma)
        {
            SelectTab(AppTab.Settings);
            e.Handled = true;
        }
    }

    private void OnDependencyManagerChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.Invoke(UpdateDependencyPill);
    }

    private void OnDownloadManagerChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.Invoke(UpdateTabBadges);
    }

    private void OnBatchEntriesChanged(object? sender, NotifyCollectionChangedEventArgs e)
    {
        Dispatcher.Invoke(UpdateTabBadges);
    }

    private void UpdateTabBadges()
    {
        var batchCount = _downloadManager.BatchEntries.Count;
        BatchTabBadge.Visibility = batchCount > 0 ? Visibility.Visible : Visibility.Collapsed;
        BatchTabBadgeText.Text = batchCount.ToString();

        var queueCount = _downloadManager.ActiveCount + _downloadManager.QueuedCount;
        QueueTabBadge.Visibility = queueCount > 0 ? Visibility.Visible : Visibility.Collapsed;
        QueueTabBadgeText.Text = queueCount.ToString();
    }

    private void UpdateDependencyPill()
    {
        if (_dependencyManager.IsBusy)
        {
            DependencyPillText.Text = "INSTALLING...";
            DependencyPillBtn.Fill = NeoPalette.Cyan;
        }
        else if (!_dependencyManager.AreCoreDependenciesReady && !_dependencyManager.ShouldShowInstallPrompt)
        {
            DependencyPillText.Text = "CHECKING...";
            DependencyPillBtn.Fill = NeoPalette.MutedSurface;
        }
        else if (_dependencyManager.ShouldShowInstallPrompt)
        {
            DependencyPillText.Text = "SETUP NEEDED";
            DependencyPillBtn.Fill = NeoPalette.Coral;
        }
        else if (_dependencyManager.AnyUpdateAvailable)
        {
            DependencyPillText.Text = "UPDATE READY";
            DependencyPillBtn.Fill = NeoPalette.Yellow;
        }
        else
        {
            DependencyPillText.Text = "TOOLS READY";
            DependencyPillBtn.Fill = NeoPalette.Mint;
        }
    }
}
