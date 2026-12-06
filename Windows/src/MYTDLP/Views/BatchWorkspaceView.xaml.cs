using System.Collections.Specialized;
using System.ComponentModel;
using System.IO;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using MYTDLP.Helpers;
using MYTDLP.Theme;
using MYTDLPCore.Models;
using MYTDLPCore.Services;

namespace MYTDLP.Views;

public partial class BatchWorkspaceView : UserControl
{
    private SettingsStore _settingsStore = null!;
    private DependencyManager _dependencyManager = null!;
    private DownloadManager _downloadManager = null!;
    private Action<AppTab> _navigateToTab = null!;

    private bool _isSyncingFolderName;
    private DownloadItem? _subscribedActiveItem;

    public BatchWorkspaceView()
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

        _dependencyManager.PropertyChanged += OnDependencyManagerChanged;
        _downloadManager.PropertyChanged += OnDownloadManagerChanged;
        _downloadManager.BatchEntries.CollectionChanged += OnBatchEntriesChanged;
        _downloadManager.Items.CollectionChanged += OnDownloadItemsChanged;

        RefreshAll();
    }

    private bool CanStartBatch =>
        _downloadManager.SanitizedBatchFolderName is not null
        && _downloadManager.BatchEntries.Count > 0
        && _dependencyManager.AreCoreDependenciesReady
        && !_downloadManager.IsExpandingBatch;

    private void OnDependencyManagerChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.Invoke(() =>
        {
            RefreshMissingDepsBanner();
            RefreshFooterAndCta();
        });
    }

    private void OnDownloadManagerChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.Invoke(() =>
        {
            SyncFolderNameBoxFromManager();
            RefreshFolderCard();
            RefreshExpansionAndErrorBanners();
            RefreshFooterAndCta();
            RefreshActiveStrip();
        });
    }

    private void OnBatchEntriesChanged(object? sender, NotifyCollectionChangedEventArgs e)
    {
        Dispatcher.Invoke(() =>
        {
            RebuildBatchRows();
            RefreshFooterAndCta();
        });
    }

    private void OnDownloadItemsChanged(object? sender, NotifyCollectionChangedEventArgs e)
    {
        Dispatcher.Invoke(RefreshActiveStrip);
    }

    private void RefreshAll()
    {
        SyncFolderNameBoxFromManager();
        RefreshMissingDepsBanner();
        RefreshFolderCard();
        RefreshQuickAddControls();
        RefreshExpansionAndErrorBanners();
        RebuildBatchRows();
        RefreshFooterAndCta();
        RefreshActiveStrip();
    }

    private void SyncFolderNameBoxFromManager()
    {
        if (FolderNameTextBox.Text != _downloadManager.BatchFolderName)
        {
            _isSyncingFolderName = true;
            FolderNameTextBox.Text = _downloadManager.BatchFolderName;
            _isSyncingFolderName = false;
        }
    }

    private void RefreshMissingDepsBanner()
    {
        MissingDepsBanner.Visibility = _dependencyManager.ShouldShowInstallPrompt ? Visibility.Visible : Visibility.Collapsed;
        MissingDepsInstallingBadge.Visibility = _dependencyManager.IsBusy ? Visibility.Visible : Visibility.Collapsed;
        MissingDepsButtonsPanel.Visibility = _dependencyManager.IsBusy ? Visibility.Collapsed : Visibility.Visible;
    }

    private void RefreshFolderCard()
    {
        var raw = _downloadManager.BatchFolderName;
        var sanitized = _downloadManager.SanitizedBatchFolderName;
        var resolved = _downloadManager.ResolvedBatchDestinationPath;

        FolderNamePlaceholder.Visibility = string.IsNullOrEmpty(raw) ? Visibility.Visible : Visibility.Collapsed;
        ClearFolderNameBtn.Visibility = string.IsNullOrEmpty(raw) ? Visibility.Collapsed : Visibility.Visible;

        FolderRequiredBadge.Fill = sanitized is not null ? NeoPalette.Mint : NeoPalette.Yellow;

        var exists = resolved is not null && Directory.Exists(resolved);
        ExistingFolderBadge.Visibility = exists ? Visibility.Visible : Visibility.Collapsed;

        var parentPath = _downloadManager.BatchParentDirectoryPath;
        DestinationPreviewText.Text = resolved ?? Path.Combine(parentPath, "<folder-name>");
        DestinationPreviewText.Foreground = resolved is not null ? NeoPalette.Ink : NeoPalette.SubtleInk;
        DestinationPreviewText.ToolTip = DestinationPreviewText.Text;

        var trimmed = raw.Trim();
        if (!string.IsNullOrEmpty(trimmed) && sanitized is not null && trimmed != sanitized)
        {
            SafeNameBadge.Text = $"SAFE NAME: {sanitized}";
            SafeNameBadge.Visibility = Visibility.Visible;
        }
        else
        {
            SafeNameBadge.Visibility = Visibility.Collapsed;
        }

        ResetParentBtn.Visibility = _downloadManager.BatchCustomParentPath is not null
            ? Visibility.Visible
            : Visibility.Collapsed;
    }

    private void RefreshQuickAddControls()
    {
        var hasText = !string.IsNullOrWhiteSpace(QuickAddTextBox.Text);
        QuickAddPlaceholder.Visibility = string.IsNullOrEmpty(QuickAddTextBox.Text) ? Visibility.Visible : Visibility.Collapsed;
        ClearQuickAddBtn.Visibility = string.IsNullOrEmpty(QuickAddTextBox.Text) ? Visibility.Collapsed : Visibility.Visible;
        AddLinksBtn.IsEnabled = hasText;
        AddLinksBtn.Fill = hasText ? NeoPalette.Mint : NeoPalette.MutedSurface;
    }

    private void RefreshExpansionAndErrorBanners()
    {
        ExpandingBanner.Visibility = _downloadManager.IsExpandingBatch ? Visibility.Visible : Visibility.Collapsed;
        ExpandingProgressText.Text = string.IsNullOrEmpty(_downloadManager.BatchExpansionProgressText)
            ? "Fetching playlist tracks via yt-dlp..."
            : _downloadManager.BatchExpansionProgressText;

        BatchErrorBanner.Visibility = _downloadManager.BatchError is not null ? Visibility.Visible : Visibility.Collapsed;
        if (_downloadManager.BatchError is not null)
            BatchErrorText.Text = _downloadManager.BatchError;
    }

    private void RebuildBatchRows()
    {
        var entries = _downloadManager.BatchEntries;
        var count = entries.Count;
        BatchLinkCountBadge.Text = $"{count} LINK{(count == 1 ? "" : "S")}";

        var ytCount = entries.Count(e => e.SourceKind == SourceKind.YouTube);
        var ytmCount = entries.Count(e => e.SourceKind == SourceKind.YouTubeMusic);

        BatchYtCountBadge.Visibility = ytCount > 0 ? Visibility.Visible : Visibility.Collapsed;
        BatchYtCountBadge.Text = $"{ytCount} YT";

        BatchYtmCountBadge.Visibility = ytmCount > 0 ? Visibility.Visible : Visibility.Collapsed;
        BatchYtmCountBadge.Text = $"{ytmCount} YT MUSIC";

        BatchListHeaderButtons.Visibility = count > 0 ? Visibility.Visible : Visibility.Collapsed;
        EmptyBatchState.Visibility = count == 0 ? Visibility.Visible : Visibility.Collapsed;
        BatchEntriesScroller.Visibility = count > 0 ? Visibility.Visible : Visibility.Collapsed;

        BatchEntriesListPanel.Children.Clear();
        for (var i = 0; i < count; i++)
        {
            BatchEntriesListPanel.Children.Add(BuildBatchEntryRow(i + 1, entries[i]));
        }
    }

    private UIElement BuildBatchEntryRow(int index, BatchEntry entry)
    {
        var rowBorder = new Border
        {
            Style = (Style)FindResource("NeoSubCardBorderStyle"),
            Padding = new Thickness(10, 8, 10, 8),
            Margin = new Thickness(0, 0, 0, 8)
        };

        var grid = new Grid();
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(32) });
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        // Index #01
        var idxText = new TextBlock
        {
            Text = $"#{index:D2}",
            FontFamily = (FontFamily)FindResource("NeoMonoFont"),
            FontSize = 11,
            FontWeight = FontWeights.Black,
            Foreground = NeoPalette.Ink,
            VerticalAlignment = VerticalAlignment.Center
        };
        Grid.SetColumn(idxText, 0);
        grid.Children.Add(idxText);

        // Source Badge
        var sourceBadge = new NeoBadge
        {
            Text = entry.SourceBadgeLabel,
            Fill = NeoPalette.SourceBadgeBrush(entry.SourceKind),
            Margin = new Thickness(0, 0, 10, 0),
            VerticalAlignment = VerticalAlignment.Center
        };
        Grid.SetColumn(sourceBadge, 1);
        grid.Children.Add(sourceBadge);

        // Center column: URL + playlist indicator/toggle
        var centerStack = new StackPanel
        {
            VerticalAlignment = VerticalAlignment.Center,
            Margin = new Thickness(0, 0, 10, 0)
        };

        var urlLine = new DockPanel();
        if (entry.IsPurePlaylist)
        {
            var plBadge = new NeoBadge
            {
                Text = "PLAYLIST",
                Fill = NeoPalette.Lavender,
                Margin = new Thickness(6, 0, 0, 0)
            };
            DockPanel.SetDock(plBadge, Dock.Right);
            urlLine.Children.Add(plBadge);
        }

        var urlText = new TextBlock
        {
            Text = entry.Url,
            ToolTip = entry.Url,
            FontFamily = (FontFamily)FindResource("NeoMonoFont"),
            FontSize = 11.5,
            FontWeight = FontWeights.Bold,
            Foreground = NeoPalette.Ink,
            TextTrimming = TextTrimming.CharacterEllipsis,
            VerticalAlignment = VerticalAlignment.Center
        };
        urlLine.Children.Add(urlText);
        centerStack.Children.Add(urlLine);

        if (entry.IsVideoInPlaylist)
        {
            var toggleRow = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 4, 0, 0) };
            var videoOnlyBtn = CreateCompactTogglePill("VIDEO ONLY", entry.SingleVideoOnly, NeoPalette.Mint);
            var fullPlBtn = CreateCompactTogglePill("FULL PLAYLIST", !entry.SingleVideoOnly, NeoPalette.Lavender);

            videoOnlyBtn.Click += (_, _) =>
            {
                _downloadManager.UpdateBatchSingleVideoOnly(entry.Id, true);
                RebuildBatchRows();
            };
            fullPlBtn.Click += (_, _) =>
            {
                _downloadManager.UpdateBatchSingleVideoOnly(entry.Id, false);
                RebuildBatchRows();
            };

            videoOnlyBtn.Margin = new Thickness(0, 0, 6, 0);
            toggleRow.Children.Add(videoOnlyBtn);
            toggleRow.Children.Add(fullPlBtn);
            centerStack.Children.Add(toggleRow);
        }

        Grid.SetColumn(centerStack, 2);
        grid.Children.Add(centerStack);

        // Right controls: Format picker, Quality/Bitrate picker, Remove button
        var controlsPanel = new StackPanel
        {
            Orientation = Orientation.Horizontal,
            VerticalAlignment = VerticalAlignment.Center
        };

        // Format ComboBox
        var formatCombo = new ComboBox
        {
            Style = (Style)FindResource("NeoComboBoxStyle"),
            Background = entry.Format.Kind() == MediaKind.Audio ? NeoPalette.Magenta : NeoPalette.Yellow,
            MinWidth = 76,
            Margin = new Thickness(0, 0, 6, 0),
            ToolTip = "Choose output format for this link"
        };
        foreach (var fmt in OutputFormatExtensions.AllFormats)
        {
            formatCombo.Items.Add(new ComboBoxItem { Content = fmt.DisplayName(), Tag = fmt });
        }
        formatCombo.SelectedIndex = Array.IndexOf(OutputFormatExtensions.AllFormats, entry.Format);
        formatCombo.SelectionChanged += (_, _) =>
        {
            if (formatCombo.SelectedItem is ComboBoxItem { Tag: OutputFormat picked } && picked != entry.Format)
            {
                _downloadManager.UpdateBatchFormat(entry.Id, picked);
                RebuildBatchRows();
            }
        };
        controlsPanel.Children.Add(formatCombo);

        // Quality / Bitrate ComboBox or LOSSLESS badge
        if (entry.IsVideoFormat)
        {
            var resCombo = new ComboBox
            {
                Style = (Style)FindResource("NeoComboBoxStyle"),
                Background = NeoPalette.Mint,
                MinWidth = 80,
                Margin = new Thickness(0, 0, 6, 0),
                ToolTip = "Choose max video resolution for this link"
            };
            foreach (var res in VideoResolutionExtensions.AllResolutions)
            {
                resCombo.Items.Add(new ComboBoxItem { Content = res.ShortLabel(), Tag = res });
            }
            resCombo.SelectedIndex = Array.IndexOf(VideoResolutionExtensions.AllResolutions, entry.Resolution);
            resCombo.SelectionChanged += (_, _) =>
            {
                if (resCombo.SelectedItem is ComboBoxItem { Tag: VideoResolution picked } && picked != entry.Resolution)
                {
                    _downloadManager.UpdateBatchResolution(entry.Id, picked);
                }
            };
            controlsPanel.Children.Add(resCombo);
        }
        else if (entry.IsAudioWithBitrate)
        {
            var rateCombo = new ComboBox
            {
                Style = (Style)FindResource("NeoComboBoxStyle"),
                Background = NeoPalette.Mint,
                MinWidth = 80,
                Margin = new Thickness(0, 0, 6, 0),
                ToolTip = "Choose audio bitrate for this link"
            };
            foreach (var rate in AudioBitrateExtensions.AllBitrates)
            {
                rateCombo.Items.Add(new ComboBoxItem { Content = rate.ShortLabel(), Tag = rate });
            }
            rateCombo.SelectedIndex = Array.IndexOf(AudioBitrateExtensions.AllBitrates, entry.Bitrate);
            rateCombo.SelectionChanged += (_, _) =>
            {
                if (rateCombo.SelectedItem is ComboBoxItem { Tag: AudioBitrate picked } && picked != entry.Bitrate)
                {
                    _downloadManager.UpdateBatchBitrate(entry.Id, picked);
                }
            };
            controlsPanel.Children.Add(rateCombo);
        }
        else
        {
            controlsPanel.Children.Add(new NeoBadge
            {
                Text = "LOSSLESS",
                Fill = NeoPalette.Mint,
                Margin = new Thickness(0, 0, 6, 0)
            });
        }

        // Remove button
        var removeBtn = new NeoButton
        {
            Content = "✕",
            Fill = NeoPalette.Surface,
            BorderThickness = new Thickness(2),
            ShadowOffset = 2,
            Padding = new Thickness(8, 4, 8, 4),
            FontSize = 11,
            ToolTip = "Remove link from batch"
        };
        removeBtn.Click += (_, _) => _downloadManager.RemoveBatchEntry(entry.Id);
        controlsPanel.Children.Add(removeBtn);

        Grid.SetColumn(controlsPanel, 3);
        grid.Children.Add(controlsPanel);

        rowBorder.Child = grid;
        return rowBorder;
    }

    private Button CreateCompactTogglePill(string title, bool isSelected, Brush activeFill)
    {
        var btn = new Button
        {
            Cursor = Cursors.Hand,
            BorderThickness = new Thickness(1.5),
            BorderBrush = NeoPalette.Ink,
            Background = isSelected ? activeFill : NeoPalette.Surface,
            Padding = new Thickness(7, 2.5, 7, 2.5),
            Content = new TextBlock
            {
                Text = title,
                FontFamily = (FontFamily)FindResource("NeoMonoFont"),
                FontSize = 9.5,
                FontWeight = FontWeights.Black,
                Foreground = NeoPalette.Ink
            }
        };
        return btn;
    }

    private void RefreshFooterAndCta()
    {
        var count = _downloadManager.BatchEntries.Count;
        var sanitized = _downloadManager.SanitizedBatchFolderName;

        if (count == 0)
        {
            BatchFooterStatusText.Text = "ADD LINKS ABOVE AND NAME YOUR FOLDER TO START";
            BatchFooterStatusText.Foreground = NeoPalette.SubtleInk;
        }
        else if (sanitized is null)
        {
            BatchFooterStatusText.Text = "▲ ENTER A FOLDER NAME IN STEP 1 TO ENABLE BATCH DOWNLOAD";
            BatchFooterStatusText.Foreground = NeoPalette.Ink;
        }
        else
        {
            BatchFooterStatusText.Text = $"ALL {count} LINK{(count == 1 ? "" : "S")} WILL DOWNLOAD INTO \"{sanitized}\"";
            BatchFooterStatusText.Foreground = NeoPalette.Ink;
        }

        DownloadBatchBtn.Content = _downloadManager.IsExpandingBatch
            ? "PREPARING BATCH..."
            : $"↓ DOWNLOAD BATCH ({count})";
        DownloadBatchBtn.IsEnabled = CanStartBatch;
        DownloadBatchBtn.Fill = CanStartBatch ? NeoPalette.Yellow : NeoPalette.MutedSurface;
    }

    private void RefreshActiveStrip()
    {
        var active = _downloadManager.FirstActiveOrQueuedItem;
        if (!ReferenceEquals(_subscribedActiveItem, active))
        {
            if (_subscribedActiveItem is not null)
                _subscribedActiveItem.PropertyChanged -= OnActiveItemChanged;
            _subscribedActiveItem = active;
            if (_subscribedActiveItem is not null)
                _subscribedActiveItem.PropertyChanged += OnActiveItemChanged;
        }

        if (active is null)
        {
            ActiveStripCard.Visibility = Visibility.Collapsed;
            return;
        }

        ActiveStripCard.Visibility = Visibility.Visible;
        ActiveStripStatusBadge.Text = active.StatusLabel;
        ActiveStripFormatBadge.Text = active.FormatBadge;
        if (!string.IsNullOrEmpty(active.BatchFolderName))
        {
            ActiveStripBatchBadge.Text = active.BatchFolderName.ToUpperInvariant();
            ActiveStripBatchBadge.Visibility = Visibility.Visible;
        }
        else
        {
            ActiveStripBatchBadge.Visibility = Visibility.Collapsed;
        }
        ActiveStripTitleText.Text = active.Title;
        ActiveStripPercentText.Text = active.ProgressPercentText;
        ActiveStripProgressBar.Value = active.Progress;
    }

    private void OnActiveItemChanged(object? sender, PropertyChangedEventArgs e) =>
        Dispatcher.Invoke(RefreshActiveStrip);

    // MARK: - Event Handlers

    private void OnFolderNameTextChanged(object sender, TextChangedEventArgs e)
    {
        if (_isSyncingFolderName) return;
        _downloadManager.BatchFolderName = FolderNameTextBox.Text;
    }

    private void OnClearFolderNameClick(object sender, RoutedEventArgs e)
    {
        _downloadManager.BatchFolderName = string.Empty;
    }

    private void OnChangeParentClick(object sender, RoutedEventArgs e)
    {
        var picked = ExplorerHelper.ChooseFolder("Choose Parent Folder", _downloadManager.BatchParentDirectoryPath);
        if (!string.IsNullOrEmpty(picked))
            _downloadManager.BatchCustomParentPath = picked;
    }

    private void OnResetParentClick(object sender, RoutedEventArgs e)
    {
        _downloadManager.BatchCustomParentPath = null;
    }

    private void OnQuickAddTextChanged(object sender, TextChangedEventArgs e)
    {
        RefreshQuickAddControls();
    }

    private void OnQuickAddPreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Return && Keyboard.Modifiers == ModifierKeys.None)
        {
            var text = QuickAddTextBox.Text;
            if (!text.Contains('\n') && !text.Contains('\r') && !string.IsNullOrWhiteSpace(text))
            {
                e.Handled = true;
                AddFromQuickInput();
            }
        }
    }

    private void OnClearQuickAddClick(object sender, RoutedEventArgs e)
    {
        QuickAddTextBox.Text = string.Empty;
    }

    private void OnAddLinksClick(object sender, RoutedEventArgs e) => AddFromQuickInput();

    private void AddFromQuickInput()
    {
        var result = _downloadManager.AddBatchUrls(QuickAddTextBox.Text);
        ApplyAddFeedback(result);
        if (result.Entries.Count > 0)
        {
            QuickAddTextBox.Text = string.Join(Environment.NewLine, result.InvalidLines);
        }
    }

    private void OnPasteAndAddClick(object sender, RoutedEventArgs e)
    {
        if (!Clipboard.ContainsText())
        {
            ShowAddFeedback("CLIPBOARD EMPTY", NeoPalette.MutedSurface);
            return;
        }

        var pasted = Clipboard.GetText();
        if (string.IsNullOrWhiteSpace(pasted))
        {
            ShowAddFeedback("CLIPBOARD EMPTY", NeoPalette.MutedSurface);
            return;
        }

        var result = _downloadManager.AddBatchUrls(pasted);
        ApplyAddFeedback(result);
        if (result.InvalidLines.Count > 0 && result.Entries.Count == 0)
        {
            QuickAddTextBox.Text = pasted.Trim();
        }
    }

    private void ApplyAddFeedback(BatchParseResult result)
    {
        var parts = new List<string>();
        if (result.Entries.Count > 0) parts.Add($"ADDED {result.Entries.Count}");
        if (result.DuplicateCount > 0) parts.Add($"{result.DuplicateCount} DUP SKIPPED");
        if (result.InvalidLines.Count > 0) parts.Add($"{result.InvalidLines.Count} INVALID");

        if (parts.Count == 0)
            ShowAddFeedback("NO VALID URLS", NeoPalette.Coral);
        else
            ShowAddFeedback(string.Join(" · ", parts), result.Entries.Count == 0 ? NeoPalette.Coral : NeoPalette.Mint);
    }

    private void ShowAddFeedback(string text, Brush fill)
    {
        AddFeedbackBadge.Text = text;
        AddFeedbackBadge.Fill = fill;
        AddFeedbackBadge.Visibility = Visibility.Visible;
    }

    private void OnResetBatchDefaultsClick(object sender, RoutedEventArgs e)
    {
        _downloadManager.ResetBatchFormatsToDefaults();
        RebuildBatchRows();
    }

    private void OnClearBatchListClick(object sender, RoutedEventArgs e)
    {
        _downloadManager.ClearBatchEntries();
        AddFeedbackBadge.Visibility = Visibility.Collapsed;
        PartialQueueBtn.Visibility = Visibility.Collapsed;
    }

    private void OnCancelBatchExpansionClick(object sender, RoutedEventArgs e) =>
        _downloadManager.CancelBatchExpansion();

    private void OnDismissBatchErrorClick(object sender, RoutedEventArgs e)
    {
        _downloadManager.BatchError = null;
        PartialQueueBtn.Visibility = Visibility.Collapsed;
    }

    private async void OnStartBatchDownloadClick(object sender, RoutedEventArgs e)
    {
        PartialQueueBtn.Visibility = Visibility.Collapsed;
        var summary = await _downloadManager.StartBatchDownloadAsync();
        if (summary is null) return;

        if (summary.QueuedCount > 0 && summary.FailedExpansionUrls.Count == 0)
        {
            AddFeedbackBadge.Visibility = Visibility.Collapsed;
            _navigateToTab(AppTab.Queue);
        }
        else if (summary.QueuedCount > 0)
        {
            PartialQueueBtn.Content = $"OPEN QUEUE ({summary.QueuedCount})";
            PartialQueueBtn.Visibility = Visibility.Visible;
        }
    }

    private async void OnInstallNowClick(object sender, RoutedEventArgs e) =>
        await _dependencyManager.InstallOrUpdateAllAsync();

    private void OnOpenSettingsClick(object sender, RoutedEventArgs e) => _navigateToTab(AppTab.Settings);
    private void OnOpenQueueClick(object sender, RoutedEventArgs e) => _navigateToTab(AppTab.Queue);
}
