using MYTDLPCore.Models;

namespace MYTDLPCore.Services;

public static class CommandBuilder
{
    private static readonly char[] InvalidFolderChars = ['/', ':', '\\', '?', '%', '*', '|', '"', '<', '>'];

    public static IReadOnlyList<string> InspectionArguments(
        IEnumerable<string> urls,
        bool noPlaylist,
        BrowserCookieSource cookieBrowser,
        string binDirectory,
        string? denoPath,
        string? cookiesFilePath = null)
    {
        var args = new List<string>
        {
            "--ignore-errors",
            "--flat-playlist",
            "--dump-json",
            "--no-warnings"
        };

        if (noPlaylist)
        {
            args.Add("--no-playlist");
        }

        if (!string.IsNullOrWhiteSpace(denoPath))
        {
            args.Add("--js-runtimes");
            args.Add($"deno:{denoPath}");
        }

        args.Add("--ffmpeg-location");
        args.Add(binDirectory);

        AppendCookieArguments(args, cookieBrowser, cookiesFilePath);

        args.AddRange(urls);
        return args;
    }

    public static IReadOnlyList<string> DownloadArguments(
        string url,
        OutputFormat format,
        VideoResolution resolution,
        AudioBitrate bitrate,
        string destinationFolder,
        bool embedMetadata,
        bool embedThumbnail,
        BrowserCookieSource cookieBrowser,
        string binDirectory,
        string? denoPath,
        string? cookiesFilePath = null)
    {
        var args = new List<string>
        {
            "--newline",
            "--no-playlist",
            "--progress",
            "--progress-template",
            "download:MYTDLP|%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s|%(progress._total_bytes_estimate_str)s",
            "--print",
            "after_move:MYTDLP_FILE|%(filepath)s",
            "--ffmpeg-location",
            binDirectory
        };

        if (!string.IsNullOrWhiteSpace(denoPath))
        {
            args.Add("--js-runtimes");
            args.Add($"deno:{denoPath}");
        }

        AppendCookieArguments(args, cookieBrowser, cookiesFilePath);

        var outputTemplate = Path.Combine(destinationFolder, "%(title).180B [%(id)s].%(ext)s");
        args.Add("-o");
        args.Add(outputTemplate);

        if (format.Kind() == MediaKind.Audio)
        {
            args.Add("-f");
            args.Add("bestaudio/best");
            args.Add("-x");
            args.Add("--audio-format");
            args.Add(format.FileExtension());
            if (format.SupportsBitrate())
            {
                args.Add("--audio-quality");
                args.Add(bitrate.YtDlpValue());
            }
        }
        else
        {
            var heightFilter = resolution.MaxHeight() is int h ? $"[height<={h}]" : string.Empty;
            switch (format)
            {
                case OutputFormat.Mp4:
                {
                    var selector = $"bestvideo[ext=mp4]{heightFilter}+bestaudio[ext=m4a]/bestvideo{heightFilter}+bestaudio/best{heightFilter}/best";
                    args.AddRange(["-f", selector, "--merge-output-format", "mp4", "--remux-video", "mp4"]);
                    break;
                }
                case OutputFormat.Mkv:
                {
                    var selector = $"bestvideo{heightFilter}+bestaudio/best{heightFilter}/best";
                    args.AddRange(["-f", selector, "--merge-output-format", "mkv", "--remux-video", "mkv"]);
                    break;
                }
                case OutputFormat.Webm:
                {
                    var selector = $"bestvideo[ext=webm]{heightFilter}+bestaudio[ext=webm]/bestvideo{heightFilter}+bestaudio/best{heightFilter}/best";
                    args.AddRange(["-f", selector, "--merge-output-format", "webm"]);
                    break;
                }
                case OutputFormat.Mov:
                {
                    var selector = $"bestvideo{heightFilter}+bestaudio/best{heightFilter}/best";
                    args.AddRange(["-f", selector, "--recode-video", "mov"]);
                    break;
                }
                case OutputFormat.Avi:
                {
                    var selector = $"bestvideo{heightFilter}+bestaudio/best{heightFilter}/best";
                    args.AddRange(["-f", selector, "--recode-video", "avi"]);
                    break;
                }
            }
        }

        if (embedMetadata)
        {
            args.Add("--embed-metadata");
        }

        if (embedThumbnail && format.SupportsThumbnailEmbed())
        {
            args.Add("--embed-thumbnail");
            args.Add("--convert-thumbnails");
            args.Add("jpg");
        }

        args.Add(url);
        return args;
    }

    public static string SanitizeFolderName(string? name)
    {
        var raw = name ?? string.Empty;
        var chars = raw.Select(c => Array.IndexOf(InvalidFolderChars, c) >= 0 ? '-' : c).ToArray();
        var cleaned = new string(chars).Trim().TrimEnd('.', ' ');
        if (string.IsNullOrEmpty(cleaned))
            return "Playlist";

        return cleaned.Length > 80 ? cleaned[..80].TrimEnd('.', ' ') : cleaned;
    }

    private static void AppendCookieArguments(
        List<string> args,
        BrowserCookieSource cookieBrowser,
        string? cookiesFilePath)
    {
        if (cookieBrowser == BrowserCookieSource.CookiesFile)
        {
            if (!string.IsNullOrWhiteSpace(cookiesFilePath))
            {
                args.Add("--cookies");
                args.Add(cookiesFilePath.Trim());
            }
            return;
        }

        var cookieArg = cookieBrowser.YtDlpBrowserArgument();
        if (!string.IsNullOrEmpty(cookieArg))
        {
            args.Add("--cookies-from-browser");
            args.Add(cookieArg);
        }
    }
}
