using System.Text.Json.Serialization;

namespace MYTDLPCore.Models;

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum SourceKind
{
    YouTube,
    YouTubeMusic,
    Other
}

public static class SourceKindExtensions
{
    public static string BadgeLabel(this SourceKind kind) => kind switch
    {
        SourceKind.YouTube => "YOUTUBE",
        SourceKind.YouTubeMusic => "YT MUSIC",
        SourceKind.Other => "URL",
        _ => "URL"
    };
}

public sealed record UrlAnalysisItem(
    string UrlString,
    SourceKind SourceKind,
    bool IsPurePlaylist,
    bool IsVideoInPlaylist
);

public sealed record InputAnalysis(
    IReadOnlyList<string> Urls,
    IReadOnlyList<UrlAnalysisItem> Items,
    SourceKind PrimarySourceKind,
    bool IsBatch,
    bool IsPurePlaylist,
    bool IsVideoInPlaylist,
    bool HasValidUrl
)
{
    public bool RequiresInspection => IsBatch || IsPurePlaylist;

    public bool RequiresInspectionFor(bool singleVideoOnly)
    {
        if (IsBatch) return true;
        if (IsPurePlaylist) return true;
        if (IsVideoInPlaylist && !singleVideoOnly) return true;
        return false;
    }
}

public static class UrlInspector
{
    public static InputAnalysis Analyze(string rawText)
    {
        var lines = (rawText ?? string.Empty)
            .Split(['\r', '\n'], StringSplitOptions.RemoveEmptyEntries)
            .Select(l => l.Trim())
            .Where(l => !string.IsNullOrEmpty(l));

        var validItems = new List<UrlAnalysisItem>();

        foreach (var line in lines)
        {
            if (!Uri.TryCreate(line, UriKind.Absolute, out var uri))
                continue;

            var scheme = uri.Scheme.ToLowerInvariant();
            if (scheme is not ("http" or "https"))
                continue;

            var host = uri.Host.ToLowerInvariant();
            if (string.IsNullOrEmpty(host))
                continue;

            var source = ClassifyHost(host);
            var path = uri.AbsolutePath.ToLowerInvariant();
            var queryItems = ParseQuery(uri.Query);

            var hasListParam = queryItems.Any(kv =>
                string.Equals(kv.Key, "list", StringComparison.Ordinal) && !string.IsNullOrEmpty(kv.Value));
            var hasVideoParam = queryItems.Any(kv =>
                string.Equals(kv.Key, "v", StringComparison.Ordinal) && !string.IsNullOrEmpty(kv.Value));
            var isShortLink = host == "youtu.be" && path.Length > 1;

            var isPlaylistPath = path.StartsWith("/playlist", StringComparison.Ordinal)
                || path.StartsWith("/browse/", StringComparison.Ordinal)
                || path.StartsWith("/album/", StringComparison.Ordinal)
                || path.EndsWith("/videos", StringComparison.Ordinal)
                || path.EndsWith("/releases", StringComparison.Ordinal);

            var isPurePlaylist = isPlaylistPath || (hasListParam && !hasVideoParam && !isShortLink);
            var isVideoInPlaylist = hasListParam && (hasVideoParam || isShortLink);

            validItems.Add(new UrlAnalysisItem(line, source, isPurePlaylist, isVideoInPlaylist));
        }

        SourceKind primary;
        if (validItems.Count == 0)
        {
            primary = SourceKind.Other;
        }
        else if (validItems.All(i => i.SourceKind == SourceKind.YouTubeMusic))
        {
            primary = SourceKind.YouTubeMusic;
        }
        else
        {
            primary = validItems[0].SourceKind;
        }

        var isBatch = validItems.Count > 1;
        var isPure = validItems.Count == 1 && validItems[0].IsPurePlaylist;
        var isVidInPl = validItems.Count == 1 && validItems[0].IsVideoInPlaylist;

        return new InputAnalysis(
            Urls: validItems.Select(i => i.UrlString).ToList(),
            Items: validItems,
            PrimarySourceKind: primary,
            IsBatch: isBatch,
            IsPurePlaylist: isPure,
            IsVideoInPlaylist: isVidInPl,
            HasValidUrl: validItems.Count > 0
        );
    }

