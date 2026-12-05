import Foundation

public enum SourceKind: String, Codable, Sendable, Equatable {
    case youtube
    case youtubeMusic
    case other

    public var badgeLabel: String {
        switch self {
        case .youtube: return "YOUTUBE"
        case .youtubeMusic: return "YT MUSIC"
        case .other: return "URL"
        }
    }
}

public struct URLAnalysisItem: Sendable, Equatable {
    public let urlString: String
    public let sourceKind: SourceKind
    public let isPurePlaylist: Bool
    public let isVideoInPlaylist: Bool

    public init(
        urlString: String,
        sourceKind: SourceKind,
        isPurePlaylist: Bool,
        isVideoInPlaylist: Bool
    ) {
        self.urlString = urlString
        self.sourceKind = sourceKind
        self.isPurePlaylist = isPurePlaylist
        self.isVideoInPlaylist = isVideoInPlaylist
    }
}

public struct InputAnalysis: Sendable, Equatable {
    public let urls: [String]
    public let items: [URLAnalysisItem]
    public let primarySourceKind: SourceKind
    public let isBatch: Bool
    public let isPurePlaylist: Bool
    public let isVideoInPlaylist: Bool
    public let hasValidURL: Bool

    public var requiresInspection: Bool {
        isBatch || isPurePlaylist
    }

    public func requiresInspection(singleVideoOnly: Bool) -> Bool {
        if isBatch { return true }
        if isPurePlaylist { return true }
        if isVideoInPlaylist && !singleVideoOnly { return true }
        return false
    }
}

public enum URLInspector {
    public static func analyze(_ rawText: String) -> InputAnalysis {
        let lines = rawText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var validItems: [URLAnalysisItem] = []

        for line in lines {
            guard let components = URLComponents(string: line),
                  let scheme = components.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let host = components.host?.lowercased(),
                  !host.isEmpty else {
                continue
            }

            let source = classifyHost(host)
            let path = components.path.lowercased()
            let queryItems = components.queryItems ?? []

            let hasListParam = queryItems.contains { $0.name == "list" && !($0.value ?? "").isEmpty }
            let hasVideoParam = queryItems.contains { $0.name == "v" && !($0.value ?? "").isEmpty }
            let isShortLink = host == "youtu.be" && path.count > 1

            let isPlaylistPath = path.hasPrefix("/playlist")
                || path.hasPrefix("/browse/")
                || path.hasPrefix("/album/")
                || path.hasSuffix("/videos")
                || path.hasSuffix("/releases")

            let isPurePlaylist = isPlaylistPath || (hasListParam && !hasVideoParam && !isShortLink)
            let isVideoInPlaylist = hasListParam && (hasVideoParam || isShortLink)

            validItems.append(
                URLAnalysisItem(
                    urlString: line,
                    sourceKind: source,
                    isPurePlaylist: isPurePlaylist,
                    isVideoInPlaylist: isVideoInPlaylist
                )
            )
        }

        let primary: SourceKind = {
            guard let first = validItems.first else { return .other }
            if validItems.allSatisfy({ $0.sourceKind == .youtubeMusic }) {
                return .youtubeMusic
            }
            return first.sourceKind
        }()

        let isBatch = validItems.count > 1
        let isPurePlaylist = validItems.count == 1 && (validItems.first?.isPurePlaylist ?? false)
        let isVideoInPlaylist = validItems.count == 1 && (validItems.first?.isVideoInPlaylist ?? false)

        return InputAnalysis(
            urls: validItems.map(\.urlString),
            items: validItems,
            primarySourceKind: primary,
            isBatch: isBatch,
            isPurePlaylist: isPurePlaylist,
            isVideoInPlaylist: isVideoInPlaylist,
            hasValidURL: !validItems.isEmpty
        )
    }

    public static func classifyHost(_ host: String) -> SourceKind {
        let lower = host.lowercased()
        if lower == "music.youtube.com" || lower.hasSuffix(".music.youtube.com") {
            return .youtubeMusic
        }
        if lower == "youtu.be"
            || lower == "youtube.com"
            || lower.hasSuffix(".youtube.com")
            || lower == "youtube-nocookie.com"
            || lower.hasSuffix(".youtube-nocookie.com") {
            return .youtube
        }
        return .other
    }

    public static func normalizeForYtDlp(_ urlString: String) -> String {
        guard let components = URLComponents(string: urlString),
              let host = components.host?.lowercased(),
              host == "music.youtube.com" || host.hasSuffix(".music.youtube.com") else {
            return urlString
        }

        let path = components.path
        if path.hasPrefix("/browse/VL") {
            let listID = String(path.dropFirst("/browse/VL".count))
            if !listID.isEmpty {
                return "https://music.youtube.com/playlist?list=\(listID)"
            }
        } else if path.lowercased() == "/browse/femusic_liked_videos" {
            return "https://music.youtube.com/playlist?list=LM"
        }

        return urlString
    }

    public static func stripPlaylistParameter(from urlString: String) -> String {
        guard var components = URLComponents(string: urlString),
              let host = components.host?.lowercased(),
              let queryItems = components.queryItems else {
            return urlString
        }

        let hasVideoParam = queryItems.contains { $0.name == "v" && !($0.value ?? "").isEmpty }
        let isShortLink = host == "youtu.be" && components.path.count > 1
        guard hasVideoParam || isShortLink else {
            return urlString
        }

        let filtered = queryItems.filter { $0.name != "list" && $0.name != "index" && $0.name != "start_radio" }
        components.queryItems = filtered.isEmpty ? nil : filtered
        return components.string ?? urlString
    }
}
