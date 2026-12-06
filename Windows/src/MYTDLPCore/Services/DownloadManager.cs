using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.CompilerServices;
using MYTDLPCore.Models;

namespace MYTDLPCore.Services;

public sealed class DownloadManager : INotifyPropertyChanged
{
    private readonly SettingsStore _settingsStore;
    private readonly DependencyManager _dependencyManager;
    private readonly IProcessRunner _processRunner;
    private readonly SynchronizationContext? _syncContext;
    private readonly Action<Action>? _customDispatch;

    private readonly Dictionary<Guid, CancellationTokenSource> _runningTasks = [];
    private CancellationTokenSource? _inspectionCts;
    private CancellationTokenSource? _batchExpansionCts;

    public ObservableCollection<DownloadItem> Items { get; } = [];
    public ObservableCollection<BatchEntry> BatchEntries { get; } = [];

    private DetectedCollection? _detectedCollection;
    public DetectedCollection? DetectedCollection
    {
        get => _detectedCollection;
        set => SetField(ref _detectedCollection, value);
    }

    private bool _isInspecting;
    public bool IsInspecting
    {
        get => _isInspecting;
        private set => SetField(ref _isInspecting, value);
    }

    private string? _inspectionError;
    public string? InspectionError
    {
        get => _inspectionError;
        set => SetField(ref _inspectionError, value);
    }

    // MARK: - Batch Workspace Draft State

    private string _batchFolderName = string.Empty;
    public string BatchFolderName
    {
        get => _batchFolderName;
        set
        {
            if (SetField(ref _batchFolderName, value ?? string.Empty))
            {
                OnPropertyChanged(nameof(SanitizedBatchFolderName));
                OnPropertyChanged(nameof(ResolvedBatchDestinationPath));
            }
        }
    }

    private string? _batchCustomParentPath;
    public string? BatchCustomParentPath
    {
        get => _batchCustomParentPath;
        set
        {
            if (SetField(ref _batchCustomParentPath, value))
            {
                OnPropertyChanged(nameof(BatchParentDirectoryPath));
                OnPropertyChanged(nameof(ResolvedBatchDestinationPath));
            }
        }
    }

    private bool _isExpandingBatch;
    public bool IsExpandingBatch
    {
        get => _isExpandingBatch;
        private set => SetField(ref _isExpandingBatch, value);
    }

    private string _batchExpansionProgressText = string.Empty;
    public string BatchExpansionProgressText
    {
        get => _batchExpansionProgressText;
        private set => SetField(ref _batchExpansionProgressText, value);
    }

    private string? _batchError;
    public string? BatchError
    {
        get => _batchError;
        set => SetField(ref _batchError, value);
    }

    public int ActiveCount => Items.Count(i => i.Status.IsActive());
    public int QueuedCount => Items.Count(i => i.Status == DownloadStatusKind.Queued);
    public int CompletedCount => Items.Count(i => i.Status == DownloadStatusKind.Completed);
    public int FailedCount => Items.Count(i => i.Status == DownloadStatusKind.Failed);
    public bool HasFinishedItems => Items.Any(i => i.Status is DownloadStatusKind.Completed or DownloadStatusKind.Cancelled);
    public DownloadItem? FirstActiveOrQueuedItem => Items.FirstOrDefault(i => i.Status.IsActive() || i.Status == DownloadStatusKind.Queued);

    public string BatchParentDirectoryPath
    {
        get
        {
            var custom = _batchCustomParentPath?.Trim();
            if (!string.IsNullOrEmpty(custom))
                return AppSettings.ExpandPath(custom);
            return _settingsStore.Settings.ResolvedDownloadDirectory;
        }
    }

    public string? SanitizedBatchFolderName => BatchBuilder.SanitizeBatchFolderName(_batchFolderName);

    public string? ResolvedBatchDestinationPath =>
        BatchBuilder.ResolveDestinationFolder(BatchParentDirectoryPath, _batchFolderName);

