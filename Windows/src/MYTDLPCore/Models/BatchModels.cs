using System.ComponentModel;
using System.Runtime.CompilerServices;

namespace MYTDLPCore.Models;

public sealed class BatchEntry : INotifyPropertyChanged
{
    public Guid Id { get; }
    public string Url { get; }
    public SourceKind SourceKind { get; }
    public bool IsPurePlaylist { get; }
    public bool IsVideoInPlaylist { get; }

    private bool _singleVideoOnly;
    public bool SingleVideoOnly
    {
        get => _singleVideoOnly;
        set
        {
            if (_singleVideoOnly != value)
            {
                _singleVideoOnly = value;
                OnPropertyChanged();
                OnPropertyChanged(nameof(ShouldExpandAsPlaylist));
                OnPropertyChanged(nameof(EffectiveUrl));
            }
        }
    }

    private OutputFormat _format;
    public OutputFormat Format
    {
        get => _format;
        set
        {
            if (_format != value)
            {
                _format = value;
                OnPropertyChanged();
                OnPropertyChanged(nameof(IsVideoFormat));
                OnPropertyChanged(nameof(IsAudioWithBitrate));
                OnPropertyChanged(nameof(IsLosslessAudio));
                OnPropertyChanged(nameof(FormatLabel));
            }
        }
    }

    private VideoResolution _resolution;
    public VideoResolution Resolution
    {
        get => _resolution;
        set
        {
            if (_resolution != value)
            {
                _resolution = value;
                OnPropertyChanged();
                OnPropertyChanged(nameof(ResolutionLabel));
            }
        }
    }

    private AudioBitrate _bitrate;
    public AudioBitrate Bitrate
    {
        get => _bitrate;
        set
        {
            if (_bitrate != value)
            {
                _bitrate = value;
                OnPropertyChanged();
                OnPropertyChanged(nameof(BitrateLabel));
            }
        }
    }

    public bool ShouldExpandAsPlaylist => IsPurePlaylist || (IsVideoInPlaylist && !SingleVideoOnly);

    public string EffectiveUrl
    {
        get
        {
            var normalized = UrlInspector.NormalizeForYtDlp(Url);
            if (IsVideoInPlaylist && SingleVideoOnly)
                return UrlInspector.StripPlaylistParameter(normalized);
            return normalized;
        }
    }

    public bool IsVideoFormat => Format.Kind() == MediaKind.Video;
    public bool IsAudioWithBitrate => Format.SupportsBitrate();
    public bool IsLosslessAudio => Format.IsLosslessAudio();
    public string FormatLabel => Format.DisplayName();
    public string ResolutionLabel => Resolution.ShortLabel();
    public string BitrateLabel => Bitrate.ShortLabel();
    public string SourceBadgeLabel => SourceKind.BadgeLabel();

    public event PropertyChangedEventHandler? PropertyChanged;

    public BatchEntry(
        string url,
        SourceKind sourceKind,
        bool isPurePlaylist,
        bool isVideoInPlaylist,
        OutputFormat format,
        VideoResolution resolution,
        AudioBitrate bitrate,
        bool singleVideoOnly = true,
        Guid? id = null)
    {
        Id = id ?? Guid.NewGuid();
        Url = url;
        SourceKind = sourceKind;
        IsPurePlaylist = isPurePlaylist;
        IsVideoInPlaylist = isVideoInPlaylist;
        _singleVideoOnly = singleVideoOnly;
        _format = format;
        _resolution = resolution;
        _bitrate = bitrate;
    }

    public void ResetToDefault(AppSettings settings)
    {
        var defaults = BatchBuilder.DefaultFormatConfig(SourceKind, settings);
        Format = defaults.Format;
        Resolution = defaults.Resolution;
        Bitrate = defaults.Bitrate;
    }

    private void OnPropertyChanged([CallerMemberName] string? propertyName = null) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
}

public sealed record BatchParseResult(
    IReadOnlyList<BatchEntry> Entries,
    int DuplicateCount,
    IReadOnlyList<string> InvalidLines
);

public sealed record BatchEnqueueSummary(
    int QueuedCount,
    IReadOnlyList<string> FailedExpansionUrls,
    string DestinationFolder,
    string FolderName
);

