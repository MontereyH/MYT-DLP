using System.Collections.Specialized;
using System.ComponentModel;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using MYTDLP.Helpers;
using MYTDLP.Theme;
using MYTDLPCore.Models;
using MYTDLPCore.Services;

namespace MYTDLP.Views;

public partial class DownloadWorkspaceView : UserControl
{
    private SettingsStore _settingsStore = null!;
    private DependencyManager _dependencyManager = null!;
    private DownloadManager _downloadManager = null!;
    private Action<AppTab> _navigateToTab = null!;

    private bool _singleVideoOnly = true;
    private MediaKind _selectedKind = MediaKind.Video;
    private OutputFormat _selectedFormat = OutputFormat.Mp4;
    private VideoResolution _selectedResolution = VideoResolution.Best;
    private AudioBitrate _selectedBitrate = AudioBitrate.K320;
    private bool _hasManualFormatOverride;
    private SourceKind? _lastAutoSource;
    private DownloadItem? _subscribedActiveItem;

    public DownloadWorkspaceView()
    {
        InitializeComponent();
    }

    public void Initialize(
        SettingsStore settingsStore,
        DependencyManager dependencyManager,
        DownloadManager downloadManager,
        Action<AppTab> navigateToTab)
    {
        _settingsStore = settingsStore;
        _dependencyManager = dependencyManager;
        _downloadManager = downloadManager;
        _navigateToTab = navigateToTab;

        _settingsStore.SettingsChanged += OnSettingsChanged;
        _dependencyManager.PropertyChanged += OnDependencyManagerChanged;
        _downloadManager.PropertyChanged += OnDownloadManagerChanged;
        _downloadManager.Items.CollectionChanged += OnDownloadItemsChanged;

        ApplyDefaultFormat(SourceKind.YouTube);
        RefreshAll();
    }

    private InputAnalysis CurrentAnalysis => UrlInspector.Analyze(UrlTextBox.Text);

    private void OnSettingsChanged(object? sender, EventArgs e)
    {
        Dispatcher.Invoke(() =>
        {
            if (!_hasManualFormatOverride)
            {
                var analysis = CurrentAnalysis;
                ApplyDefaultFormat(analysis.HasValidUrl ? analysis.PrimarySourceKind : SourceKind.YouTube);
            }
            RefreshDestinationLabel();
            RefreshUrlState();
            RefreshFormatControls();
        });
    }