    public event PropertyChangedEventHandler? PropertyChanged;

    public DownloadManager(
        SettingsStore settingsStore,
        DependencyManager dependencyManager,
        IProcessRunner? processRunner = null,
        Action<Action>? dispatch = null)
    {
        _settingsStore = settingsStore;
        _dependencyManager = dependencyManager;
        _processRunner = processRunner ?? ProcessRunner.Default;
        _customDispatch = dispatch;
        _syncContext = dispatch is null ? SynchronizationContext.Current : null;

        _settingsStore.SettingsChanged += (_, _) =>
        {
            _dispatch(() =>
            {
                OnPropertyChanged(nameof(BatchParentDirectoryPath));
                OnPropertyChanged(nameof(ResolvedBatchDestinationPath));
                PumpQueue();
            });
        };
    }

    // MARK: - Playlist / Batch Inspection

    public void Inspect(string rawInput, bool singleVideoOnly)
    {
        _inspectionCts?.Cancel();
        _inspectionCts?.Dispose();
        _inspectionCts = null;

        InspectionError = null;
        DetectedCollection = null;

        var analysis = UrlInspector.Analyze(rawInput);
        if (!analysis.HasValidUrl)
        {
            InspectionError = "Enter a valid YouTube, YouTube Music, or video URL.";
            return;
        }

        if (!_dependencyManager.AreCoreDependenciesReady)
        {
            InspectionError = "Install yt-dlp and ffmpeg in Settings before inspecting playlists.";
            return;
        }

        var targetUrls = analysis.Items.Select(item =>
        {
            var normalized = UrlInspector.NormalizeForYtDlp(item.UrlString);
            if (singleVideoOnly && item.IsVideoInPlaylist)
                return UrlInspector.StripPlaylistParameter(normalized);
            return normalized;
        }).ToList();

        var passNoPlaylist = singleVideoOnly
            && !analysis.Items.Any(i => i.IsPurePlaylist)
            && !(analysis.IsVideoInPlaylist && !singleVideoOnly);

        var denoPath = File.Exists(_dependencyManager.DenoPath) ? _dependencyManager.DenoPath : null;
        var args = CommandBuilder.InspectionArguments(
            urls: targetUrls,
            noPlaylist: passNoPlaylist,
            cookieBrowser: _settingsStore.Settings.CookieBrowser,
            binDirectory: _dependencyManager.BinDirectory,
            denoPath: denoPath,
            cookiesFilePath: _settingsStore.Settings.CookiesFilePath
        );

        var cts = new CancellationTokenSource();
        _inspectionCts = cts;
        IsInspecting = true;

        var ytDlpPath = _dependencyManager.YtDlpPath;
        var binDir = _dependencyManager.BinDirectory;
        var fallbackTitle = analysis.IsBatch ? $"Batch ({targetUrls.Count} URLs)" : "Playlist";
        var fallbackSource = analysis.PrimarySourceKind;

        _ = Task.Run(async () =>
        {
            try
            {
                var result = await _processRunner.RunCapturingOutputAsync(ytDlpPath, args, binDir, cts.Token).ConfigureAwait(false);
                if (cts.IsCancellationRequested) return;

                var lines = result.Stdout.Split(['\r', '\n']);
                var collection = PlaylistJsonParser.Parse(lines, fallbackSource, fallbackTitle);

                _dispatch(() =>
                {
                    if (cts.IsCancellationRequested) return;
                    IsInspecting = false;

                    if (collection.Items.Count == 0)
                    {
                        var errMsg = result.Stderr
                            .Split(['\r', '\n'], StringSplitOptions.RemoveEmptyEntries)
                            .LastOrDefault(l => !string.IsNullOrWhiteSpace(l));
                        InspectionError = errMsg ?? "No videos or tracks were found at that URL.";
                    }
                    else
                    {
                        DetectedCollection = collection;
                    }
                });
            }
            catch (OperationCanceledException)
            {
                // Cancelled intentionally
            }
            catch (Exception ex)
            {
                _dispatch(() =>
                {
                    if (cts.IsCancellationRequested) return;
                    IsInspecting = false;
                    InspectionError = ex.Message;
                });
            }
        }, CancellationToken.None);
    }