public static class BatchBuilder
{
    private static readonly char[] InvalidFolderChars = ['/', ':', '\\', '?', '%', '*', '|', '"', '<', '>'];

    private static readonly HashSet<string> WindowsReservedNames = new(StringComparer.OrdinalIgnoreCase)
    {
        "CON", "PRN", "AUX", "NUL",
        "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8", "COM9",
        "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"
    };

    public static (OutputFormat Format, VideoResolution Resolution, AudioBitrate Bitrate) DefaultFormatConfig(
        SourceKind sourceKind,
        AppSettings settings) => sourceKind switch
    {
        SourceKind.YouTubeMusic => (
            settings.DefaultYouTubeMusicFormat,
            settings.DefaultYouTubeResolution,
            settings.DefaultYouTubeMusicBitrate
        ),
        _ => (
            settings.DefaultYouTubeFormat,
            settings.DefaultYouTubeResolution,
            settings.DefaultYouTubeMusicBitrate
        )
    };

    public static BatchParseResult ParseEntries(
        string rawText,
        AppSettings settings,
        IEnumerable<string>? existingUrls = null)
    {
        var nonEmptyLines = (rawText ?? string.Empty)
            .Split(['\r', '\n'], StringSplitOptions.RemoveEmptyEntries)
            .Select(l => l.Trim())
            .Where(l => !string.IsNullOrEmpty(l));

        var seenNormalized = new HashSet<string>(
            (existingUrls ?? []).Select(UrlInspector.NormalizeForYtDlp),
            StringComparer.Ordinal
        );

        var entries = new List<BatchEntry>();
        var duplicateCount = 0;
        var invalidLines = new List<string>();

        foreach (var line in nonEmptyLines)
        {
            var analysis = UrlInspector.Analyze(line);
            var item = analysis.Items.FirstOrDefault();
            if (item is null)
            {
                invalidLines.Add(line);
                continue;
            }

            var normalizedKey = UrlInspector.NormalizeForYtDlp(item.UrlString);
            if (!seenNormalized.Add(normalizedKey))
            {
                duplicateCount++;
                continue;
            }

            var defaults = DefaultFormatConfig(item.SourceKind, settings);
            entries.Add(new BatchEntry(
                url: item.UrlString,
                sourceKind: item.SourceKind,
                isPurePlaylist: item.IsPurePlaylist,
                isVideoInPlaylist: item.IsVideoInPlaylist,
                format: defaults.Format,
                resolution: defaults.Resolution,
                bitrate: defaults.Bitrate,
                singleVideoOnly: true
            ));
        }

        return new BatchParseResult(entries, duplicateCount, invalidLines);
    }

    public static string? SanitizeBatchFolderName(string? rawName)
    {
        var trimmed = (rawName ?? string.Empty).Trim();
        if (string.IsNullOrEmpty(trimmed))
            return null;

        var chars = trimmed.Select(c => Array.IndexOf(InvalidFolderChars, c) >= 0 ? '-' : c).ToArray();
        var replaced = new string(chars).Trim();

        // Reject names that collapse to empty or dot-only traversal segments
        var strippedDots = replaced.Trim('.');
        if (string.IsNullOrEmpty(replaced) || string.IsNullOrEmpty(strippedDots))
            return null;

        // On Windows, strip trailing dots and spaces so Directory.CreateDirectory matches Explorer path
        replaced = replaced.TrimEnd('.', ' ');
        if (string.IsNullOrEmpty(replaced))
            return null;

        if (replaced.Length > 80)
            replaced = replaced[..80].TrimEnd('.', ' ');

        if (string.IsNullOrEmpty(replaced))
            return null;

        // Guard Windows reserved device names (e.g., CON, NUL, PRN, COM1)
        var baseName = replaced.Split('.')[0];
        if (WindowsReservedNames.Contains(baseName))
            replaced = $"{replaced}-folder";

        return replaced;
    }

    public static string? ResolveDestinationFolder(string baseDirectory, string? folderName)
    {
        var sanitized = SanitizeBatchFolderName(folderName);
        if (sanitized is null)
            return null;

        return Path.Combine(baseDirectory, sanitized);
    }
}