    private void OnDependencyManagerChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.Invoke(() =>
        {
            RefreshMissingDepsBanner();
            RefreshUrlState();
        });
    }

    private void OnDownloadManagerChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.Invoke(() =>
        {
            RefreshPlaylistPicker();
            RefreshActiveStrip();
        });
    }

    private void OnDownloadItemsChanged(object? sender, NotifyCollectionChangedEventArgs e)
    {
        Dispatcher.Invoke(RefreshActiveStrip);
    }

    private void RefreshAll()
    {
        RefreshMissingDepsBanner();
        RefreshUrlState();
        RefreshFormatControls();
        RefreshDestinationLabel();
        RefreshPlaylistPicker();
        RefreshActiveStrip();
    }

    private void RefreshMissingDepsBanner()
    {
        MissingDepsBanner.Visibility = _dependencyManager.ShouldShowInstallPrompt
            ? Visibility.Visible
            : Visibility.Collapsed;
        MissingDepsInstallingBadge.Visibility = _dependencyManager.IsBusy
            ? Visibility.Visible
            : Visibility.Collapsed;
        MissingDepsButtonsPanel.Visibility = _dependencyManager.IsBusy
            ? Visibility.Collapsed
            : Visibility.Visible;
    }

    private void RefreshDestinationLabel()
    {
        var full = _settingsStore.Settings.ResolvedDownloadDirectory.TrimEnd('\\', '/');
        var name = Path.GetFileName(full);
        DestinationFolderNameText.Text = string.IsNullOrEmpty(name) ? full : name;
        DestinationFolderNameText.ToolTip = full;
    }

    private void RefreshUrlState()
    {
        var raw = UrlTextBox.Text;
        UrlPlaceholder.Visibility = string.IsNullOrEmpty(raw) ? Visibility.Visible : Visibility.Collapsed;
        ClearUrlBtn.Visibility = string.IsNullOrEmpty(raw) ? Visibility.Collapsed : Visibility.Visible;

        var analysis = CurrentAnalysis;

        if (analysis.HasValidUrl)
        {
            SourceBadge.Text = analysis.PrimarySourceKind.BadgeLabel();
            SourceBadge.Fill = NeoPalette.SourceBadgeBrush(analysis.PrimarySourceKind);
            SourceBadge.Visibility = Visibility.Visible;

            if (analysis.IsBatch)
            {
                CollectionTypeBadge.Text = $"BATCH ({analysis.Urls.Count})";
                CollectionTypeBadge.Fill = NeoPalette.Cyan;
                CollectionTypeBadge.Visibility = Visibility.Visible;
            }
            else if (analysis.IsPurePlaylist || (analysis.IsVideoInPlaylist && !_singleVideoOnly))
            {
                CollectionTypeBadge.Text = "PLAYLIST";
                CollectionTypeBadge.Fill = NeoPalette.Lavender;
                CollectionTypeBadge.Visibility = Visibility.Visible;
            }
            else
            {
                CollectionTypeBadge.Visibility = Visibility.Collapsed;
            }
        }
        else
        {
            SourceBadge.Visibility = Visibility.Collapsed;
            CollectionTypeBadge.Visibility = Visibility.Collapsed;
        }

        // Footer hint vs video-in-playlist chips
        if (analysis.IsVideoInPlaylist)
        {
            WatchInPlaylistTogglePanel.Visibility = Visibility.Visible;
            UrlHintText.Visibility = Visibility.Collapsed;
            SingleVideoChip.IsChecked = _singleVideoOnly;
            FullPlaylistChip.IsChecked = !_singleVideoOnly;
        }
        else if (analysis.HasValidUrl && analysis.PrimarySourceKind == SourceKind.YouTubeMusic)
        {
            WatchInPlaylistTogglePanel.Visibility = Visibility.Collapsed;
            UrlHintText.Visibility = Visibility.Visible;
            UrlHintText.Text = $"YT MUSIC DETECTED — AUTO-CONFIGURED FOR {_settingsStore.DefaultYouTubeMusicFormat.DisplayName()}";
            UrlHintText.Foreground = NeoPalette.Ink;
        }
        else
        {
            WatchInPlaylistTogglePanel.Visibility = Visibility.Collapsed;
            UrlHintText.Visibility = Visibility.Visible;
            UrlHintText.Text = "PRESS ENTER TO START · MULTI-LINE PASTE FOR BATCH";
            UrlHintText.Foreground = NeoPalette.SubtleInk;
        }

        // Primary CTA button
        var requiresInspect = analysis.RequiresInspectionFor(_singleVideoOnly);
        PrimaryActionBtn.Content = requiresInspect
            ? (analysis.IsBatch ? "☰ INSPECT BATCH" : "☰ LOAD PLAYLIST")
            : "↓ DOWNLOAD NOW";
        PrimaryActionBtn.Fill = analysis.HasValidUrl ? NeoPalette.Yellow : NeoPalette.MutedSurface;
        PrimaryActionBtn.IsEnabled = analysis.HasValidUrl && _dependencyManager.AreCoreDependenciesReady;

        // Format mode badge
        if (_hasManualFormatOverride)
        {
            FormatModeBadge.Text = "CUSTOM";
            FormatModeBadge.Fill = NeoPalette.Cyan;
        }
        else if (analysis.HasValidUrl && analysis.PrimarySourceKind == SourceKind.YouTubeMusic)
        {
            FormatModeBadge.Text = "YT MUSIC DEFAULT";
            FormatModeBadge.Fill = NeoPalette.Magenta;
        }
        else
        {
            FormatModeBadge.Text = "YOUTUBE DEFAULT";
            FormatModeBadge.Fill = NeoPalette.Coral;
        }
    }

    private void RefreshFormatControls()
    {
        VideoKindChip.IsChecked = _selectedKind == MediaKind.Video;
        AudioKindChip.IsChecked = _selectedKind == MediaKind.Audio;

        // Format chips
        FormatChipsPanel.Children.Clear();
        var formats = _selectedKind == MediaKind.Video
            ? OutputFormatExtensions.VideoFormats
            : OutputFormatExtensions.AudioFormats;

        foreach (var fmt in formats)
        {
            var captured = fmt;
            var chip = new NeoChip
            {
                Content = fmt.DisplayName(),
                IsChecked = _selectedFormat == fmt,
                ActiveBrush = NeoPalette.Yellow,
                Margin = new Thickness(0, 0, 6, 0)
            };
            chip.Click += (_, _) =>
            {
                _selectedFormat = captured;
                _hasManualFormatOverride = true;
                RefreshUrlState();
                RefreshFormatControls();
            };
            FormatChipsPanel.Children.Add(chip);
        }

        // Quality / Bitrate chips
        QualityChipsPanel.Children.Clear();
        if (_selectedKind == MediaKind.Video)
        {
            QualityLabelText.Text = "QUALITY:";
            QualityChipsPanel.Visibility = Visibility.Visible;
            LosslessBadge.Visibility = Visibility.Collapsed;

            foreach (var res in VideoResolutionExtensions.AllResolutions)
            {
                var captured = res;
                var chip = new NeoChip
                {
                    Content = res.ShortLabel(),
                    IsChecked = _selectedResolution == res,
                    ActiveBrush = NeoPalette.Mint,
                    Margin = new Thickness(0, 0, 6, 0)
                };
                chip.Click += (_, _) =>
                {
                    _selectedResolution = captured;
                    _hasManualFormatOverride = true;
                    RefreshUrlState();
                    RefreshFormatControls();
                };
                QualityChipsPanel.Children.Add(chip);
            }
        }
        else if (_selectedFormat.IsLosslessAudio())
        {
            QualityLabelText.Text = "BITRATE:";
            QualityChipsPanel.Visibility = Visibility.Collapsed;
            LosslessBadge.Visibility = Visibility.Visible;
        }
        else
        {
            QualityLabelText.Text = "BITRATE:";
            QualityChipsPanel.Visibility = Visibility.Visible;
            LosslessBadge.Visibility = Visibility.Collapsed;

            foreach (var rate in AudioBitrateExtensions.AllBitrates)
            {
                var captured = rate;
                var chip = new NeoChip
                {
                    Content = rate.ShortLabel(),
                    IsChecked = _selectedBitrate == rate,
                    ActiveBrush = NeoPalette.Mint,
                    Margin = new Thickness(0, 0, 6, 0)
                };
                chip.Click += (_, _) =>
                {
                    _selectedBitrate = captured;
                    _hasManualFormatOverride = true;
                    RefreshUrlState();
                    RefreshFormatControls();
                };
                QualityChipsPanel.Children.Add(chip);
            }
        }
    }

    private void RefreshPlaylistPicker()
    {
        var show = _downloadManager.IsInspecting
            || _downloadManager.InspectionError is not null
            || _downloadManager.DetectedCollection is not null;
        PlaylistPickerCard.Visibility = show ? Visibility.Visible : Visibility.Collapsed;

        InspectingStatePanel.Visibility = _downloadManager.IsInspecting ? Visibility.Visible : Visibility.Collapsed;

        var hasError = !_downloadManager.IsInspecting && _downloadManager.InspectionError is not null;
        InspectionErrorPanel.Visibility = hasError ? Visibility.Visible : Visibility.Collapsed;
        if (hasError)
            InspectionErrorText.Text = _downloadManager.InspectionError;

        var collection = _downloadManager.DetectedCollection;
        var hasCollection = !_downloadManager.IsInspecting && !hasError && collection is not null;
        LoadedCollectionPanel.Visibility = hasCollection ? Visibility.Visible : Visibility.Collapsed;

        if (hasCollection && collection is not null)
        {
            CollectionTitleText.Text = $"3. {collection.Title.ToUpperInvariant()}";
            CollectionCountsBadge.Text = $"{collection.SelectedCount} SELECTED · {collection.SkippedCount} SKIPPED";
            DownloadSelectedBtn.Content = $"↓ DOWNLOAD SELECTED ({collection.SelectedCount})";
            DownloadSelectedBtn.Fill = collection.SelectedCount > 0 ? NeoPalette.Yellow : NeoPalette.MutedSurface;
            DownloadSelectedBtn.IsEnabled = collection.SelectedCount > 0;

            var filtered = GetFilteredPlaylistItems(collection);
            PlaylistItemsControl.ItemsSource = filtered;
        }
    }

    private List<DetectedVideoItem> GetFilteredPlaylistItems(DetectedCollection collection)
    {
        var query = PlaylistSearchBox.Text.Trim();
        if (string.IsNullOrEmpty(query))
            return collection.Items.ToList();

        return collection.Items
            .Where(i => i.Title.Contains(query, StringComparison.OrdinalIgnoreCase)
                     || i.Uploader.Contains(query, StringComparison.OrdinalIgnoreCase))
            .ToList();
    }

    private void RefreshActiveStrip()
    {
        var active = _downloadManager.FirstActiveOrQueuedItem;
        if (!ReferenceEquals(_subscribedActiveItem, active))
        {
            if (_subscribedActiveItem is not null)
                _subscribedActiveItem.PropertyChanged -= OnActiveItemPropertyChanged;
            _subscribedActiveItem = active;
            if (_subscribedActiveItem is not null)
                _subscribedActiveItem.PropertyChanged += OnActiveItemPropertyChanged;
        }

        if (active is null)
        {
            ActiveStripCard.Visibility = Visibility.Collapsed;
            return;
        }

        ActiveStripCard.Visibility = Visibility.Visible;
        ActiveStripStatusBadge.Text = active.StatusLabel;
        ActiveStripFormatBadge.Text = active.FormatBadge;
        ActiveStripTitleText.Text = active.Title;
        ActiveStripPercentText.Text = active.ProgressPercentText;
        ActiveStripProgressBar.Value = active.Progress;
    }

    private void OnActiveItemPropertyChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.Invoke(RefreshActiveStrip);
    }

    private void ApplyDefaultFormat(SourceKind source)
    {
        var s = _settingsStore.Settings;
        if (source == SourceKind.YouTubeMusic)
        {
            _selectedFormat = s.DefaultYouTubeMusicFormat;
            _selectedKind = s.DefaultYouTubeMusicFormat.Kind();
            _selectedBitrate = s.DefaultYouTubeMusicBitrate;
            _selectedResolution = s.DefaultYouTubeResolution;
        }
        else
        {
            _selectedFormat = s.DefaultYouTubeFormat;
            _selectedKind = s.DefaultYouTubeFormat.Kind();
            _selectedResolution = s.DefaultYouTubeResolution;
            _selectedBitrate = s.DefaultYouTubeMusicBitrate;
        }
    }

    private void SetFeedback(string? message)
    {
        if (string.IsNullOrEmpty(message))
        {
            FeedbackBadge.Visibility = Visibility.Collapsed;
        }
        else
        {
            FeedbackBadge.Text = message;
            FeedbackBadge.Visibility = Visibility.Visible;
        }
    }

    // MARK: - Event Handlers

    private void OnUrlTextChanged(object sender, TextChangedEventArgs e)
    {
        SetFeedback(null);
        var raw = UrlTextBox.Text;
        var analysis = CurrentAnalysis;

        if (!analysis.HasValidUrl)
        {
            if (string.IsNullOrWhiteSpace(raw))
            {
                _hasManualFormatOverride = false;
                _lastAutoSource = null;
                ApplyDefaultFormat(SourceKind.YouTube);
                RefreshFormatControls();
            }
            RefreshUrlState();
            return;
        }

        var detected = analysis.PrimarySourceKind;
        if (!_hasManualFormatOverride && _lastAutoSource != detected)
        {
            ApplyDefaultFormat(detected);
            _lastAutoSource = detected;
            RefreshFormatControls();
        }

        RefreshUrlState();
    }

    private void OnUrlPreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Return && Keyboard.Modifiers == ModifierKeys.None)
        {
            var text = UrlTextBox.Text;
            if (!text.Contains('\n') && !text.Contains('\r') && CurrentAnalysis.HasValidUrl)
            {
                e.Handled = true;
                HandlePrimaryAction();
            }
        }
    }

    private void OnPasteClick(object sender, RoutedEventArgs e)
    {
        if (Clipboard.ContainsText())
        {
            UrlTextBox.Text = Clipboard.GetText().Trim();
        }
    }

    private void OnClearUrlClick(object sender, RoutedEventArgs e)
    {
        UrlTextBox.Text = string.Empty;
        _hasManualFormatOverride = false;
        _lastAutoSource = null;
        SetFeedback(null);
        _downloadManager.ClearDetectedCollection();
        ApplyDefaultFormat(SourceKind.YouTube);
        RefreshFormatControls();
        RefreshUrlState();
    }

    private void OnSingleVideoChipClick(object sender, RoutedEventArgs e)
    {
        _singleVideoOnly = true;
        RefreshUrlState();
    }

    private void OnFullPlaylistChipClick(object sender, RoutedEventArgs e)
    {
        _singleVideoOnly = false;
        RefreshUrlState();
    }

    private void OnVideoKindClick(object sender, RoutedEventArgs e) => SwitchKind(MediaKind.Video);
    private void OnAudioKindClick(object sender, RoutedEventArgs e) => SwitchKind(MediaKind.Audio);

    private void SwitchKind(MediaKind kind)
    {
        _selectedKind = kind;
        _hasManualFormatOverride = true;
        if (_selectedFormat.Kind() != kind)
        {
            _selectedFormat = kind == MediaKind.Video
                ? _settingsStore.DefaultYouTubeFormat
                : _settingsStore.DefaultYouTubeMusicFormat;
            if (_selectedFormat.Kind() != kind)
                _selectedFormat = kind == MediaKind.Video ? OutputFormat.Mp4 : OutputFormat.Mp3;
        }
        RefreshUrlState();
        RefreshFormatControls();
    }

    private void OnPrimaryActionClick(object sender, RoutedEventArgs e) => HandlePrimaryAction();

    private void HandlePrimaryAction()
    {
        var analysis = CurrentAnalysis;
        if (!analysis.HasValidUrl || !_dependencyManager.AreCoreDependenciesReady)
            return;

        if (analysis.RequiresInspectionFor(_singleVideoOnly))
        {
            PlaylistSearchBox.Text = string.Empty;
            _downloadManager.Inspect(
                rawInput: UrlTextBox.Text,
                singleVideoOnly: !analysis.IsPurePlaylist && _singleVideoOnly
            );
        }
        else if (analysis.Urls.Count > 0)
        {
            var rawUrl = analysis.Urls[0];
            var finalUrl = (analysis.IsVideoInPlaylist && _singleVideoOnly)
                ? UrlInspector.StripPlaylistParameter(rawUrl)
                : rawUrl;
            _downloadManager.ClearDetectedCollection();
            _downloadManager.EnqueueSingle(
                url: finalUrl,
                sourceKind: analysis.PrimarySourceKind,
                format: _selectedFormat,
                resolution: _selectedResolution,
                bitrate: _selectedBitrate
            );
            SetFeedback("ADDED TO QUEUE");
        }
    }

    private void OnChangeDownloadFolderClick(object sender, RoutedEventArgs e)
    {
        var picked = ExplorerHelper.ChooseFolder("Choose Download Folder", _settingsStore.Settings.ResolvedDownloadDirectory);
        if (!string.IsNullOrEmpty(picked))
            _settingsStore.DownloadDirectoryPath = picked;
    }

    private void OnCancelInspectionClick(object sender, RoutedEventArgs e) => _downloadManager.CancelInspection();
    private void OnDismissPlaylistClick(object sender, RoutedEventArgs e) => _downloadManager.ClearDetectedCollection();

    private void OnPlaylistSearchChanged(object sender, TextChangedEventArgs e)
    {
        PlaylistSearchPlaceholder.Visibility = string.IsNullOrEmpty(PlaylistSearchBox.Text)
            ? Visibility.Visible
            : Visibility.Collapsed;
        RefreshPlaylistPicker();
    }

    private void OnSelectAllClick(object sender, RoutedEventArgs e)
    {
        var ids = GetFilteredIdsIfSearching();
        _downloadManager.SetAllSelected(true, ids);
    }

    private void OnDeselectAllClick(object sender, RoutedEventArgs e)
    {
        var ids = GetFilteredIdsIfSearching();
        _downloadManager.SetAllSelected(false, ids);
    }

    private void OnInvertSelectionClick(object sender, RoutedEventArgs e)
    {
        var ids = GetFilteredIdsIfSearching();
        _downloadManager.InvertSelection(ids);
    }

    private HashSet<string>? GetFilteredIdsIfSearching()
    {
        var query = PlaylistSearchBox.Text.Trim();
        if (string.IsNullOrEmpty(query) || _downloadManager.DetectedCollection is null)
            return null;
        return GetFilteredPlaylistItems(_downloadManager.DetectedCollection).Select(i => i.Id).ToHashSet();
    }

    private void OnPlaylistItemCheckboxClick(object sender, RoutedEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: DetectedVideoItem item })
        {
            _downloadManager.ToggleSelection(item.Id);
            e.Handled = true;
        }
    }

    private void OnPlaylistRowClick(object sender, MouseButtonEventArgs e)
    {
        if (sender is FrameworkElement { DataContext: DetectedVideoItem item })
        {
            _downloadManager.ToggleSelection(item.Id);
        }
    }

    private void OnDownloadSelectedClick(object sender, RoutedEventArgs e)
    {
        var count = _downloadManager.EnqueueSelectedFromCollection(_selectedFormat, _selectedResolution, _selectedBitrate);
        if (count > 0)
        {
            SetFeedback($"QUEUED {count} ITEM{(count == 1 ? "" : "S")}");
            _navigateToTab(AppTab.Queue);
        }
    }

    private async void OnInstallNowClick(object sender, RoutedEventArgs e)
    {
        await _dependencyManager.InstallOrUpdateAllAsync();
    }

    private void OnOpenSettingsClick(object sender, RoutedEventArgs e) => _navigateToTab(AppTab.Settings);
    private void OnOpenQueueClick(object sender, RoutedEventArgs e) => _navigateToTab(AppTab.Queue);
}
