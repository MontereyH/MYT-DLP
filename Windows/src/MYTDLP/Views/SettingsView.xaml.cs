using System.Collections.Specialized;
using System.ComponentModel;
using System.Windows;
using System.Windows.Controls;
using MYTDLP.Helpers;
using MYTDLP.Theme;
using MYTDLPCore.Models;
using MYTDLPCore.Services;

namespace MYTDLP.Views;

public partial class SettingsView : UserControl
{
    private SettingsStore _settingsStore = null!;
    private DependencyManager _dependencyManager = null!;
    private bool _isInitializingCombo;

    public SettingsView()
    {
        InitializeComponent();
    }

    public void Initialize(SettingsStore settingsStore, DependencyManager dependencyManager)
    {
        _settingsStore = settingsStore;
        _dependencyManager = dependencyManager;

        ToolsItemsControl.ItemsSource = _dependencyManager.ToolList;
        BinPathText.Text = _dependencyManager.BinDirectory;
        BinPathText.ToolTip = _dependencyManager.BinDirectory;

        _isInitializingCombo = true;
        CookieBrowserComboBox.Items.Clear();
        foreach (var src in BrowserCookieSourceExtensions.AllSources)
        {
            CookieBrowserComboBox.Items.Add(new ComboBoxItem { Content = src.DisplayName(), Tag = src });
        }
        _isInitializingCombo = false;

        _settingsStore.SettingsChanged += OnSettingsChanged;
        _dependencyManager.PropertyChanged += OnDependencyManagerChanged;
        _dependencyManager.InstallLogs.CollectionChanged += OnInstallLogsChanged;

        RefreshAll();
    }

    private void OnSettingsChanged(object? sender, EventArgs e)
    {
        Dispatcher.Invoke(RefreshSettingsControls);
    }

