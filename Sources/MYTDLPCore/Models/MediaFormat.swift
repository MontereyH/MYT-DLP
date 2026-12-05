import Foundation

public enum MediaKind: String, Codable, CaseIterable, Sendable {
    case video
    case audio

    public var displayName: String {
        switch self {
        case .video: return "VIDEO"
        case .audio: return "AUDIO"
        }
    }
}

public enum OutputFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    // Video formats
    case mp4
    case mkv
    case webm
    case mov
    case avi

    // Audio formats
    case mp3
    case wav
    case flac
    case m4a
    case opus
    case ogg

    public var id: String { rawValue }

    public var kind: MediaKind {
        switch self {
        case .mp4, .mkv, .webm, .mov, .avi:
            return .video
        case .mp3, .wav, .flac, .m4a, .opus, .ogg:
            return .audio
        }
    }

    public var displayName: String {
        rawValue.uppercased()
    }

    public var fileExtension: String {
        rawValue
    }

    public var isLosslessAudio: Bool {
        self == .wav || self == .flac
    }

    public var supportsBitrate: Bool {
        kind == .audio && !isLosslessAudio
    }

    public var supportsThumbnailEmbed: Bool {
        switch self {
        case .mp3, .m4a, .flac, .ogg, .opus, .mp4, .mkv, .mov:
            return true
        case .wav, .avi, .webm:
            return false
        }
    }

    public static var videoFormats: [OutputFormat] {
        [.mp4, .mkv, .webm, .mov, .avi]
    }

    public static var audioFormats: [OutputFormat] {
        [.mp3, .wav, .flac, .m4a, .opus, .ogg]
    }
}

public enum VideoResolution: String, Codable, CaseIterable, Identifiable, Sendable {
    case best
    case p2160
    case p1440
    case p1080
    case p720
    case p480

    public var id: String { rawValue }

    public var maxHeight: Int? {
        switch self {
        case .best: return nil
        case .p2160: return 2160
        case .p1440: return 1440
        case .p1080: return 1080
        case .p720: return 720
        case .p480: return 480
        }
    }

    public var shortLabel: String {
        switch self {
        case .best: return "BEST"
        case .p2160: return "4K"
        case .p1440: return "1440P"
        case .p1080: return "1080P"
        case .p720: return "720P"
        case .p480: return "480P"
        }
    }
}

public enum AudioBitrate: String, Codable, CaseIterable, Identifiable, Sendable {
    case best
    case k320
    case k256
    case k192
    case k128

    public var id: String { rawValue }

    public var ytDlpValue: String {
        switch self {
        case .best: return "0"
        case .k320: return "320K"
        case .k256: return "256K"
        case .k192: return "192K"
        case .k128: return "128K"
        }
    }

    public var shortLabel: String {
        switch self {
        case .best: return "BEST"
        case .k320: return "320K"
        case .k256: return "256K"
        case .k192: return "192K"
        case .k128: return "128K"
        }
    }
}

public enum BrowserCookieSource: String, Codable, CaseIterable, Identifiable, Sendable {
    case none
    case safari
    case chrome
    case firefox
    case brave
    case edge
    case arc

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .none: return "None"
        case .safari: return "Safari"
        case .chrome: return "Chrome"
        case .firefox: return "Firefox"
        case .brave: return "Brave"
        case .edge: return "Edge"
        case .arc: return "Arc"
        }
    }

    public var ytDlpArgument: String? {
        switch self {
        case .none: return nil
        case .safari: return "safari"
        case .chrome: return "chrome"
        case .firefox: return "firefox"
        case .brave: return "brave"
        case .edge: return "edge"
        case .arc: return "arc"
        }
    }
}