    public static SourceKind ClassifyHost(string host)
    {
        var lower = (host ?? string.Empty).ToLowerInvariant();
        if (lower == "music.youtube.com" || lower.EndsWith(".music.youtube.com", StringComparison.Ordinal))
            return SourceKind.YouTubeMusic;

        if (lower == "youtu.be"
            || lower == "youtube.com"
            || lower.EndsWith(".youtube.com", StringComparison.Ordinal)
            || lower == "youtube-nocookie.com"
            || lower.EndsWith(".youtube-nocookie.com", StringComparison.Ordinal))
        {
            return SourceKind.YouTube;
        }

        return SourceKind.Other;
    }

    public static string NormalizeForYtDlp(string urlString)
    {
        if (!Uri.TryCreate(urlString, UriKind.Absolute, out var uri))
            return urlString;

        var host = uri.Host.ToLowerInvariant();
        if (host != "music.youtube.com" && !host.EndsWith(".music.youtube.com", StringComparison.Ordinal))
            return urlString;

        var path = uri.AbsolutePath;
        if (path.StartsWith("/browse/VL", StringComparison.Ordinal))
        {
            var listId = path["/browse/VL".Length..];
            if (!string.IsNullOrEmpty(listId))
                return $"https://music.youtube.com/playlist?list={listId}";
        }
        else if (string.Equals(path, "/browse/FEmusic_liked_videos", StringComparison.OrdinalIgnoreCase))
        {
            return "https://music.youtube.com/playlist?list=LM";
        }

        return urlString;
    }

    /// <summary>
    /// CRITICAL INVARIANT: Only strips list, index, start_radio when the URL targets a single video
    /// (v= present or youtu.be/&lt;id&gt;). Never strips list= from /playlist URLs.
    /// </summary>
    public static string StripPlaylistParameter(string urlString)
    {
        if (!Uri.TryCreate(urlString, UriKind.Absolute, out var uri))
            return urlString;

        if (string.IsNullOrEmpty(uri.Query))
            return urlString;

        var host = uri.Host.ToLowerInvariant();
        var queryItems = ParseQueryRaw(uri.Query);

        var hasVideoParam = queryItems.Any(kv =>
            string.Equals(kv.Key, "v", StringComparison.Ordinal) && !string.IsNullOrEmpty(kv.RawValue));
        var isShortLink = host == "youtu.be" && uri.AbsolutePath.Length > 1;

        if (!hasVideoParam && !isShortLink)
            return urlString;

        var filtered = queryItems
            .Where(kv => kv.Key is not ("list" or "index" or "start_radio"))
            .ToList();

        var builder = new UriBuilder(uri)
        {
            Query = filtered.Count == 0
                ? string.Empty
                : string.Join("&", filtered.Select(kv => kv.HasEquals ? $"{kv.RawKey}={kv.RawValue}" : kv.RawKey))
        };

        // Avoid adding default port (:443 or :80) when UriBuilder formats back to string
        if ((builder.Scheme == "https" && builder.Port == 443) || (builder.Scheme == "http" && builder.Port == 80))
            builder.Port = -1;

        return builder.Uri.AbsoluteUri;
    }

    private static List<(string Key, string Value)> ParseQuery(string query)
    {
        var result = new List<(string, string)>();
        if (string.IsNullOrEmpty(query)) return result;

        var trimmed = query.StartsWith('?') ? query[1..] : query;
        foreach (var part in trimmed.Split('&', StringSplitOptions.RemoveEmptyEntries))
        {
            var idx = part.IndexOf('=');
            if (idx >= 0)
            {
                var k = Uri.UnescapeDataString(part[..idx]);
                var v = Uri.UnescapeDataString(part[(idx + 1)..]);
                result.Add((k, v));
            }
            else
            {
                result.Add((Uri.UnescapeDataString(part), string.Empty));
            }
        }
        return result;
    }

    private static List<(string Key, string RawKey, string RawValue, bool HasEquals)> ParseQueryRaw(string query)
    {
        var result = new List<(string, string, string, bool)>();
        if (string.IsNullOrEmpty(query)) return result;

        var trimmed = query.StartsWith('?') ? query[1..] : query;
        foreach (var part in trimmed.Split('&', StringSplitOptions.RemoveEmptyEntries))
        {
            var idx = part.IndexOf('=');
            if (idx >= 0)
            {
                var rawKey = part[..idx];
                var rawVal = part[(idx + 1)..];
                result.Add((Uri.UnescapeDataString(rawKey), rawKey, rawVal, true));
            }
            else
            {
                result.Add((Uri.UnescapeDataString(part), part, string.Empty, false));
            }
        }
        return result;
    }
}
