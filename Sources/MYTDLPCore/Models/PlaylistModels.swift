import Foundation

public struct DetectedVideoItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let index: Int
    public let title: String
    public let uploader: String
    public let durationSeconds: Int?
    public let thumbnailURL: URL?
    public let webpageURL: String
    public let sourceKind: SourceKind
    public var isSelected: Bool

    public init(
        id: String,
        index: Int,
        title: String,
        uploader: String,
        durationSeconds: Int?,
        thumbnailURL: URL?,
        webpageURL: String,
        sourceKind: SourceKind,
        isSelected: Bool = true
    ) {
        self.id = id
        self.index = index
        self.title = title
        self.uploader = uploader
        self.durationSeconds = durationSeconds
        self.thumbnailURL = thumbnailURL
        self.webpageURL = webpageURL
        self.sourceKind = sourceKind
        self.isSelected = isSelected
    }

    public var formattedDuration: String {
        guard let seconds = durationSeconds, seconds >= 0 else { return "--:--" }
        let hours = seconds / 3600
        let mins = (seconds % 3600) / 60
        let secs = seconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, mins, secs)
        }
        return String(format: "%d:%02d", mins, secs)
    }
}

public struct DetectedCollection: Sendable, Equatable {
    public let title: String
    public let isPlaylist: Bool
    public let sourceKind: SourceKind
    public var items: [DetectedVideoItem]

    public init(title: String, isPlaylist: Bool, sourceKind: SourceKind, items: [DetectedVideoItem]) {
        self.title = title
        self.isPlaylist = isPlaylist
        self.sourceKind = sourceKind
        self.items = items
    }

    public var selectedCount: Int {
        items.filter(\.isSelected).count
    }

    public var skippedCount: Int {
        items.count - selectedCount
    }
}

public enum PlaylistJSONParser {
    private struct RawEntry: Decodable {
        struct ThumbnailEntry: Decodable {
            let url: String?
        }

        let id: String?
        let title: String?
        let uploader: String?
        let channel: String?
        let playlist_uploader: String?
        let duration: Double?
        let thumbnail: String?
        let thumbnails: [ThumbnailEntry]?
        let webpage_url: String?
        let url: String?
        let playlist_title: String?
        let playlist: String?
        let playlist_index: Int?
        let ie_key: String?
    }

    public static func parse(
        ndjsonLines: [String],
        fallbackSourceKind: SourceKind,
        fallbackTitle: String
    ) -> DetectedCollection {
        var items: [DetectedVideoItem] = []
        var detectedTitle: String?

        let decoder = JSONDecoder()

        for (offset, rawLine) in ndjsonLines.enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.hasPrefix("{"),
                  let data = trimmed.data(using: .utf8),
                  let entry = try? decoder.decode(RawEntry.self, from: data) else {
                continue
            }

            if detectedTitle == nil {
                if let pt = entry.playlist_title, !pt.isEmpty {
                    detectedTitle = pt
                } else if let p = entry.playlist, !p.isEmpty {
                    detectedTitle = p
                }
            }

            let rawID = entry.id ?? "item-\(offset + 1)"
            let title = (entry.title?.isEmpty == false ? entry.title : nil) ?? "Untitled (\(rawID))"
            let uploader = entry.uploader ?? entry.channel ?? entry.playlist_uploader ?? "Unknown"
            let duration = entry.duration.map { Int($0.rounded()) }

            let thumbStr = entry.thumbnails?.last?.url ?? entry.thumbnail
            let thumbURL = thumbStr.flatMap { URL(string: $0) }

            let resolvedURL: String = {
                if let wp = entry.webpage_url, wp.hasPrefix("http") {
                    return wp
                }
                if let u = entry.url, u.hasPrefix("http") {
                    return u
                }
                let idToUse = entry.url ?? rawID
                if fallbackSourceKind == .youtubeMusic {
                    return "https://music.youtube.com/watch?v=\(idToUse)"
                }
                return "https://www.youtube.com/watch?v=\(idToUse)"
            }()

            let itemSource: SourceKind = {
                if let host = URLComponents(string: resolvedURL)?.host {
                    let classified = URLInspector.classifyHost(host)
                    if classified != .other {
                        return classified
                    }
                }
                return fallbackSourceKind
            }()

            let uniqueID = "\(rawID)-\(offset + 1)"
            items.append(
                DetectedVideoItem(
                    id: uniqueID,
                    index: entry.playlist_index ?? (items.count + 1),
                    title: title,
                    uploader: uploader,
                    durationSeconds: duration,
                    thumbnailURL: thumbURL,
                    webpageURL: resolvedURL,
                    sourceKind: itemSource,
                    isSelected: true
                )
            )
        }

        let isPlaylist = detectedTitle != nil || items.count > 1
        return DetectedCollection(
            title: detectedTitle ?? fallbackTitle,
            isPlaylist: isPlaylist,
            sourceKind: fallbackSourceKind,
            items: items
        )
    }
}