    public void CancelInspection()
    {
        _inspectionCts?.Cancel();
        _inspectionCts?.Dispose();
        _inspectionCts = null;
        IsInspecting = false;
    }

    public void ClearDetectedCollection()
    {
        CancelInspection();
        DetectedCollection = null;
        InspectionError = null;
    }

    public void ToggleSelection(string itemId)
    {
        var item = DetectedCollection?.Items.FirstOrDefault(i => i.Id == itemId);
        if (item is null) return;
        item.IsSelected = !item.IsSelected;
        OnPropertyChanged(nameof(DetectedCollection));
    }

    public void SetAllSelected(bool selected, ISet<string>? matchingIds = null)
    {
        if (DetectedCollection is null) return;
        foreach (var item in DetectedCollection.Items)
        {
            if (matchingIds is not null && !matchingIds.Contains(item.Id))
                continue;
            item.IsSelected = selected;
        }
        OnPropertyChanged(nameof(DetectedCollection));
    }

    public void InvertSelection(ISet<string>? matchingIds = null)
    {
        if (DetectedCollection is null) return;
        foreach (var item in DetectedCollection.Items)
        {
            if (matchingIds is not null && !matchingIds.Contains(item.Id))
                continue;
            item.IsSelected = !item.IsSelected;
        }
        OnPropertyChanged(nameof(DetectedCollection));
    }

    // MARK: - Enqueue Downloads

    public void EnqueueSingle(
        string url,
        SourceKind sourceKind,
        OutputFormat format,
        VideoResolution resolution,
        AudioBitrate bitrate)
    {
        var normalizedUrl = UrlInspector.NormalizeForYtDlp(url);
        var dest = _settingsStore.Settings.ResolvedDownloadDirectory;
        try { Directory.CreateDirectory(dest); } catch { }

        var item = new DownloadItem(
            url: normalizedUrl,
            title: normalizedUrl,
            sourceKind: sourceKind,
            format: format,
            resolution: resolution,
            bitrate: bitrate,
            destinationFolder: dest
        );

        Items.Insert(0, item);
        NotifyQueueCounts();
        PumpQueue();
    }

    public int EnqueueSelectedFromCollection(
        OutputFormat format,
        VideoResolution resolution,
        AudioBitrate bitrate)
    {
        var collection = DetectedCollection;
        if (collection is null) return 0;

        var selected = collection.Items.Where(i => i.IsSelected).ToList();
        if (selected.Count == 0) return 0;

        var dest = _settingsStore.Settings.ResolvedDownloadDirectory;
        if (_settingsStore.Settings.CreatePlaylistSubfolder && collection.IsPlaylist)
        {
            var safeName = CommandBuilder.SanitizeFolderName(collection.Title);
            dest = Path.Combine(dest, safeName);
        }
        try { Directory.CreateDirectory(dest); } catch { }

        var newItems = selected.Select(video => new DownloadItem(
            url: video.WebpageUrl,
            title: video.Title,
            sourceKind: video.SourceKind,
            format: format,
            resolution: resolution,
            bitrate: bitrate,
            destinationFolder: dest,
            thumbnailUrl: video.ThumbnailUrl
        )).ToList();

        // Insert so the first item in the playlist appears near top and starts first
        for (var i = newItems.Count - 1; i >= 0; i--)
        {
            Items.Insert(0, newItems[i]);
        }

        NotifyQueueCounts();
        PumpQueue();
        return newItems.Count;
    }

    // MARK: - Batch Download Workspace & Enqueueing