    private void OnDependencyManagerChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.Invoke(RefreshDependencyControls);
    }

    private void OnInstallLogsChanged(object? sender, NotifyCollectionChangedEventArgs e)
    {
        Dispatcher.Invoke(RefreshDependencyLogs);
    }

    private void RefreshAll()
    {
        RefreshDependencyControls();
        RefreshDependencyLogs();
        RefreshSettingsControls();
    }

    private void RefreshDependencyControls()
    {
        CheckUpdatesBtn.IsEnabled = !_dependencyManager.IsBusy && !_dependencyManager.IsCheckingUpdates;
        InstallAllBtn.IsEnabled = !_dependencyManager.IsBusy;
        InstallAllBtn.Content = _dependencyManager.IsBusy ? "UPDATING..." : "↻ INSTALL / UPDATE ALL";

        if (!string.IsNullOrEmpty(_dependencyManager.LastError))
        {
            DepErrorText.Text = _dependencyManager.LastError;
            DepErrorBanner.Visibility = Visibility.Visible;
        }
        else
        {
            DepErrorBanner.Visibility = Visibility.Collapsed;
        }
    }

    private void RefreshDependencyLogs()
    {
        var hasLogs = _dependencyManager.InstallLogs.Count > 0;
        InstallerLogSection.Visibility = hasLogs ? Visibility.Visible : Visibility.Collapsed;
        if (hasLogs)
        {
            InstallerLogTextBox.Text = _dependencyManager.InstallLogText;
            InstallerLogTextBox.ScrollToEnd();
        }
    }

    private void RefreshSettingsControls()
    {
        var s = _settingsStore.Settings;

        DownloadDirPathText.Text = s.DownloadDirectoryPath;
        DownloadDirPathText.ToolTip = s.ResolvedDownloadDirectory;

        PlaylistSubfolderToggle.IsChecked = s.CreatePlaylistSubfolder;
        EmbedMetadataToggle.IsChecked = s.EmbedMetadata;
        EmbedThumbnailToggle.IsChecked = s.EmbedThumbnail;

        // YouTube Default Format Chips
        DefaultYtFormatPanel.Children.Clear();
        foreach (var fmt in OutputFormatExtensions.AllFormats)
        {
            var captured = fmt;
            var chip = new NeoChip
            {
                Content = fmt.DisplayName(),
                IsChecked = s.DefaultYouTubeFormat == fmt,
                ActiveBrush = NeoPalette.Yellow,
                Margin = new Thickness(0, 0, 6, 6)
            };
            chip.Click += (_, _) => _settingsStore.DefaultYouTubeFormat = captured;
            DefaultYtFormatPanel.Children.Add(chip);
        }

        // YouTube Default Resolution Chips
        DefaultYtResolutionSection.Visibility = s.DefaultYouTubeFormat.Kind() == MediaKind.Video
            ? Visibility.Visible
            : Visibility.Collapsed;
        DefaultYtResolutionPanel.Children.Clear();
        foreach (var res in VideoResolutionExtensions.AllResolutions)
        {
            var captured = res;
            var chip = new NeoChip
            {
                Content = res.ShortLabel(),
                IsChecked = s.DefaultYouTubeResolution == res,
                ActiveBrush = NeoPalette.Mint,
                Margin = new Thickness(0, 0, 6, 6)
            };
            chip.Click += (_, _) => _settingsStore.DefaultYouTubeResolution = captured;
            DefaultYtResolutionPanel.Children.Add(chip);
        }

        // YouTube Music Default Format Chips
        DefaultYtmFormatPanel.Children.Clear();
        foreach (var fmt in OutputFormatExtensions.AudioFormats)
        {
            var captured = fmt;
            var chip = new NeoChip
            {
                Content = fmt.DisplayName(),
                IsChecked = s.DefaultYouTubeMusicFormat == fmt,
                ActiveBrush = NeoPalette.Yellow,
                Margin = new Thickness(0, 0, 6, 6)
            };
            chip.Click += (_, _) => _settingsStore.DefaultYouTubeMusicFormat = captured;
            DefaultYtmFormatPanel.Children.Add(chip);
        }

        // YouTube Music Bitrate vs Lossless
        var supportsBitrate = s.DefaultYouTubeMusicFormat.SupportsBitrate();
        DefaultYtmBitrateSection.Visibility = supportsBitrate ? Visibility.Visible : Visibility.Collapsed;
        DefaultYtmLosslessBadge.Visibility = supportsBitrate ? Visibility.Collapsed : Visibility.Visible;

        DefaultYtmBitratePanel.Children.Clear();
        foreach (var rate in AudioBitrateExtensions.AllBitrates)
        {
            var captured = rate;
            var chip = new NeoChip
            {
                Content = rate.ShortLabel(),
                IsChecked = s.DefaultYouTubeMusicBitrate == rate,
                ActiveBrush = NeoPalette.Mint,
                Margin = new Thickness(0, 0, 6, 6)
            };
            chip.Click += (_, _) => _settingsStore.DefaultYouTubeMusicBitrate = captured;
            DefaultYtmBitratePanel.Children.Add(chip);
        }

        // Max Concurrent Downloads Chips (1..4)
        ConcurrencyChipsPanel.Children.Clear();
        for (var c = 1; c <= 4; c++)
        {
            var captured = c;
            var chip = new NeoChip
            {
                Content = c.ToString(),
                IsChecked = s.MaxConcurrentDownloads == c,
                ActiveBrush = NeoPalette.Cyan,
                Margin = new Thickness(c == 1 ? 0 : 6, 0, 0, 0)
            };
            chip.Click += (_, _) => _settingsStore.MaxConcurrentDownloads = captured;
            ConcurrencyChipsPanel.Children.Add(chip);
        }

        // Cookies Dropdown & Helpers
        _isInitializingCombo = true;
        CookieBrowserComboBox.SelectedIndex = Array.IndexOf(BrowserCookieSourceExtensions.AllSources, s.CookieBrowser);
        _isInitializingCombo = false;

        ChromiumCookieTipBanner.Visibility = s.CookieBrowser.IsChromiumOnWindows()
            ? Visibility.Visible
            : Visibility.Collapsed;

        var isCookiesFile = s.CookieBrowser == BrowserCookieSource.CookiesFile;
        CookiesFileRow.Visibility = isCookiesFile ? Visibility.Visible : Visibility.Collapsed;
        if (isCookiesFile)
        {
            var hasPath = !string.IsNullOrWhiteSpace(s.CookiesFilePath);
            CookiesFilePathText.Text = hasPath ? s.CookiesFilePath : "No cookies.txt selected";
            CookiesFilePathText.Foreground = hasPath ? NeoPalette.Ink : NeoPalette.SubtleInk;
            CookiesFilePathText.ToolTip = hasPath ? s.CookiesFilePath : null;
            ClearCookiesFileBtn.Visibility = hasPath ? Visibility.Visible : Visibility.Collapsed;
        }
    }

    // MARK: - Event Handlers

    private async void OnCheckUpdatesClick(object sender, RoutedEventArgs e)
    {
        await _dependencyManager.RefreshStatusAsync();
        await _dependencyManager.CheckLatestVersionsAsync();
    }

    private async void OnInstallAllClick(object sender, RoutedEventArgs e)
    {
        await _dependencyManager.InstallOrUpdateAllAsync();
    }

    private async void OnInstallSingleToolClick(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: DependencyInfo info } && !_dependencyManager.IsBusy)
        {
            await _dependencyManager.InstallOrUpdateAsync(info.Id);
        }
    }

    private void OnClearInstallLogsClick(object sender, RoutedEventArgs e) => _dependencyManager.ClearLogs();

    private void OnOpenBinFolderClick(object sender, RoutedEventArgs e) =>
        ExplorerHelper.OpenFolder(_dependencyManager.BinDirectory);

    private void OnChooseDownloadFolderClick(object sender, RoutedEventArgs e)
    {
        var picked = ExplorerHelper.ChooseFolder("Select Download Folder", _settingsStore.Settings.ResolvedDownloadDirectory);
        if (!string.IsNullOrEmpty(picked))
            _settingsStore.DownloadDirectoryPath = picked;
    }

    private void OnOpenDownloadFolderClick(object sender, RoutedEventArgs e)
    {
        _settingsStore.EnsureDownloadDirectoryExists();
        ExplorerHelper.OpenFolder(_settingsStore.Settings.ResolvedDownloadDirectory);
    }

    private void OnResetDownloadFolderClick(object sender, RoutedEventArgs e) =>
        _settingsStore.ResetDownloadDirectory();

    private void OnPlaylistSubfolderToggleClick(object sender, RoutedEventArgs e) =>
        _settingsStore.CreatePlaylistSubfolder = PlaylistSubfolderToggle.IsChecked == true;

    private void OnEmbedMetadataToggleClick(object sender, RoutedEventArgs e) =>
        _settingsStore.EmbedMetadata = EmbedMetadataToggle.IsChecked == true;

    private void OnEmbedThumbnailToggleClick(object sender, RoutedEventArgs e) =>
        _settingsStore.EmbedThumbnail = EmbedThumbnailToggle.IsChecked == true;

    private void OnCookieBrowserChanged(object sender, SelectionChangedEventArgs e)
    {
        if (_isInitializingCombo) return;
        if (CookieBrowserComboBox.SelectedItem is ComboBoxItem { Tag: BrowserCookieSource src })
        {
            _settingsStore.CookieBrowser = src;
        }
    }

    private void OnChooseCookiesFileClick(object sender, RoutedEventArgs e)
    {
        var picked = ExplorerHelper.ChooseCookiesFile(_settingsStore.CookiesFilePath);
        if (!string.IsNullOrEmpty(picked))
            _settingsStore.CookiesFilePath = picked;
    }

    private void OnClearCookiesFileClick(object sender, RoutedEventArgs e) =>
        _settingsStore.CookiesFilePath = string.Empty;
}
