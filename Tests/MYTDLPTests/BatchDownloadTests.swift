import Testing
@testable import MYTDLPCore

@Suite("Batch Download Tests")
struct BatchDownloadTests {
    @Test("Parses mixed YouTube and YouTube Music URLs with source-specific defaults")
    func parseMixedSourcesWithDefaults() {
        let settings = AppSettings(
            defaultYouTubeFormat: .mkv,
            defaultYouTubeResolution: .p1080,
            defaultYouTubeMusicFormat: .flac,
            defaultYouTubeMusicBitrate: .k256
        )

        let raw = """
        https://www.youtube.com/watch?v=vid001
        https://music.youtube.com/watch?v=song001
        not-a-valid-url
        https://www.youtube.com/watch?v=vid001
        https://music.youtube.com/browse/VLPL_CUSTOM_99
        """

        let result = BatchBuilder.parseEntries(from: raw, settings: settings)

        #expect(result.entries.count == 3)
        #expect(result.duplicateCount == 1)
        #expect(result.invalidLines == ["not-a-valid-url"])

        let ytEntry = result.entries[0]
        #expect(ytEntry.sourceKind == .youtube)
        #expect(ytEntry.format == .mkv)
        #expect(ytEntry.resolution == .p1080)
        #expect(!ytEntry.shouldExpandAsPlaylist)

        let ytmEntry = result.entries[1]
        #expect(ytmEntry.sourceKind == .youtubeMusic)
        #expect(ytmEntry.format == .flac)
        #expect(ytmEntry.bitrate == .k256)
        #expect(!ytmEntry.shouldExpandAsPlaylist)

        let ytmPlaylist = result.entries[2]
        #expect(ytmPlaylist.sourceKind == .youtubeMusic)
        #expect(ytmPlaylist.isPurePlaylist)
        #expect(ytmPlaylist.shouldExpandAsPlaylist)
        #expect(ytmPlaylist.effectiveURL == "https://music.youtube.com/playlist?list=PL_CUSTOM_99")
    }

    @Test("Deduplicates against existing batch entries including normalized YT Music browse URLs")
    func deduplicatesAgainstExistingEntries() {
        let settings = AppSettings()
        let existing: Set<String> = [
            "https://music.youtube.com/playlist?list=PL_ABC",
            "https://www.youtube.com/watch?v=abc123"
        ]

        let raw = """
        https://music.youtube.com/browse/VLPL_ABC
        https://www.youtube.com/watch?v=abc123
        https://youtu.be/newvideo99
        """

        let result = BatchBuilder.parseEntries(from: raw, settings: settings, existingURLs: existing)

        #expect(result.entries.count == 1)
        #expect(result.duplicateCount == 2)
        #expect(result.entries.first?.url == "https://youtu.be/newvideo99")
    }

    @Test("Preserves playlist strip invariant for watch+list entries toggled between video and playlist")
    func watchInPlaylistToggleInvariant() {
        let settings = AppSettings()
        let raw = "https://www.youtube.com/watch?v=abc123&list=PL999&index=3"
        let result = BatchBuilder.parseEntries(from: raw, settings: settings)

        #expect(result.entries.count == 1)
        var entry = result.entries[0]
        #expect(entry.isVideoInPlaylist)
        #expect(!entry.isPurePlaylist)
        #expect(entry.singleVideoOnly)
        #expect(!entry.shouldExpandAsPlaylist)
        #expect(entry.effectiveURL == "https://www.youtube.com/watch?v=abc123")

        entry.singleVideoOnly = false
        #expect(entry.shouldExpandAsPlaylist)
        #expect(entry.effectiveURL == raw)
    }