    public BatchParseResult AddBatchUrls(string rawText)
    {
        var existing = BatchEntries.Select(e => e.Url).ToList();
        var result = BatchBuilder.ParseEntries(rawText, _settingsStore.Settings, existing);
        if (result.Entries.Count > 0)
        {
            foreach (var entry in result.Entries)
            {
                BatchEntries.Add(entry);
            }
            BatchError = null;
            OnPropertyChanged(nameof(BatchEntries));
        }
        return result;
    }

    public void RemoveBatchEntry(Guid id)
    {
        var entry = BatchEntries.FirstOrDefault(e => e.Id == id);
        if (entry is not null)
        {
            BatchEntries.Remove(entry);
            OnPropertyChanged(nameof(BatchEntries));
        }
    }

    public void ClearBatchEntries()
    {
        CancelBatchExpansion();
        BatchEntries.Clear();
        BatchError = null;
        OnPropertyChanged(nameof(BatchEntries));
    }

    public void UpdateBatchFormat(Guid id, OutputFormat format)
    {
        var entry = BatchEntries.FirstOrDefault(e => e.Id == id);
        if (entry is not null) entry.Format = format;
    }

    public void UpdateBatchResolution(Guid id, VideoResolution resolution)
    {
        var entry = BatchEntries.FirstOrDefault(e => e.Id == id);
        if (entry is not null) entry.Resolution = resolution;
    }

    public void UpdateBatchBitrate(Guid id, AudioBitrate bitrate)
    {
        var entry = BatchEntries.FirstOrDefault(e => e.Id == id);
        if (entry is not null) entry.Bitrate = bitrate;
    }

    public void UpdateBatchSingleVideoOnly(Guid id, bool singleVideoOnly)
    {
        var entry = BatchEntries.FirstOrDefault(e => e.Id == id);
        if (entry is not null) entry.SingleVideoOnly = singleVideoOnly;
    }

    public void ResetBatchFormatsToDefaults()
    {
        var currentSettings = _settingsStore.Settings;
        foreach (var entry in BatchEntries)
        {
            entry.ResetToDefault(currentSettings);
        }
    }

    public void CancelBatchExpansion()
    {
        _batchExpansionCts?.Cancel();
        _batchExpansionCts?.Dispose();
        _batchExpansionCts = null;
        IsExpandingBatch = false;
        BatchExpansionProgressText = string.Empty;
    }

    public async Task<BatchEnqueueSummary?> StartBatchDownloadAsync()
    {
        var entriesSnapshot = BatchEntries.ToList();
        var folderSnapshot = BatchFolderName;
        var parentSnapshot = BatchParentDirectoryPath;

        var summary = await EnqueueBatchAsync(entriesSnapshot, folderSnapshot, parentSnapshot).ConfigureAwait(false);
        if (summary is null) return null;

        await DispatchAsync(() =>
        {
            if (summary.FailedExpansionUrls.Count == 0)
            {
                if (summary.QueuedCount > 0)
                {
                    BatchEntries.Clear();
                    BatchFolderName = string.Empty;
                }
            }
            else
            {
                var failedSet = new HashSet<string>(summary.FailedExpansionUrls, StringComparer.Ordinal);
                for (var i = BatchEntries.Count - 1; i >= 0; i--)
                {
                    if (!failedSet.Contains(BatchEntries[i].Url))
                        BatchEntries.RemoveAt(i);
                }
            }
            OnPropertyChanged(nameof(BatchEntries));
        }).ConfigureAwait(false);

        return summary;
    }

