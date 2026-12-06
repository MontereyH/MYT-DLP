using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Runtime.CompilerServices;

namespace MYTDLPCore.Models;

public enum DownloadStatusKind
{
    Queued,
    FetchingInfo,
    Downloading,
    Converting,
    Completed,
    Failed,
    Cancelled
}

public static class DownloadStatusKindExtensions
{
    public static string Label(this DownloadStatusKind status) => status switch
    {
        DownloadStatusKind.Queued => "QUEUED",
        DownloadStatusKind.FetchingInfo => "FETCHING",
        DownloadStatusKind.Downloading => "DOWNLOADING",
        DownloadStatusKind.Converting => "CONVERTING",
        DownloadStatusKind.Completed => "DONE",
        DownloadStatusKind.Failed => "FAILED",
        DownloadStatusKind.Cancelled => "CANCELLED",
        _ => "QUEUED"
    };

    public static bool IsTerminal(this DownloadStatusKind status) =>
        status is DownloadStatusKind.Completed or DownloadStatusKind.Failed or DownloadStatusKind.Cancelled;

    public static bool IsActive(this DownloadStatusKind status) =>
        status is DownloadStatusKind.FetchingInfo or DownloadStatusKind.Downloading or DownloadStatusKind.Converting;
}

public sealed class DownloadItem : INotifyPropertyChanged
{
    public Guid Id { get; }
    public string Url { get; }
    public SourceKind SourceKind { get; }
    public OutputFormat Format { get; }
    public VideoResolution Resolution { get; }
    public AudioBitrate Bitrate { get; }
    public string DestinationFolder { get; }
    public string? BatchFolderName { get; }
    public string? ThumbnailUrl { get; }
    public DateTimeOffset CreatedAt { get; }

    private string _title;
    public string Title
    {
        get => _title;
        set => SetField(ref _title, value);
    }

    private DownloadStatusKind _status;
    public DownloadStatusKind Status
    {
        get => _status;
        set
        {
            if (SetField(ref _status, value))
            {
                OnPropertyChanged(nameof(StatusLabel));
                OnPropertyChanged(nameof(IsTerminal));
                OnPropertyChanged(nameof(IsActive));
                OnPropertyChanged(nameof(IsCompleted));
                OnPropertyChanged(nameof(IsRetryable));
            }
        }
    }

    private string? _failureReason;
    public string? FailureReason
    {
        get => _failureReason;
        set => SetField(ref _failureReason, value);
    }

    private double _progress;
    public double Progress
    {
        get => _progress;
        set
        {
            var clamped = Math.Clamp(value, 0, 1);
            if (SetField(ref _progress, clamped))
            {
                OnPropertyChanged(nameof(ProgressPercentText));
            }
        }
    }

    private string _speedText = string.Empty;
    public string SpeedText
    {
        get => _speedText;
        set => SetField(ref _speedText, value);
    }

    private string _etaText = string.Empty;
    public string EtaText
    {
        get => _etaText;
        set => SetField(ref _etaText, value);
    }

    private string _totalSizeText = string.Empty;
    public string TotalSizeText
    {
        get => _totalSizeText;
        set => SetField(ref _totalSizeText, value);
    }

    private string? _outputFilePath;
    public string? OutputFilePath
    {
        get => _outputFilePath;
        set => SetField(ref _outputFilePath, value);
    }

    private bool _isLogExpanded;
    public bool IsLogExpanded
    {
        get => _isLogExpanded;
        set
        {
            if (SetField(ref _isLogExpanded, value))
                OnPropertyChanged(nameof(LogButtonLabel));
        }
    }

    public ObservableCollection<string> LogLines { get; } = [];

    public string StatusLabel => Status.Label();
    public bool IsTerminal => Status.IsTerminal();
    public bool IsActive => Status.IsActive();
    public bool IsCompleted => Status == DownloadStatusKind.Completed;
    public bool IsRetryable => Status is DownloadStatusKind.Failed or DownloadStatusKind.Cancelled;
    public bool IsYouTubeMusic => SourceKind == SourceKind.YouTubeMusic;
    public string LogButtonLabel => IsLogExpanded ? "HIDE LOG" : "LOG";
    public string ProgressPercentText => $"{(int)Math.Round(Progress * 100)}%";
    public string FormatBadge => Format.DisplayName();

    public string? QualityBadge
    {
        get
        {
            if (Format.Kind() == MediaKind.Video && Resolution != VideoResolution.Best)
                return Resolution.ShortLabel();
            if (Format.SupportsBitrate() && Bitrate != AudioBitrate.Best)
                return Bitrate.ShortLabel();
            return null;
        }
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    public DownloadItem(
        string url,
        string title,
        SourceKind sourceKind,
        OutputFormat format,
        VideoResolution resolution,
        AudioBitrate bitrate,
        string destinationFolder,
        string? batchFolderName = null,
        string? thumbnailUrl = null,
        DownloadStatusKind status = DownloadStatusKind.Queued,
        Guid? id = null)
    {
        Id = id ?? Guid.NewGuid();
        Url = url;
        _title = title;
        SourceKind = sourceKind;
        Format = format;
        Resolution = resolution;
        Bitrate = bitrate;
        DestinationFolder = destinationFolder;
        BatchFolderName = batchFolderName;
        ThumbnailUrl = thumbnailUrl;
        _status = status;
        CreatedAt = DateTimeOffset.UtcNow;
    }

    public void AppendLog(string line)
    {
        LogLines.Add(line);
        while (LogLines.Count > 100)
        {
            LogLines.RemoveAt(0);
        }
        OnPropertyChanged(nameof(LogText));
    }

    public string LogText => LogLines.Count == 0
        ? "No log output yet."
        : string.Join(Environment.NewLine, LogLines);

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
