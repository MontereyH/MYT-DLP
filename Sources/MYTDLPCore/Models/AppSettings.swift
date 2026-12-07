import Foundation
import Combine

public enum AppTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case neoBrutalist
    case macOS9
    case classicMacOS
    case liquidGlass
    case liquidGlassDark

    /// Backward-compatible alias for code and tests referencing `.skeuomorphic`.
    public static let skeuomorphic: AppTheme = .classicMacOS

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .neoBrutalist: return "Neo-Brutalist"
        case .macOS9: return "Mac OS 9 (Platinum)"
        case .classicMacOS: return "Classic macOS (Aqua)"
        case .liquidGlass: return "Liquid Glass (Light)"
        case .liquidGlassDark: return "Liquid Glass (Dark)"
        }
    }

    public var subtitle: String {
        switch self {
        case .neoBrutalist:
            return "High-contrast flat blocks, thick black ink borders, and hard offset shadows"
        case .macOS9:
            return "Late-90s Mac OS 8/9 Platinum chrome, horizontal pinstripe titlebar, double-bordered default buttons, and Susan Kare pixel icon"
        case .classicMacOS:
            return "Pre-Yosemite Mac OS X Aqua chrome, unified metallic toolbars, glossy gel buttons, and striped progress bars"
        case .liquidGlass:
            return "Modern macOS light Liquid Glass with translucent window backdrop, floating glass navigation, and specular rims"
        case .liquidGlassDark:
            return "Modern macOS dark Liquid Glass with smoked translucent window glass, floating glass pills, and luminous accents"
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        switch raw {
        case "neoBrutalist":
            self = .neoBrutalist
        case "macOS9":
            self = .macOS9
        case "classicMacOS", "skeuomorphic":
            self = .classicMacOS
        case "liquidGlass":
            self = .liquidGlass
        case "liquidGlassDark":
            self = .liquidGlassDark
        default:
            self = .neoBrutalist
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var downloadDirectoryPath: String
    public var defaultYouTubeFormat: OutputFormat
    public var defaultYouTubeResolution: VideoResolution
    public var defaultYouTubeMusicFormat: OutputFormat
    public var defaultYouTubeMusicBitrate: AudioBitrate
    public var embedMetadata: Bool
    public var embedThumbnail: Bool
    public var createPlaylistSubfolder: Bool
    public var maxConcurrentDownloads: Int
    public var cookieBrowser: BrowserCookieSource
    public var theme: AppTheme

    public init(
        downloadDirectoryPath: String = AppSettings.defaultDownloadDirectory.path,
        defaultYouTubeFormat: OutputFormat = .mp4,
        defaultYouTubeResolution: VideoResolution = .best,
        defaultYouTubeMusicFormat: OutputFormat = .mp3,
        defaultYouTubeMusicBitrate: AudioBitrate = .k320,
        embedMetadata: Bool = true,
        embedThumbnail: Bool = true,
        createPlaylistSubfolder: Bool = true,
        maxConcurrentDownloads: Int = 2,
        cookieBrowser: BrowserCookieSource = .none,
        theme: AppTheme = .neoBrutalist
    ) {
        self.downloadDirectoryPath = downloadDirectoryPath
        self.defaultYouTubeFormat = defaultYouTubeFormat
        self.defaultYouTubeResolution = defaultYouTubeResolution
        self.defaultYouTubeMusicFormat = defaultYouTubeMusicFormat
        self.defaultYouTubeMusicBitrate = defaultYouTubeMusicBitrate
        self.embedMetadata = embedMetadata
        self.embedThumbnail = embedThumbnail
        self.createPlaylistSubfolder = createPlaylistSubfolder
        self.maxConcurrentDownloads = min(max(maxConcurrentDownloads, 1), 4)
        self.cookieBrowser = cookieBrowser
        self.theme = theme
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        self.downloadDirectoryPath = try container.decodeIfPresent(String.self, forKey: .downloadDirectoryPath) ?? defaults.downloadDirectoryPath
        self.defaultYouTubeFormat = try container.decodeIfPresent(OutputFormat.self, forKey: .defaultYouTubeFormat) ?? defaults.defaultYouTubeFormat
        self.defaultYouTubeResolution = try container.decodeIfPresent(VideoResolution.self, forKey: .defaultYouTubeResolution) ?? defaults.defaultYouTubeResolution
        self.defaultYouTubeMusicFormat = try container.decodeIfPresent(OutputFormat.self, forKey: .defaultYouTubeMusicFormat) ?? defaults.defaultYouTubeMusicFormat
        self.defaultYouTubeMusicBitrate = try container.decodeIfPresent(AudioBitrate.self, forKey: .defaultYouTubeMusicBitrate) ?? defaults.defaultYouTubeMusicBitrate
        self.embedMetadata = try container.decodeIfPresent(Bool.self, forKey: .embedMetadata) ?? defaults.embedMetadata
        self.embedThumbnail = try container.decodeIfPresent(Bool.self, forKey: .embedThumbnail) ?? defaults.embedThumbnail
        self.createPlaylistSubfolder = try container.decodeIfPresent(Bool.self, forKey: .createPlaylistSubfolder) ?? defaults.createPlaylistSubfolder
        let rawMax = try container.decodeIfPresent(Int.self, forKey: .maxConcurrentDownloads) ?? defaults.maxConcurrentDownloads
        self.maxConcurrentDownloads = min(max(rawMax, 1), 4)
        self.cookieBrowser = try container.decodeIfPresent(BrowserCookieSource.self, forKey: .cookieBrowser) ?? defaults.cookieBrowser
        self.theme = try container.decodeIfPresent(AppTheme.self, forKey: .theme) ?? defaults.theme
    }

    public static var defaultDownloadDirectory: URL {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        return downloads.appendingPathComponent("MYT-DLP", isDirectory: true)
    }

    public var downloadDirectoryURL: URL {
        URL(fileURLWithPath: (downloadDirectoryPath as NSString).expandingTildeInPath, isDirectory: true)
    }
}

@MainActor
public final class SettingsStore: ObservableObject {
    private static let storageKey = "com.mytdlp.app.settings.v1"

    private let userDefaults: UserDefaults

    @Published public var settings: AppSettings {
        didSet {
            let clamped = min(max(settings.maxConcurrentDownloads, 1), 4)
            if settings.maxConcurrentDownloads != clamped {
                settings.maxConcurrentDownloads = clamped
                return
            }
            save()
        }
    }

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        if let data = userDefaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }
    }

    public func resetDownloadDirectory() {
        settings.downloadDirectoryPath = AppSettings.defaultDownloadDirectory.path
    }

    public func ensureDownloadDirectoryExists() throws {
        try FileManager.default.createDirectory(
            at: settings.downloadDirectoryURL,
            withIntermediateDirectories: true
        )
    }

    private func save() {
        guard let encoded = try? JSONEncoder().encode(settings) else { return }
        userDefaults.set(encoded, forKey: Self.storageKey)
    }
}