    public async Task<BatchEnqueueSummary?> EnqueueBatchAsync(
        IReadOnlyList<BatchEntry> entries,
        string folderName,
        string? parentDirectory = null)
    {
        CancelBatchExpansion();
        _dispatch(() => BatchError = null);

        var sanitizedName = BatchBuilder.SanitizeBatchFolderName(folderName);
        if (sanitizedName is null)
        {
            await DispatchAsync(() => BatchError = "Enter a valid folder name before starting the batch download.").ConfigureAwait(false);
            return null;
        }

        if (entries.Count == 0)
        {
            await DispatchAsync(() => BatchError = "Add at least one YouTube or YouTube Music link to the batch.").ConfigureAwait(false);
            return null;
        }

        if (!_dependencyManager.AreCoreDependenciesReady)
        {
            await DispatchAsync(() => BatchError = "Install yt-dlp and ffmpeg in Settings before starting batch downloads.").ConfigureAwait(false);
            return null;
        }

        var baseDir = parentDirectory ?? _settingsStore.Settings.ResolvedDownloadDirectory;
        var dest = Path.Combine(baseDir, sanitizedName);

        try
        {
            Directory.CreateDirectory(dest);
        }
        catch (Exception ex)
        {
            _dispatch(() => BatchError = $"Could not create folder \"{sanitizedName}\": {ex.Message}");
            return null;
        }

        var hasPlaylists = entries.Any(e => e.ShouldExpandAsPlaylist);
        if (!hasPlaylists)
        {
            var newItems = entries.Select(entry => new DownloadItem(
                url: entry.EffectiveUrl,
                title: entry.EffectiveUrl,
                sourceKind: entry.SourceKind,
                format: entry.Format,
                resolution: entry.Resolution,
                bitrate: entry.Bitrate,
                destinationFolder: dest,
                batchFolderName: sanitizedName
            )).ToList();

            await DispatchAsync(() =>
            {
                for (var i = newItems.Count - 1; i >= 0; i--)
                    Items.Insert(0, newItems[i]);
                NotifyQueueCounts();
                PumpQueue();
            }).ConfigureAwait(false);

            return new BatchEnqueueSummary(newItems.Count, [], dest, sanitizedName);
        }

        var cts = new CancellationTokenSource();
        _batchExpansionCts = cts;
        _dispatch(() => IsExpandingBatch = true);

        try
        {
            var ytDlpPath = _dependencyManager.YtDlpPath;
            var binDir = _dependencyManager.BinDirectory;
            var cookieBrowser = _settingsStore.Settings.CookieBrowser;
            var cookiesFile = _settingsStore.Settings.CookiesFilePath;
            var denoPath = File.Exists(_dependencyManager.DenoPath) ? _dependencyManager.DenoPath : null;

            var totalPlaylists = entries.Count(e => e.ShouldExpandAsPlaylist);
            var expandedPlaylists = 0;
            var totalQueued = 0;
            var failedUrls = new List<string>();
            string? lastFailureMessage = null;

            foreach (var entry in entries)
            {
                if (cts.IsCancellationRequested) break;

                if (!entry.ShouldExpandAsPlaylist)
                {
                    var singleItem = new DownloadItem(
                        url: entry.EffectiveUrl,
                        title: entry.EffectiveUrl,
                        sourceKind: entry.SourceKind,
                        format: entry.Format,
                        resolution: entry.Resolution,
                        bitrate: entry.Bitrate,
                        destinationFolder: dest,
                        batchFolderName: sanitizedName
                    );
                    totalQueued++;
                    await DispatchAsync(() =>
                    {
                        Items.Insert(0, singleItem);
                        NotifyQueueCounts();
                        PumpQueue();
                    }).ConfigureAwait(false);
                    continue;
                }

                expandedPlaylists++;
                var currentIdx = expandedPlaylists;
                _dispatch(() => BatchExpansionProgressText = $"Expanding playlist {currentIdx} of {totalPlaylists}...");

                var args = CommandBuilder.InspectionArguments(
                    urls: [entry.EffectiveUrl],
                    noPlaylist: false,
                    cookieBrowser: cookieBrowser,
                    binDirectory: binDir,
                    denoPath: denoPath,
                    cookiesFilePath: cookiesFile
                );

                try
                {
                    var result = await _processRunner.RunCapturingOutputAsync(ytDlpPath, args, binDir, cts.Token).ConfigureAwait(false);
                    if (cts.IsCancellationRequested) break;

                    var lines = result.Stdout.Split(['\r', '\n']);
                    var collection = PlaylistJsonParser.Parse(lines, entry.SourceKind, sanitizedName);

                    if (collection.Items.Count == 0)
                    {
                        failedUrls.Add(entry.Url);
                        var errLine = result.Stderr
                            .Split(['\r', '\n'], StringSplitOptions.RemoveEmptyEntries)
                            .LastOrDefault(l => !string.IsNullOrWhiteSpace(l));
                        lastFailureMessage = errLine ?? "No tracks found in playlist URL.";
                    }
                    else
                    {
                        var expandedItems = collection.Items.Select(video => new DownloadItem(
                            url: video.WebpageUrl,
                            title: video.Title,
                            sourceKind: video.SourceKind,
                            format: entry.Format,
                            resolution: entry.Resolution,
                            bitrate: entry.Bitrate,
                            destinationFolder: dest,
                            batchFolderName: sanitizedName,
                            thumbnailUrl: video.ThumbnailUrl
                        )).ToList();

                        totalQueued += expandedItems.Count;
                        await DispatchAsync(() =>
                        {
                            for (var i = expandedItems.Count - 1; i >= 0; i--)
                                Items.Insert(0, expandedItems[i]);
                            NotifyQueueCounts();
                            PumpQueue();
                        }).ConfigureAwait(false);
                    }
                }
                catch (OperationCanceledException)
                {
                    break;
                }
                catch (Exception ex)
                {
                    failedUrls.Add(entry.Url);
                    lastFailureMessage = ex.Message;
                }
            }

            if (failedUrls.Count > 0)
            {
                var prefix = failedUrls.Count == 1
                    ? "1 playlist link could not be expanded"
                    : $"{failedUrls.Count} playlist links could not be expanded";
                var errorText = lastFailureMessage is not null ? $"{prefix}: {lastFailureMessage}" : $"{prefix}.";
                await DispatchAsync(() => BatchError = errorText).ConfigureAwait(false);
            }

            return new BatchEnqueueSummary(totalQueued, failedUrls, dest, sanitizedName);
        }
        finally
        {
            await DispatchAsync(() =>
            {
                IsExpandingBatch = false;
                BatchExpansionProgressText = string.Empty;
                if (ReferenceEquals(_batchExpansionCts, cts))
                    _batchExpansionCts = null;
            }).ConfigureAwait(false);
            cts.Dispose();
        }
    }