    @Test("Sanitizes valid batch folder names and rejects blank or traversal names")
    func sanitizeBatchFolderName() {
        #expect(BatchBuilder.sanitizeBatchFolderName("  Road Trip 2026  ") == "Road Trip 2026")
        #expect(BatchBuilder.sanitizeBatchFolderName("Mix: Vol 1/2 *Best*") == "Mix- Vol 1-2 -Best-")
        #expect(BatchBuilder.sanitizeBatchFolderName("") == nil)
        #expect(BatchBuilder.sanitizeBatchFolderName("   \n\t ") == nil)
        #expect(BatchBuilder.sanitizeBatchFolderName(".") == nil)
        #expect(BatchBuilder.sanitizeBatchFolderName("..") == nil)
        #expect(BatchBuilder.sanitizeBatchFolderName("...") == nil)

        let base = makeTestURL("/tmp/mytdlp-base", isDirectory: true)
        let resolved = BatchBuilder.resolveDestinationFolder(baseDirectory: base, folderName: "Lo-Fi Study")
        #expect(resolved?.path == "/tmp/mytdlp-base/Lo-Fi Study")
        #expect(BatchBuilder.resolveDestinationFolder(baseDirectory: base, folderName: "   ") == nil)
    }

    @Test("Enqueues mixed batch entries into a shared user-named folder with per-link formats")
    @MainActor
    func enqueueMixedBatchIntoNamedFolder() async {
        let (suiteName, defaults) = makeIsolatedDefaults()
        let binDir = makeTempBinDirectory()
        let outDir = makeTempOutputDirectory()
        defer {
            clearIsolatedDefaults(suiteName: suiteName, defaults: defaults)
            removeTempDirectory(binDir)
            removeTempDirectory(outDir)
        }

        createMockYtDlpExecutable(in: binDir)
        createDummyExecutable(named: "ffmpeg", in: binDir, versionOutput: "ffmpeg version 7.1")
        createDummyExecutable(named: "ffprobe", in: binDir, versionOutput: "ffprobe version 7.1")

        let settingsStore = SettingsStore(userDefaults: defaults)
        settingsStore.settings.downloadDirectoryPath = outDir.path
        let depManager = DependencyManager(binDirectory: binDir)
        let manager = DownloadManager(settingsStore: settingsStore, dependencyManager: depManager)

        manager.batchFolderName = "Friday Commute"
        let addResult = manager.addBatchURLs(from: """
        https://www.youtube.com/watch?v=videoOne
        https://music.youtube.com/watch?v=trackTwo
        """)
        #expect(addResult.entries.count == 2)

        // Override the first entry's format individually to WEBM 720p
        let firstID = manager.batchEntries[0].id
        manager.updateBatchFormat(id: firstID, format: .webm)
        manager.updateBatchResolution(id: firstID, resolution: .p720)

        let summary = await manager.startBatchDownload()
        #expect(summary != nil)
        #expect(summary?.queuedCount == 2)
        #expect(summary?.failedExpansionURLs.isEmpty == true)
        #expect(summary?.folderName == "Friday Commute")

        let expectedFolder = outDir.appendingPathComponent("Friday Commute", isDirectory: true)
        #expect(summary?.destinationFolder.path == expectedFolder.path)
        #expect(directoryExists(at: expectedFolder))

        // Draft cleared after clean enqueue
        #expect(manager.batchEntries.isEmpty)
        #expect(manager.batchFolderName.isEmpty)

        // Verify per-link formats and shared destination folder on queued items
        #expect(manager.items.count == 2)
        let videoItem = manager.items.first { $0.url.contains("videoOne") }
        let musicItem = manager.items.first { $0.url.contains("trackTwo") }

        #expect(videoItem?.format == .webm)
        #expect(videoItem?.resolution == .p720)
        #expect(videoItem?.destinationFolder.path == expectedFolder.path)
        #expect(videoItem?.batchFolderName == "Friday Commute")

        #expect(musicItem?.format == .mp3)
        #expect(musicItem?.bitrate == .k320)
        #expect(musicItem?.destinationFolder.path == expectedFolder.path)
        #expect(musicItem?.batchFolderName == "Friday Commute")

        manager.cancelAll()
    }

