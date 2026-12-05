import Foundation

public enum CommandBuilder {
    public static func inspectionArguments(
        for urls: [String],
        noPlaylist: Bool,
        cookieBrowser: BrowserCookieSource,
        binDirectory: URL,
        denoPath: URL?
    ) -> [String] {
        var args: [String] = [
            "--ignore-errors",
            "--flat-playlist",
            "--dump-json",
            "--no-warnings"
        ]

        if noPlaylist {
            args.append("--no-playlist")
        }

        if let denoPath {
            args += ["--js-runtimes", "deno:\(denoPath.path)"]
        }

        args += ["--ffmpeg-location", binDirectory.path]

        if let cookieArg = cookieBrowser.ytDlpArgument {
            args += ["--cookies-from-browser", cookieArg]
        }

        args += urls
        return args
    }

    public static func downloadArguments(
        url: String,
        format: OutputFormat,
        resolution: VideoResolution,
        bitrate: AudioBitrate,
        destinationFolder: URL,
        embedMetadata: Bool,
        embedThumbnail: Bool,
        cookieBrowser: BrowserCookieSource,
        binDirectory: URL,
        denoPath: URL?
    ) -> [String] {
        var args: [String] = [
            "--newline",
            "--no-playlist",
            "--progress",
            "--progress-template",
            "download:MYTDLP|%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s|%(progress._total_bytes_estimate_str)s",
            "--print",
            "after_move:MYTDLP_FILE|%(filepath)s",
            "--ffmpeg-location",
            binDirectory.path
        ]

        if let denoPath {
            args += ["--js-runtimes", "deno:\(denoPath.path)"]
        }

        if let cookieArg = cookieBrowser.ytDlpArgument {
            args += ["--cookies-from-browser", cookieArg]
        }

        let outputTemplate = destinationFolder
            .appendingPathComponent("%(title).180B [%(id)s].%(ext)s")
            .path
        args += ["-o", outputTemplate]

        switch format.kind {
        case .audio:
            args += [
                "-f", "bestaudio/best",
                "-x",
                "--audio-format", format.fileExtension
            ]
            if format.supportsBitrate {
                args += ["--audio-quality", bitrate.ytDlpValue]
            }

        case .video:
            let heightFilter = resolution.maxHeight.map { "[height<=\($0)]" } ?? ""
            switch format {
            case .mp4:
                let selector = "bestvideo[ext=mp4]\(heightFilter)+bestaudio[ext=m4a]/bestvideo\(heightFilter)+bestaudio/best\(heightFilter)/best"
                args += ["-f", selector, "--merge-output-format", "mp4", "--remux-video", "mp4"]
            case .mkv:
                let selector = "bestvideo\(heightFilter)+bestaudio/best\(heightFilter)/best"
                args += ["-f", selector, "--merge-output-format", "mkv", "--remux-video", "mkv"]
            case .webm:
                let selector = "bestvideo[ext=webm]\(heightFilter)+bestaudio[ext=webm]/bestvideo\(heightFilter)+bestaudio/best\(heightFilter)/best"
                args += ["-f", selector, "--merge-output-format", "webm"]
            case .mov:
                let selector = "bestvideo\(heightFilter)+bestaudio/best\(heightFilter)/best"
                args += ["-f", selector, "--recode-video", "mov"]
            case .avi:
                let selector = "bestvideo\(heightFilter)+bestaudio/best\(heightFilter)/best"
                args += ["-f", selector, "--recode-video", "avi"]
            default:
                break
            }
        }

        if embedMetadata {
            args.append("--embed-metadata")
        }

        if embedThumbnail && format.supportsThumbnailEmbed {
            args += ["--embed-thumbnail", "--convert-thumbnails", "jpg"]
        }

        args.append(url)
        return args
    }

    public static func sanitizeFolderName(_ name: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let parts = name.components(separatedBy: invalid)
        let cleaned = parts
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty {
            return "Playlist"
        }
        return String(cleaned.prefix(80))
    }
}
