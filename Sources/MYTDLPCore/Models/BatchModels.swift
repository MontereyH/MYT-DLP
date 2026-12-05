import Foundation

public struct BatchEntry: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let url: String
    public let sourceKind: SourceKind
    public let isPurePlaylist: Bool
    public let isVideoInPlaylist: Bool
    public var singleVideoOnly: Bool
    public var format: OutputFormat
    public var resolution: VideoResolution
    public var bitrate: AudioBitrate

    public init(
        id: UUID = UUID(),
        url: String,
        sourceKind: SourceKind,
        isPurePlaylist: Bool,
        isVideoInPlaylist: Bool,
        singleVideoOnly: Bool = true,
        format: OutputFormat,
        resolution: VideoResolution,
        bitrate: AudioBitrate
    ) {
        self.id = id
        self.url = url
        self.sourceKind = sourceKind
        self.isPurePlaylist = isPurePlaylist
        self.isVideoInPlaylist = isVideoInPlaylist
        self.singleVideoOnly = singleVideoOnly
        self.format = format
        self.resolution = resolution
        self.bitrate = bitrate
    }

    public var shouldExpandAsPlaylist: Bool {
        isPurePlaylist || (isVideoInPlaylist && !singleVideoOnly)
    }

    public var effectiveURL: String {
        let normalized = URLInspector.normalizeForYtDlp(url)
        if isVideoInPlaylist && singleVideoOnly {
            return URLInspector.stripPlaylistParameter(from: normalized)
        }
        return normalized
    }

    public mutating func applyFormat(_ newFormat: OutputFormat) {
        self.format = newFormat
    }

    public mutating func resetToDefault(using settings: AppSettings) {
        let defaults = BatchBuilder.defaultFormatConfig(for: sourceKind, settings: settings)
        self.format = defaults.format
        self.resolution = defaults.resolution
        self.bitrate = defaults.bitrate
    }
}

public struct BatchParseResult: Sendable, Equatable {
    public let entries: [BatchEntry]
    public let duplicateCount: Int
    public let invalidLines: [String]

    public init(entries: [BatchEntry], duplicateCount: Int, invalidLines: [String]) {
        self.entries = entries
        self.duplicateCount = duplicateCount
        self.invalidLines = invalidLines
    }
}

public struct BatchEnqueueSummary: Sendable, Equatable {
    public let queuedCount: Int
    public let failedExpansionURLs: [String]
    public let destinationFolder: URL
    public let folderName: String

    public init(
        queuedCount: Int,
        failedExpansionURLs: [String],
        destinationFolder: URL,
        folderName: String
    ) {
        self.queuedCount = queuedCount
        self.failedExpansionURLs = failedExpansionURLs
        self.destinationFolder = destinationFolder
        self.folderName = folderName
    }
}

public enum BatchBuilder {
    public static func defaultFormatConfig(
        for sourceKind: SourceKind,
        settings: AppSettings
    ) -> (format: OutputFormat, resolution: VideoResolution, bitrate: AudioBitrate) {
        switch sourceKind {
        case .youtubeMusic:
            return (
                format: settings.defaultYouTubeMusicFormat,
                resolution: settings.defaultYouTubeResolution,
                bitrate: settings.defaultYouTubeMusicBitrate
            )
        case .youtube, .other:
            return (
                format: settings.defaultYouTubeFormat,
                resolution: settings.defaultYouTubeResolution,
                bitrate: settings.defaultYouTubeMusicBitrate
            )
        }
    }

    public static func parseEntries(
        from rawText: String,
        settings: AppSettings,
        existingURLs: Set<String> = []
    ) -> BatchParseResult {
        let nonEmptyLines = rawText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var seenNormalized = Set(existingURLs.map { URLInspector.normalizeForYtDlp($0) })
        var entries: [BatchEntry] = []
        var duplicateCount = 0
        var invalidLines: [String] = []

        for line in nonEmptyLines {
            let analysis = URLInspector.analyze(line)
            guard let item = analysis.items.first else {
                invalidLines.append(line)
                continue
            }

            let normalizedKey = URLInspector.normalizeForYtDlp(item.urlString)
            if seenNormalized.contains(normalizedKey) {
                duplicateCount += 1
                continue
            }
            seenNormalized.insert(normalizedKey)

            let defaults = defaultFormatConfig(for: item.sourceKind, settings: settings)
            entries.append(
                BatchEntry(
                    url: item.urlString,
                    sourceKind: item.sourceKind,
                    isPurePlaylist: item.isPurePlaylist,
                    isVideoInPlaylist: item.isVideoInPlaylist,
                    singleVideoOnly: true,
                    format: defaults.format,
                    resolution: defaults.resolution,
                    bitrate: defaults.bitrate
                )
            )
        }

        return BatchParseResult(
            entries: entries,
            duplicateCount: duplicateCount,
            invalidLines: invalidLines
        )
    }

    public static func sanitizeBatchFolderName(_ rawName: String) -> String? {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let replaced = trimmed
            .components(separatedBy: invalid)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Reject names that collapse to empty or dot-only traversal segments
        let strippedDots = replaced.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard !replaced.isEmpty, !strippedDots.isEmpty else {
            return nil
        }

        return String(replaced.prefix(80))
    }

    public static func resolveDestinationFolder(
        baseDirectory: URL,
        folderName: String
    ) -> URL? {
        guard let sanitized = sanitizeBatchFolderName(folderName) else {
            return nil
        }
        return baseDirectory.appendingPathComponent(sanitized, isDirectory: true)
    }
}
