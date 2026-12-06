import Foundation
import Combine

@MainActor
public final class DownloadManager: ObservableObject {
    @Published public var detectedCollection: DetectedCollection?
    @Published public private(set) var isInspecting: Bool = false
    @Published public var inspectionError: String?
    @Published public private(set) var items: [DownloadItem] = []

    // MARK: - Batch Workspace Draft State
    @Published public var batchFolderName: String = ""
    @Published public var batchCustomParentPath: String? = nil
    @Published public var batchEntries: [BatchEntry] = []
    @Published public private(set) var isExpandingBatch: Bool = false
    @Published public private(set) var batchExpansionProgressText: String = ""
    @Published public var batchError: String? = nil

    private let settingsStore: SettingsStore
    private let dependencyManager: DependencyManager
    private var runningTasks: [UUID: Task<Void, Never>] = [:]
    private var inspectionTask: Task<Void, Never>?
    private var batchExpansionTask: Task<BatchEnqueueSummary?, Never>?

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

    // MARK: - Batch Download Workspace & Enqueueing

    public var batchParentDirectoryURL: URL {
        if let custom = batchCustomParentPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !custom.isEmpty {
            return URL(fileURLWithPath: (custom as NSString).expandingTildeInPath, isDirectory: true)
        }
        return settingsStore.settings.downloadDirectoryURL
    }

    public var sanitizedBatchFolderName: String? {
        BatchBuilder.sanitizeBatchFolderName(batchFolderName)
    }

    public var resolvedBatchDestinationURL: URL? {
        BatchBuilder.resolveDestinationFolder(
            baseDirectory: batchParentDirectoryURL,
            folderName: batchFolderName
        )
    }

    @discardableResult
    public func addBatchURLs(from rawText: String) -> BatchParseResult {
        let existing = Set(batchEntries.map(\.url))
        let result = BatchBuilder.parseEntries(
            from: rawText,
            settings: settingsStore.settings,
            existingURLs: existing
        )
        if !result.entries.isEmpty {
            batchEntries.append(contentsOf: result.entries)
            batchError = nil
        }
        return result
    }

    public func removeBatchEntry(id: UUID) {
        batchEntries.removeAll { $0.id == id }
    }

    public func clearBatchEntries() {
        cancelBatchExpansion()
        batchEntries.removeAll()
        batchError = nil
    }

    public func updateBatchFormat(id: UUID, format: OutputFormat) {
        guard let idx = batchEntries.firstIndex(where: { $0.id == id }) else { return }
        batchEntries[idx].format = format
    }

    public func updateBatchResolution(id: UUID, resolution: VideoResolution) {
        guard let idx = batchEntries.firstIndex(where: { $0.id == id }) else { return }
        batchEntries[idx].resolution = resolution
    }

    public func updateBatchBitrate(id: UUID, bitrate: AudioBitrate) {
        guard let idx = batchEntries.firstIndex(where: { $0.id == id }) else { return }
        batchEntries[idx].bitrate = bitrate
    }

    public func updateBatchSingleVideoOnly(id: UUID, singleVideoOnly: Bool) {
        guard let idx = batchEntries.firstIndex(where: { $0.id == id }) else { return }
        batchEntries[idx].singleVideoOnly = singleVideoOnly
    }

    public func resetBatchFormatsToDefaults() {
        let currentSettings = settingsStore.settings
        for idx in batchEntries.indices {
            batchEntries[idx].resetToDefault(using: currentSettings)
        }
    }

    public func cancelBatchExpansion() {
        batchExpansionTask?.cancel()
        batchExpansionTask = nil
        isExpandingBatch = false
        batchExpansionProgressText = ""
    }

    public func startBatchDownload() async -> BatchEnqueueSummary? {
        let entriesSnapshot = batchEntries
        let folderSnapshot = batchFolderName
        let parentSnapshot = batchParentDirectoryURL

        let summary = await enqueueBatch(
            entries: entriesSnapshot,
            folderName: folderSnapshot,
            parentDirectory: parentSnapshot
        )

        guard let summary else { return nil }

        if summary.failedExpansionURLs.isEmpty {
            if summary.queuedCount > 0 {
                batchEntries.removeAll()
                batchFolderName = ""
            }
        } else {
            let failedSet = Set(summary.failedExpansionURLs)
            batchEntries.removeAll { !failedSet.contains($0.url) }
        }

        return summary
    }