    // MARK: - Queue Controls

    public void Cancel(Guid id)
    {
        if (_runningTasks.Remove(id, out var cts))
        {
            cts.Cancel();
            cts.Dispose();
        }

        var item = Items.FirstOrDefault(i => i.Id == id);
        if (item is not null && !item.Status.IsTerminal())
        {
            item.Status = DownloadStatusKind.Cancelled;
            item.SpeedText = string.Empty;
            item.EtaText = string.Empty;
        }

        NotifyQueueCounts();
        PumpQueue();
    }

    public void CancelAll()
    {
        foreach (var kv in _runningTasks.ToList())
        {
            kv.Value.Cancel();
            kv.Value.Dispose();
        }
        _runningTasks.Clear();

        foreach (var item in Items)
        {
            if (!item.Status.IsTerminal())
            {
                item.Status = DownloadStatusKind.Cancelled;
                item.SpeedText = string.Empty;
                item.EtaText = string.Empty;
            }
        }

        NotifyQueueCounts();
    }

    public void Retry(Guid id)
    {
        var item = Items.FirstOrDefault(i => i.Id == id);
        if (item is null) return;

        if (_runningTasks.Remove(id, out var cts))
        {
            cts.Cancel();
            cts.Dispose();
        }

        item.Status = DownloadStatusKind.Queued;
        item.FailureReason = null;
        item.Progress = 0;
        item.SpeedText = string.Empty;
        item.EtaText = string.Empty;
        item.OutputFilePath = null;
        item.AppendLog("--- Retrying download ---");

        NotifyQueueCounts();
        PumpQueue();
    }

