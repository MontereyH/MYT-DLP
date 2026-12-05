import Foundation
import Combine

@MainActor
public final class DownloadManager: ObservableObject {
    @Published public var detectedCollection: DetectedCollection?
    @Published public private(set) var isInspecting: Bool = false
    @Published public var inspectionError: String?
    @Published public private(set) var items: [DownloadItem] = []

    private let settingsStore: SettingsStore
    private let dependencyManager: DependencyManager
    private var runningTasks: [UUID: Task<Void, Never>] = [:]
    private var inspectionTask: Task<Void, Never>?

    public init(settingsStore: SettingsStore, dependencyManager: DependencyManager) {
        self.settingsStore = settingsStore
        self.dependencyManager = dependencyManager
    }

    public var activeCount: Int {
        items.filter { $0.status.isActive }.count
    }

    public var queuedCount: Int {
        items.filter { $0.status == .queued }.count
    }

    public var completedCount: Int {
        items.filter { $0.status == .completed }.count
    }

    public var failedCount: Int {
        items.filter {
            if case .failed = $0.status { return true }
            return false
        }.count
    }

    // MARK: - Playlist / Batch Inspection

    public func inspect(rawInput: String, singleVideoOnly: Bool) {
        inspectionTask?.cancel()
        inspectionError = nil
        detectedCollection = nil

        let analysis = URLInspector.analyze(rawInput)
        guard analysis.hasValidURL else {
            inspectionError = "Enter a valid YouTube, YouTube Music, or video URL."
            return
        }

        guard dependencyManager.areCoreDependenciesReady else {
            inspectionError = "Install yt-dlp and ffmpeg in Settings before inspecting playlists."
            return
        }

        let targetURLs: [String] = analysis.items.map { item in
            let normalized = URLInspector.normalizeForYtDlp(item.urlString)
            if singleVideoOnly && item.isVideoInPlaylist {
                return URLInspector.stripPlaylistParameter(from: normalized)
            }
            return normalized
        }

        let passNoPlaylist = singleVideoOnly
            && !analysis.items.contains(where: \.isPurePlaylist)
            && !(analysis.isVideoInPlaylist && !singleVideoOnly)

        let denoPath = FileManager.default.isExecutableFile(atPath: dependencyManager.denoURL.path)
            ? dependencyManager.denoURL
            : nil

        let args = CommandBuilder.inspectionArguments(
            for: targetURLs,
            noPlaylist: passNoPlaylist,
            cookieBrowser: settingsStore.settings.cookieBrowser,
            binDirectory: dependencyManager.binDirectory,
            denoPath: denoPath
        )

        isInspecting = true
        let ytDlpURL = dependencyManager.ytDlpURL
        let binDir = dependencyManager.binDirectory
        let fallbackTitle = analysis.isBatch ? "Batch (\(targetURLs.count) URLs)" : "Playlist"
        let fallbackSource = analysis.primarySourceKind

        inspectionTask = Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await ProcessRunner.runCapturingOutput(
                    executableURL: ytDlpURL,
                    arguments: args,
                    binDirectory: binDir
                )
                guard !Task.isCancelled else { return }
                self.isInspecting = false

                let lines = result.stdout.components(separatedBy: .newlines)
                let collection = PlaylistJSONParser.parse(
                    ndjsonLines: lines,
                    fallbackSourceKind: fallbackSource,
                    fallbackTitle: fallbackTitle
                )

                if collection.items.isEmpty {
                    let errMsg = result.stderr
                        .components(separatedBy: .newlines)
                        .last(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
                    self.inspectionError = errMsg ?? "No videos or tracks were found at that URL."
                } else {
                    self.detectedCollection = collection
                }
            } catch {
                guard !Task.isCancelled else { return }
                self.isInspecting = false
                self.inspectionError = error.localizedDescription
            }
        }
    }

    public func cancelInspection() {
        inspectionTask?.cancel()
        inspectionTask = nil
        isInspecting = false
    }

    public func clearDetectedCollection() {
        cancelInspection()
        detectedCollection = nil
        inspectionError = nil
    }

    public func toggleSelection(itemID: String) {
        guard var collection = detectedCollection,
              let idx = collection.items.firstIndex(where: { $0.id == itemID }) else {
            return
        }
        collection.items[idx].isSelected.toggle()
        detectedCollection = collection
    }

    public func setAllSelected(_ selected: Bool, matchingIds: Set<String>? = nil) {
        guard var collection = detectedCollection else { return }
        for idx in collection.items.indices {
            if let matchingIds, !matchingIds.contains(collection.items[idx].id) {
                continue
            }
            collection.items[idx].isSelected = selected
        }
        detectedCollection = collection
    }

    public func invertSelection(matchingIds: Set<String>? = nil) {
        guard var collection = detectedCollection else { return }
        for idx in collection.items.indices {
            if let matchingIds, !matchingIds.contains(collection.items[idx].id) {
                continue
            }
            collection.items[idx].isSelected.toggle()
        }
        detectedCollection = collection
    }

    // MARK: - Enqueue Downloads

    public func enqueueSingle(
        url: String,
        sourceKind: SourceKind,
        format: OutputFormat,
        resolution: VideoResolution,
        bitrate: AudioBitrate
    ) {
        let normalizedURL = URLInspector.normalizeForYtDlp(url)
        let dest = settingsStore.settings.downloadDirectoryURL
        try? FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)

        let item = DownloadItem(
            url: normalizedURL,
            title: normalizedURL,
            sourceKind: sourceKind,
            format: format,
            resolution: resolution,
            bitrate: bitrate,
            destinationFolder: dest
        )
        items.insert(item, at: 0)
        pumpQueue()
    }

    public func enqueueSelectedFromCollection(
        format: OutputFormat,
        resolution: VideoResolution,
        bitrate: AudioBitrate
    ) -> Int {
        guard let collection = detectedCollection else { return 0 }
        let selected = collection.items.filter(\.isSelected)
        guard !selected.isEmpty else { return 0 }

        var dest = settingsStore.settings.downloadDirectoryURL
        if settingsStore.settings.createPlaylistSubfolder && collection.isPlaylist {
            let safeName = CommandBuilder.sanitizeFolderName(collection.title)
            dest = dest.appendingPathComponent(safeName, isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)

        let newItems = selected.map { video in
            DownloadItem(
                url: video.webpageURL,
                title: video.title,
                sourceKind: video.sourceKind,
                format: format,
                resolution: resolution,
                bitrate: bitrate,
                destinationFolder: dest,
                thumbnailURL: video.thumbnailURL
            )
        }

        // Insert so the first item in the playlist appears near top and starts first
        items.insert(contentsOf: newItems.reversed(), at: 0)
        pumpQueue()
        return newItems.count
    }

    // MARK: - Queue Controls

    public func cancel(id: UUID) {
        runningTasks[id]?.cancel()
        runningTasks[id] = nil
        if let idx = items.firstIndex(where: { $0.id == id }) {
            if !items[idx].status.isTerminal {
                items[idx].status = .cancelled
                items[idx].speedText = ""
                items[idx].etaText = ""
            }
        }
        pumpQueue()
    }

    public func cancelAll() {
        for (id, task) in runningTasks {
            task.cancel()
            runningTasks[id] = nil
        }
        for idx in items.indices where !items[idx].status.isTerminal {
            items[idx].status = .cancelled
            items[idx].speedText = ""
            items[idx].etaText = ""
        }
    }

    public func retry(id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        runningTasks[id]?.cancel()
        runningTasks[id] = nil
        items[idx].status = .queued
        items[idx].progress = 0
        items[idx].speedText = ""
        items[idx].etaText = ""
        items[idx].outputFilePath = nil
        items[idx].appendLog("--- Retrying download ---")
        pumpQueue()
    }

    public func remove(id: UUID) {
        runningTasks[id]?.cancel()
        runningTasks[id] = nil
        items.removeAll { $0.id == id }
        pumpQueue()
    }

    public func clearCompleted() {
        items.removeAll { item in
            switch item.status {
            case .completed, .cancelled:
                return true
            default:
                return false
            }
        }
    }

    // MARK: - Scheduler

    private func pumpQueue() {
        let maxConcurrent = settingsStore.settings.maxConcurrentDownloads
        var active = runningTasks.count
        guard active < maxConcurrent else { return }

        // Start oldest queued item first (end of array)
        let queuedIndices = items.indices.reversed().filter { items[$0].status == .queued }
        for idx in queuedIndices {
            guard active < maxConcurrent else { break }
            let item = items[idx]
            startTask(for: item)
            active += 1
        }
    }

    private func startTask(for item: DownloadItem) {
        let id = item.id
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }

        guard dependencyManager.areCoreDependenciesReady else {
            items[idx].status = .failed("yt-dlp or ffmpeg is not installed. Open Settings to install.")
            return
        }

        items[idx].status = .fetchingInfo
        items[idx].progress = 0

        let settings = settingsStore.settings
        let denoPath = FileManager.default.isExecutableFile(atPath: dependencyManager.denoURL.path)
            ? dependencyManager.denoURL
            : nil

        let args = CommandBuilder.downloadArguments(
            url: item.url,
            format: item.format,
            resolution: item.resolution,
            bitrate: item.bitrate,
            destinationFolder: item.destinationFolder,
            embedMetadata: settings.embedMetadata,
            embedThumbnail: settings.embedThumbnail,
            cookieBrowser: settings.cookieBrowser,
            binDirectory: dependencyManager.binDirectory,
            denoPath: denoPath
        )

        let ytDlpURL = dependencyManager.ytDlpURL
        let binDir = dependencyManager.binDirectory

        let task = Task { [weak self] in
            guard let self else { return }
            var lastErrorLine: String?

            do {
                try FileManager.default.createDirectory(at: item.destinationFolder, withIntermediateDirectories: true)
                let stream = ProcessRunner.runStreaming(
                    executableURL: ytDlpURL,
                    arguments: args,
                    binDirectory: binDir
                )

                for try await rawLine in stream {
                    if Task.isCancelled { break }
                    let event = ProgressParser.parse(line: rawLine)
                    guard let currentIdx = self.items.firstIndex(where: { $0.id == id }) else { break }

                    switch event {
                    case .progress(let pct, let speed, let eta, let size):
                        self.items[currentIdx].status = .downloading
                        self.items[currentIdx].progress = max(self.items[currentIdx].progress, pct)
                        if !speed.isEmpty { self.items[currentIdx].speedText = speed }
                        if !eta.isEmpty { self.items[currentIdx].etaText = eta }
                        if !size.isEmpty { self.items[currentIdx].totalSizeText = size }

                    case .converting(let line):
                        self.items[currentIdx].status = .converting
                        self.items[currentIdx].progress = 1.0
                        self.items[currentIdx].speedText = ""
                        self.items[currentIdx].etaText = ""
                        self.items[currentIdx].appendLog(line)

                    case .outputFile(let path):
                        self.items[currentIdx].outputFilePath = path

                    case .title(let detectedTitle):
                        if self.items[currentIdx].title == self.items[currentIdx].url {
                            self.items[currentIdx].title = detectedTitle
                        }

                    case .error(let msg):
                        lastErrorLine = msg
                        self.items[currentIdx].appendLog("ERROR: \(msg)")

                    case .log(let line):
                        if !line.isEmpty {
                            self.items[currentIdx].appendLog(line)
                        }
                    }
                }

                if let currentIdx = self.items.firstIndex(where: { $0.id == id }) {
                    if Task.isCancelled {
                        self.items[currentIdx].status = .cancelled
                    } else {
                        self.items[currentIdx].status = .completed
                        self.items[currentIdx].progress = 1.0
                        self.items[currentIdx].speedText = ""
                        self.items[currentIdx].etaText = ""
                    }
                }
            } catch {
                if let currentIdx = self.items.firstIndex(where: { $0.id == id }) {
                    if Task.isCancelled {
                        self.items[currentIdx].status = .cancelled
                    } else {
                        let reason = lastErrorLine ?? error.localizedDescription
                        self.items[currentIdx].status = .failed(reason)
                        self.items[currentIdx].appendLog("FAILED: \(reason)")
                    }
                }
            }

            self.runningTasks[id] = nil
            self.pumpQueue()
        }

        runningTasks[id] = task
    }
}