    public func enqueueBatch(
        entries: [BatchEntry],
        folderName: String,
        parentDirectory: URL? = nil
    ) async -> BatchEnqueueSummary? {
        batchExpansionTask?.cancel()
        batchError = nil

        guard let sanitizedName = BatchBuilder.sanitizeBatchFolderName(folderName) else {
            batchError = "Enter a valid folder name before starting the batch download."
            return nil
        }

        guard !entries.isEmpty else {
            batchError = "Add at least one YouTube or YouTube Music link to the batch."
            return nil
        }

        guard dependencyManager.areCoreDependenciesReady else {
            batchError = "Install yt-dlp and ffmpeg in Settings before starting batch downloads."
            return nil
        }

        let baseDir = parentDirectory ?? settingsStore.settings.downloadDirectoryURL
        let dest = baseDir.appendingPathComponent(sanitizedName, isDirectory: true)

        do {
            try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
        } catch {
            batchError = "Could not create folder \"\(sanitizedName)\": \(error.localizedDescription)"
            return nil
        }

        let hasPlaylists = entries.contains(where: \.shouldExpandAsPlaylist)
        if !hasPlaylists {
            let newItems = entries.map { entry in
                DownloadItem(
                    url: entry.effectiveURL,
                    title: entry.effectiveURL,
                    sourceKind: entry.sourceKind,
                    format: entry.format,
                    resolution: entry.resolution,
                    bitrate: entry.bitrate,
                    destinationFolder: dest,
                    batchFolderName: sanitizedName
                )
            }
            items.insert(contentsOf: newItems.reversed(), at: 0)
            pumpQueue()
            return BatchEnqueueSummary(
                queuedCount: newItems.count,
                failedExpansionURLs: [],
                destinationFolder: dest,
                folderName: sanitizedName
            )
        }

        let task = Task<BatchEnqueueSummary?, Never> { [weak self] in
            guard let self else { return nil }
            self.isExpandingBatch = true
            defer {
                self.isExpandingBatch = false
                self.batchExpansionProgressText = ""
                self.batchExpansionTask = nil
            }

            let ytDlpURL = self.dependencyManager.ytDlpURL
            let binDir = self.dependencyManager.binDirectory
            let cookieBrowser = self.settingsStore.settings.cookieBrowser
            let denoPath = FileManager.default.isExecutableFile(atPath: self.dependencyManager.denoURL.path)
                ? self.dependencyManager.denoURL
                : nil

            let totalPlaylists = entries.filter(\.shouldExpandAsPlaylist).count
            var expandedPlaylists = 0
            var totalQueued = 0
            var failedURLs: [String] = []
            var lastFailureMessage: String? = nil

            for entry in entries {
                if Task.isCancelled { break }

                if !entry.shouldExpandAsPlaylist {
                    let singleItem = DownloadItem(
                        url: entry.effectiveURL,
                        title: entry.effectiveURL,
                        sourceKind: entry.sourceKind,
                        format: entry.format,
                        resolution: entry.resolution,
                        bitrate: entry.bitrate,
                        destinationFolder: dest,
                        batchFolderName: sanitizedName
                    )
                    self.items.insert(singleItem, at: 0)
                    totalQueued += 1
                    self.pumpQueue()
                    continue
                }

                expandedPlaylists += 1
                self.batchExpansionProgressText = "Expanding playlist \(expandedPlaylists) of \(totalPlaylists)..."

                let args = CommandBuilder.inspectionArguments(
                    for: [entry.effectiveURL],
                    noPlaylist: false,
                    cookieBrowser: cookieBrowser,
                    binDirectory: binDir,
                    denoPath: denoPath
                )

                do {
                    let result = try await ProcessRunner.runCapturingOutput(
                        executableURL: ytDlpURL,
                        arguments: args,
                        binDirectory: binDir
                    )
                    if Task.isCancelled { break }

                    let lines = result.stdout.components(separatedBy: .newlines)
                    let collection = PlaylistJSONParser.parse(
                        ndjsonLines: lines,
                        fallbackSourceKind: entry.sourceKind,
                        fallbackTitle: sanitizedName
                    )

                    if collection.items.isEmpty {
                        failedURLs.append(entry.url)
                        let errLine = result.stderr
                            .components(separatedBy: .newlines)
                            .last(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
                        lastFailureMessage = errLine ?? "No tracks found in playlist URL."
                    } else {
                        let expandedItems = collection.items.map { video in
                            DownloadItem(
                                url: video.webpageURL,
                                title: video.title,
                                sourceKind: video.sourceKind,
                                format: entry.format,
                                resolution: entry.resolution,
                                bitrate: entry.bitrate,
                                destinationFolder: dest,
                                batchFolderName: sanitizedName,
                                thumbnailURL: video.thumbnailURL
                            )
                        }
                        self.items.insert(contentsOf: expandedItems.reversed(), at: 0)
                        totalQueued += expandedItems.count
                        self.pumpQueue()
                    }
                } catch {
                    if Task.isCancelled { break }
                    failedURLs.append(entry.url)
                    lastFailureMessage = error.localizedDescription
                }
            }

            if !failedURLs.isEmpty {
                let prefix = failedURLs.count == 1
                    ? "1 playlist link could not be expanded"
                    : "\(failedURLs.count) playlist links could not be expanded"
                if let lastFailureMessage {
                    self.batchError = "\(prefix): \(lastFailureMessage)"
                } else {
                    self.batchError = "\(prefix)."
                }
            }

            return BatchEnqueueSummary(
                queuedCount: totalQueued,
                failedExpansionURLs: failedURLs,
                destinationFolder: dest,
                folderName: sanitizedName
            )
        }

        batchExpansionTask = task
        return await task.value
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