    public void Remove(Guid id)
    {
        if (_runningTasks.Remove(id, out var cts))
        {
            cts.Cancel();
            cts.Dispose();
        }

        var item = Items.FirstOrDefault(i => i.Id == id);
        if (item is not null)
            Items.Remove(item);

        NotifyQueueCounts();
        PumpQueue();
    }

    public void ClearCompleted()
    {
        for (var i = Items.Count - 1; i >= 0; i--)
        {
            if (Items[i].Status is DownloadStatusKind.Completed or DownloadStatusKind.Cancelled)
                Items.RemoveAt(i);
        }
        NotifyQueueCounts();
    }

    // MARK: - Scheduler

    private void PumpQueue()
    {
        var maxConcurrent = _settingsStore.Settings.MaxConcurrentDownloads;
        var active = _runningTasks.Count;
        if (active >= maxConcurrent) return;

        // Start oldest queued item first (end of list)
        for (var idx = Items.Count - 1; idx >= 0 && active < maxConcurrent; idx--)
        {
            var item = Items[idx];
            if (item.Status == DownloadStatusKind.Queued)
            {
                StartTask(item);
                active++;
            }
        }
    }

    private void StartTask(DownloadItem item)
    {
        if (!_dependencyManager.AreCoreDependenciesReady)
        {
            item.Status = DownloadStatusKind.Failed;
            item.FailureReason = "yt-dlp or ffmpeg is not installed. Open Settings to install.";
            NotifyQueueCounts();
            return;
        }

        item.Status = DownloadStatusKind.FetchingInfo;
        item.FailureReason = null;
        item.Progress = 0;
        NotifyQueueCounts();

        var settings = _settingsStore.Settings.Clone();
        var denoPath = File.Exists(_dependencyManager.DenoPath) ? _dependencyManager.DenoPath : null;

        var args = CommandBuilder.DownloadArguments(
            url: item.Url,
            format: item.Format,
            resolution: item.Resolution,
            bitrate: item.Bitrate,
            destinationFolder: item.DestinationFolder,
            embedMetadata: settings.EmbedMetadata,
            embedThumbnail: settings.EmbedThumbnail,
            cookieBrowser: settings.CookieBrowser,
            binDirectory: _dependencyManager.BinDirectory,
            denoPath: denoPath,
            cookiesFilePath: settings.CookiesFilePath
        );

        var ytDlpPath = _dependencyManager.YtDlpPath;
        var binDir = _dependencyManager.BinDirectory;
        var cts = new CancellationTokenSource();
        _runningTasks[item.Id] = cts;

        _ = Task.Run(async () =>
        {
            string? lastErrorLine = null;
            try
            {
                Directory.CreateDirectory(item.DestinationFolder);

                await foreach (var rawLine in _processRunner.RunStreamingAsync(ytDlpPath, args, binDir, cts.Token).ConfigureAwait(false))
                {
                    if (cts.IsCancellationRequested) break;
                    var evt = ProgressParser.Parse(rawLine);

                    _dispatch(() =>
                    {
                        if (!Items.Contains(item) || cts.IsCancellationRequested) return;

                        switch (evt.Kind)
                        {
                            case ProgressEventKind.Progress:
                                item.Status = DownloadStatusKind.Downloading;
                                item.Progress = Math.Max(item.Progress, evt.Progress);
                                if (!string.IsNullOrEmpty(evt.Speed)) item.SpeedText = evt.Speed;
                                if (!string.IsNullOrEmpty(evt.Eta)) item.EtaText = evt.Eta;
                                if (!string.IsNullOrEmpty(evt.Size)) item.TotalSizeText = evt.Size;
                                break;

                            case ProgressEventKind.Converting:
                                item.Status = DownloadStatusKind.Converting;
                                item.Progress = 1.0;
                                item.SpeedText = string.Empty;
                                item.EtaText = string.Empty;
                                item.AppendLog(evt.Text);
                                break;

                            case ProgressEventKind.OutputFile:
                                item.OutputFilePath = evt.Text;
                                break;

                            case ProgressEventKind.Title:
                                if (item.Title == item.Url)
                                    item.Title = evt.Text;
                                break;

                            case ProgressEventKind.Error:
                                lastErrorLine = evt.Text;
                                item.AppendLog($"ERROR: {evt.Text}");
                                break;

                            case ProgressEventKind.Log:
                                if (!string.IsNullOrEmpty(evt.Text))
                                    item.AppendLog(evt.Text);
                                break;
                        }
                        NotifyQueueCounts();
                    });
                }

                _dispatch(() =>
                {
                    if (Items.Contains(item))
                    {
                        if (cts.IsCancellationRequested)
                        {
                            item.Status = DownloadStatusKind.Cancelled;
                        }
                        else
                        {
                            item.Status = DownloadStatusKind.Completed;
                            item.Progress = 1.0;
                            item.SpeedText = string.Empty;
                            item.EtaText = string.Empty;
                        }
                    }
                    FinishTask(item.Id, cts);
                });
            }
            catch (OperationCanceledException)
            {
                _dispatch(() =>
                {
                    if (Items.Contains(item))
                        item.Status = DownloadStatusKind.Cancelled;
                    FinishTask(item.Id, cts);
                });
            }
            catch (Exception ex)
            {
                _dispatch(() =>
                {
                    if (Items.Contains(item))
                    {
                        if (cts.IsCancellationRequested)
                        {
                            item.Status = DownloadStatusKind.Cancelled;
                        }
                        else
                        {
                            var reason = lastErrorLine ?? ex.Message;
                            item.Status = DownloadStatusKind.Failed;
                            item.FailureReason = reason;
                            item.AppendLog($"FAILED: {reason}");
                        }
                    }
                    FinishTask(item.Id, cts);
                });
            }
        }, CancellationToken.None);
    }