    @Test("Auto-expands playlist links inside a batch into the shared user-named folder")
    @MainActor
    func autoExpandsPlaylistInsideBatch() async {
        let (suiteName, defaults) = makeIsolatedDefaults()
        let binDir = makeTempBinDirectory()
        let outDir = makeTempOutputDirectory()
        defer {
            clearIsolatedDefaults(suiteName: suiteName, defaults: defaults)
            removeTempDirectory(binDir)
            removeTempDirectory(outDir)
        }

        let ndjson = """
        {"id":"p1","title":"Album Track 1","uploader":"Artist A","duration":200,"webpage_url":"https://music.youtube.com/watch?v=p1","playlist_title":"Ignored Original Title","playlist_index":1}
        {"id":"p2","title":"Album Track 2","uploader":"Artist A","duration":215,"webpage_url":"https://music.youtube.com/watch?v=p2","playlist_title":"Ignored Original Title","playlist_index":2}
        """
        createMockYtDlpExecutable(in: binDir, playlistNDJSON: ndjson)
        createDummyExecutable(named: "ffmpeg", in: binDir, versionOutput: "ffmpeg version 7.1")
        createDummyExecutable(named: "ffprobe", in: binDir, versionOutput: "ffprobe version 7.1")

        let settingsStore = SettingsStore(userDefaults: defaults)
        settingsStore.settings.downloadDirectoryPath = outDir.path
        let depManager = DependencyManager(binDirectory: binDir)
        let manager = DownloadManager(settingsStore: settingsStore, dependencyManager: depManager)

        manager.batchFolderName = "My Custom Album Folder"
        manager.addBatchURLs(from: """
        https://www.youtube.com/watch?v=soloVid
        https://music.youtube.com/playlist?list=PL_ALBUM_1
        """)

        let playlistEntryID = manager.batchEntries[1].id
        manager.updateBatchFormat(id: playlistEntryID, format: .flac)

        let summary = await manager.startBatchDownload()
        #expect(summary?.queuedCount == 3)
        #expect(summary?.failedExpansionURLs.isEmpty == true)

        let expectedFolder = outDir.appendingPathComponent("My Custom Album Folder", isDirectory: true)
        #expect(directoryExists(at: expectedFolder))
        #expect(manager.items.count == 3)

        let expandedTracks = manager.items.filter { $0.title.hasPrefix("Album Track") }
        #expect(expandedTracks.count == 2)
        for track in expandedTracks {
            #expect(track.format == .flac)
            #expect(track.destinationFolder.path == expectedFolder.path)
            #expect(track.batchFolderName == "My Custom Album Folder")
        }

        manager.cancelAll()
    }

    @Test("Rejects batch download when folder name is empty")
    @MainActor
    func rejectsEmptyFolderName() async {
        let (suiteName, defaults) = makeIsolatedDefaults()
        let binDir = makeTempBinDirectory()
        defer {
            clearIsolatedDefaults(suiteName: suiteName, defaults: defaults)
            removeTempDirectory(binDir)
        }

        createMockYtDlpExecutable(in: binDir)
        createDummyExecutable(named: "ffmpeg", in: binDir, versionOutput: "ffmpeg version 7.1")
        createDummyExecutable(named: "ffprobe", in: binDir, versionOutput: "ffprobe version 7.1")

        let settingsStore = SettingsStore(userDefaults: defaults)
        let depManager = DependencyManager(binDirectory: binDir)
        let manager = DownloadManager(settingsStore: settingsStore, dependencyManager: depManager)

        manager.batchFolderName = "   "
        manager.addBatchURLs(from: "https://www.youtube.com/watch?v=abc")

        let summary = await manager.startBatchDownload()
        #expect(summary == nil)
        #expect(manager.batchError != nil)
        #expect(manager.items.isEmpty)
        #expect(manager.batchEntries.count == 1)
    }
}
