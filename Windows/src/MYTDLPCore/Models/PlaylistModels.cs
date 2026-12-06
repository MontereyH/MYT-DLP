using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace MYTDLPCore.Models;

public sealed class DetectedVideoItem : INotifyPropertyChanged
{
    public string Id { get; }
    public int Index { get; }
    public string Title { get; }
    public string Uploader { get; }
    public int? DurationSeconds { get; }
    public string? ThumbnailUrl { get; }
    public string WebpageUrl { get; }
    public SourceKind SourceKind { get; }

    private bool _isSelected;
    public bool IsSelected
    {
        get => _isSelected;
        set
        {
            if (_isSelected != value)
            {
                _isSelected = value;
                OnPropertyChanged();
            }
        }
    }

    public string IndexLabel => $"#{Index:D2}";
    public bool IsYouTubeMusic => SourceKind == SourceKind.YouTubeMusic;

    public string FormattedDuration
    {
        get
        {
            if (DurationSeconds is null || DurationSeconds < 0)
                return "--:--";

            var seconds = DurationSeconds.Value;
            var hours = seconds / 3600;
            var mins = (seconds % 3600) / 60;
            var secs = seconds % 60;
            return hours > 0
                ? $"{hours}:{mins:D2}:{secs:D2}"
                : $"{mins}:{secs:D2}";
        }
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    public DetectedVideoItem(
        string id,
        int index,
        string title,
        string uploader,
        int? durationSeconds,
        string? thumbnailUrl,
        string webpageUrl,
        SourceKind sourceKind,
        bool isSelected = true)
    {
        Id = id;
        Index = index;
        Title = title;
        Uploader = uploader;
        DurationSeconds = durationSeconds;
        ThumbnailUrl = thumbnailUrl;
        WebpageUrl = webpageUrl;
        SourceKind = sourceKind;
        _isSelected = isSelected;
    }

    private void OnPropertyChanged([CallerMemberName] string? propertyName = null) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
}

public sealed class DetectedCollection
{
    public string Title { get; }
    public bool IsPlaylist { get; }
    public SourceKind SourceKind { get; }
    public List<DetectedVideoItem> Items { get; }

    public DetectedCollection(string title, bool isPlaylist, SourceKind sourceKind, List<DetectedVideoItem> items)
    {
        Title = title;
        IsPlaylist = isPlaylist;
        SourceKind = sourceKind;
        Items = items;
    }

    public int SelectedCount => Items.Count(i => i.IsSelected);
    public int SkippedCount => Items.Count - SelectedCount;
}

public static class PlaylistJsonParser
{
    private sealed class RawThumbnail
    {
        [JsonPropertyName("url")]
        public string? Url { get; set; }
    }

    private sealed class RawEntry
    {
        [JsonPropertyName("id")]
        public string? Id { get; set; }

        [JsonPropertyName("title")]
        public string? Title { get; set; }

        [JsonPropertyName("uploader")]
        public string? Uploader { get; set; }

        [JsonPropertyName("channel")]
        public string? Channel { get; set; }

        [JsonPropertyName("playlist_uploader")]
        public string? PlaylistUploader { get; set; }

        [JsonPropertyName("duration")]
        public double? Duration { get; set; }

        [JsonPropertyName("thumbnail")]
        public string? Thumbnail { get; set; }

        [JsonPropertyName("thumbnails")]
        public List<RawThumbnail>? Thumbnails { get; set; }

        [JsonPropertyName("webpage_url")]
        public string? WebpageUrl { get; set; }

        [JsonPropertyName("url")]
        public string? Url { get; set; }

        [JsonPropertyName("playlist_title")]
        public string? PlaylistTitle { get; set; }

        [JsonPropertyName("playlist")]
        public string? Playlist { get; set; }

        [JsonPropertyName("playlist_index")]
        public int? PlaylistIndex { get; set; }
    }

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNameCaseInsensitive = true
    };

    public static DetectedCollection Parse(
        IEnumerable<string> ndjsonLines,
        SourceKind fallbackSourceKind,
        string fallbackTitle)
    {
        var items = new List<DetectedVideoItem>();
        string? detectedTitle = null;
        var offset = 0;

        foreach (var rawLine in ndjsonLines)
        {
            offset++;
            var trimmed = rawLine.Trim();
            if (!trimmed.StartsWith('{'))
                continue;

            RawEntry? entry;
            try
            {
                entry = JsonSerializer.Deserialize<RawEntry>(trimmed, JsonOptions);
            }
            catch
            {
                continue;
            }

            if (entry is null)
                continue;

            if (detectedTitle is null)
            {
                if (!string.IsNullOrEmpty(entry.PlaylistTitle))
                    detectedTitle = entry.PlaylistTitle;
                else if (!string.IsNullOrEmpty(entry.Playlist))
                    detectedTitle = entry.Playlist;
            }

            var rawId = entry.Id ?? $"item-{offset}";
            var title = !string.IsNullOrEmpty(entry.Title) ? entry.Title : $"Untitled ({rawId})";
            var uploader = entry.Uploader ?? entry.Channel ?? entry.PlaylistUploader ?? "Unknown";
            int? duration = entry.Duration.HasValue ? (int)Math.Round(entry.Duration.Value, MidpointRounding.AwayFromZero) : null;

            string? thumbStr = entry.Thumbnails is { Count: > 0 }
                ? entry.Thumbnails.LastOrDefault(t => !string.IsNullOrEmpty(t.Url))?.Url
                : null;
            thumbStr ??= entry.Thumbnail;
            string? thumbUrl = !string.IsNullOrEmpty(thumbStr) && Uri.TryCreate(thumbStr, UriKind.Absolute, out _)
                ? thumbStr
                : null;

            string resolvedUrl;
            if (!string.IsNullOrEmpty(entry.WebpageUrl) && entry.WebpageUrl.StartsWith("http", StringComparison.OrdinalIgnoreCase))
            {
                resolvedUrl = entry.WebpageUrl;
            }
            else if (!string.IsNullOrEmpty(entry.Url) && entry.Url.StartsWith("http", StringComparison.OrdinalIgnoreCase))
            {
                resolvedUrl = entry.Url;
            }
            else
            {
                var idToUse = entry.Url ?? rawId;
                resolvedUrl = fallbackSourceKind == SourceKind.YouTubeMusic
                    ? $"https://music.youtube.com/watch?v={idToUse}"
                    : $"https://www.youtube.com/watch?v={idToUse}";
            }

            var itemSource = fallbackSourceKind;
            if (Uri.TryCreate(resolvedUrl, UriKind.Absolute, out var parsedUri))
            {
                var classified = UrlInspector.ClassifyHost(parsedUri.Host);
                if (classified != SourceKind.Other)
                    itemSource = classified;
            }

            var uniqueId = $"{rawId}-{offset}";
            items.Add(new DetectedVideoItem(
                id: uniqueId,
                index: entry.PlaylistIndex ?? (items.Count + 1),
                title: title,
                uploader: uploader,
                durationSeconds: duration,
                thumbnailUrl: thumbUrl,
                webpageUrl: resolvedUrl,
                sourceKind: itemSource,
                isSelected: true
            ));
        }

        var isPlaylist = detectedTitle is not null || items.Count > 1;
        return new DetectedCollection(
            title: detectedTitle ?? fallbackTitle,
            isPlaylist: isPlaylist,
            sourceKind: fallbackSourceKind,
            items: items
        );
    }
}