    private void FinishTask(Guid id, CancellationTokenSource cts)
    {
        if (_runningTasks.TryGetValue(id, out var existing) && ReferenceEquals(existing, cts))
        {
            _runningTasks.Remove(id);
        }
        cts.Dispose();
        NotifyQueueCounts();
        PumpQueue();
    }

    private void NotifyQueueCounts()
    {
        OnPropertyChanged(nameof(ActiveCount));
        OnPropertyChanged(nameof(QueuedCount));
        OnPropertyChanged(nameof(CompletedCount));
        OnPropertyChanged(nameof(FailedCount));
        OnPropertyChanged(nameof(HasFinishedItems));
        OnPropertyChanged(nameof(FirstActiveOrQueuedItem));
    }

    private void _dispatch(Action action)
    {
        if (_customDispatch is not null)
        {
            _customDispatch(action);
            return;
        }

        if (_syncContext is null || ReferenceEquals(SynchronizationContext.Current, _syncContext))
        {
            action();
        }
        else
        {
            _syncContext.Post(_ => action(), null);
        }
    }

    private Task DispatchAsync(Action action)
    {
        if (_customDispatch is not null)
        {
            var tcs = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            _customDispatch(() =>
            {
                try
                {
                    action();
                    tcs.TrySetResult();
                }
                catch (Exception ex)
                {
                    tcs.TrySetException(ex);
                }
            });
            return tcs.Task;
        }

        if (_syncContext is null || ReferenceEquals(SynchronizationContext.Current, _syncContext))
        {
            action();
            return Task.CompletedTask;
        }

        var done = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        _syncContext.Post(_ =>
        {
            try
            {
                action();
                done.TrySetResult();
            }
            catch (Exception ex)
            {
                done.TrySetException(ex);
            }
        }, null);
        return done.Task;
    }

    private bool SetField<T>(ref T field, T value, [CallerMemberName] string? propertyName = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
            return false;
        field = value;
        OnPropertyChanged(propertyName);
        return true;
    }

    private void OnPropertyChanged([CallerMemberName] string? propertyName = null) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
}
