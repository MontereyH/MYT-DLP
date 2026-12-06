using System.Text.Json.Serialization;

namespace MYTDLPCore.Models;

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum MediaKind
{
    Video,
    Audio
}

public static class MediaKindExtensions
{
    public static string DisplayName(this MediaKind kind) => kind switch
    {
        MediaKind.Video => "VIDEO",
        MediaKind.Audio => "AUDIO",
        _ => kind.ToString().ToUpperInvariant()
    };
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum OutputFormat
{
    // Video formats
    Mp4,
    Mkv,
    Webm,
    Mov,
    Avi,

    // Audio formats
    Mp3,
    Wav,
    Flac,
    M4a,
    Opus,
    Ogg
}

public static class OutputFormatExtensions
{
    public static readonly OutputFormat[] VideoFormats =
    [
        OutputFormat.Mp4,
        OutputFormat.Mkv,
        OutputFormat.Webm,
        OutputFormat.Mov,
        OutputFormat.Avi
    ];

    public static readonly OutputFormat[] AudioFormats =
    [
        OutputFormat.Mp3,
        OutputFormat.Wav,
        OutputFormat.Flac,
        OutputFormat.M4a,
        OutputFormat.Opus,
        OutputFormat.Ogg
    ];

    public static readonly OutputFormat[] AllFormats =
    [
        OutputFormat.Mp4, OutputFormat.Mkv, OutputFormat.Webm, OutputFormat.Mov, OutputFormat.Avi,
        OutputFormat.Mp3, OutputFormat.Wav, OutputFormat.Flac, OutputFormat.M4a, OutputFormat.Opus, OutputFormat.Ogg
    ];

    public static MediaKind Kind(this OutputFormat format) => format switch
    {
        OutputFormat.Mp4 or OutputFormat.Mkv or OutputFormat.Webm or OutputFormat.Mov or OutputFormat.Avi => MediaKind.Video,
        _ => MediaKind.Audio
    };

    public static string FileExtension(this OutputFormat format) => format.ToString().ToLowerInvariant();

    public static string DisplayName(this OutputFormat format) => format.ToString().ToUpperInvariant();

    public static bool IsLosslessAudio(this OutputFormat format) =>
        format is OutputFormat.Wav or OutputFormat.Flac;

    public static bool SupportsBitrate(this OutputFormat format) =>
        format.Kind() == MediaKind.Audio && !format.IsLosslessAudio();

    public static bool SupportsThumbnailEmbed(this OutputFormat format) => format switch
    {
        OutputFormat.Mp3 or OutputFormat.M4a or OutputFormat.Flac or OutputFormat.Ogg
            or OutputFormat.Opus or OutputFormat.Mp4 or OutputFormat.Mkv or OutputFormat.Mov => true,
        OutputFormat.Wav or OutputFormat.Avi or OutputFormat.Webm => false,
        _ => false
    };
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum VideoResolution
{
    Best,
    P2160,
    P1440,
    P1080,
    P720,
    P480
}

public static class VideoResolutionExtensions
{
    public static readonly VideoResolution[] AllResolutions =
    [
        VideoResolution.Best,
        VideoResolution.P2160,
        VideoResolution.P1440,
        VideoResolution.P1080,
        VideoResolution.P720,
        VideoResolution.P480
    ];

    public static int? MaxHeight(this VideoResolution resolution) => resolution switch
    {
        VideoResolution.Best => null,
        VideoResolution.P2160 => 2160,
        VideoResolution.P1440 => 1440,
        VideoResolution.P1080 => 1080,
        VideoResolution.P720 => 720,
        VideoResolution.P480 => 480,
        _ => null
    };

    public static string ShortLabel(this VideoResolution resolution) => resolution switch
    {
        VideoResolution.Best => "BEST",
        VideoResolution.P2160 => "4K",
        VideoResolution.P1440 => "1440P",
        VideoResolution.P1080 => "1080P",
        VideoResolution.P720 => "720P",
        VideoResolution.P480 => "480P",
        _ => "BEST"
    };
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum AudioBitrate
{
    Best,
    K320,
    K256,
    K192,
    K128
}

public static class AudioBitrateExtensions
{
    public static readonly AudioBitrate[] AllBitrates =
    [
        AudioBitrate.Best,
        AudioBitrate.K320,
        AudioBitrate.K256,
        AudioBitrate.K192,
        AudioBitrate.K128
    ];

    public static string YtDlpValue(this AudioBitrate bitrate) => bitrate switch
    {
        AudioBitrate.Best => "0",
        AudioBitrate.K320 => "320K",
        AudioBitrate.K256 => "256K",
        AudioBitrate.K192 => "192K",
        AudioBitrate.K128 => "128K",
        _ => "320K"
    };

    public static string ShortLabel(this AudioBitrate bitrate) => bitrate switch
    {
        AudioBitrate.Best => "BEST",
        AudioBitrate.K320 => "320K",
        AudioBitrate.K256 => "256K",
        AudioBitrate.K192 => "192K",
        AudioBitrate.K128 => "128K",
        _ => "320K"
    };
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum BrowserCookieSource
{
    None,
    Firefox,
    Chrome,
    Edge,
    Brave,
    Opera,
    Vivaldi,
    CookiesFile
}

public static class BrowserCookieSourceExtensions
{
    public static readonly BrowserCookieSource[] AllSources =
    [
        BrowserCookieSource.None,
        BrowserCookieSource.Firefox,
        BrowserCookieSource.Chrome,
        BrowserCookieSource.Edge,
        BrowserCookieSource.Brave,
        BrowserCookieSource.Opera,
        BrowserCookieSource.Vivaldi,
        BrowserCookieSource.CookiesFile
    ];

    public static string DisplayName(this BrowserCookieSource source) => source switch
    {
        BrowserCookieSource.None => "None",
        BrowserCookieSource.Firefox => "Firefox",
        BrowserCookieSource.Chrome => "Chrome",
        BrowserCookieSource.Edge => "Edge",
        BrowserCookieSource.Brave => "Brave",
        BrowserCookieSource.Opera => "Opera",
        BrowserCookieSource.Vivaldi => "Vivaldi",
        BrowserCookieSource.CookiesFile => "Cookies File (cookies.txt)",
        _ => "None"
    };

    public static string? YtDlpBrowserArgument(this BrowserCookieSource source) => source switch
    {
        BrowserCookieSource.Firefox => "firefox",
        BrowserCookieSource.Chrome => "chrome",
        BrowserCookieSource.Edge => "edge",
        BrowserCookieSource.Brave => "brave",
        BrowserCookieSource.Opera => "opera",
        BrowserCookieSource.Vivaldi => "vivaldi",
        _ => null
    };

    public static bool IsChromiumOnWindows(this BrowserCookieSource source) => source switch
    {
        BrowserCookieSource.Chrome or BrowserCookieSource.Edge or BrowserCookieSource.Brave
            or BrowserCookieSource.Opera or BrowserCookieSource.Vivaldi => true,
        _ => false
    };
}
