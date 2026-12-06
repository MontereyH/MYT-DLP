import Foundation

public enum DownloadStatus: Equatable, Sendable {
    case queued
    case fetchingInfo
    case downloading
    case converting
    case completed
    case failed(String)
    case cancelled

    public var label: String {
        switch self {
        case .queued: return "QUEUED"
        case .fetchingInfo: return "FETCHING"
        case .downloading: return "DOWNLOADING"
        case .converting: return "CONVERTING"
        case .completed: return "DONE"
        case .failed: return "FAILED"
        case .cancelled: return "CANCELLED"
        }
    }

    public var isTerminal: Bool {
        switch self {
        case .completed, .failed, .cancelled:
            return true
        case .queued, .fetchingInfo, .downloading, .converting:
            return false
        }
    }

    public var isActive: Bool {
        switch self {
        case .fetchingInfo, .downloading, .converting:
            return true
        case .queued, .completed, .failed, .cancelled:
            return false
        }
    }
}

public struct DownloadItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let url: String
    public var title: String
    public let sourceKind: SourceKind
    public let format: OutputFormat
    public let resolution: VideoResolution
    public let bitrate: AudioBitrate
    public let destinationFolder: URL
    public let batchFolderName: String?
    public let thumbnailURL: URL?

    public var status: DownloadStatus
    public var progress: Double
    public var speedText: String
    public var etaText: String
    public var totalSizeText: String
    public var outputFilePath: String?
    public var logLines: [String]
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        url: String,
        title: String,
        sourceKind: SourceKind,
        format: OutputFormat,
        resolution: VideoResolution,
        bitrate: AudioBitrate,
        destinationFolder: URL,
        batchFolderName: String? = nil,
        thumbnailURL: URL? = nil,
        status: DownloadStatus = .queued,
        progress: Double = 0,
        speedText: String = "",
        etaText: String = "",
        totalSizeText: String = "",
        outputFilePath: String? = nil,
        logLines: [String] = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.sourceKind = sourceKind
        self.format = format
        self.resolution = resolution
        self.bitrate = bitrate
        self.destinationFolder = destinationFolder
        self.batchFolderName = batchFolderName
        self.thumbnailURL = thumbnailURL
        self.status = status
        self.progress = progress
        self.speedText = speedText
        self.etaText = etaText
        self.totalSizeText = totalSizeText
        self.outputFilePath = outputFilePath
        self.logLines = logLines
        self.createdAt = createdAt
    }

    public mutating func appendLog(_ line: String) {
        logLines.append(line)
        if logLines.count > 100 {
            logLines.removeFirst(logLines.count - 100)
        }
    }
}
