import Testing
@testable import MYTDLPCore

@Suite("Settings Store Tests")
@MainActor
struct SettingsStoreTests {
    @Test("Provides expected defaults for YouTube and YouTube Music")
    func defaultSettings() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { clearIsolatedDefaults(suiteName: suiteName, defaults: defaults) }

        let store = SettingsStore(userDefaults: defaults)
        #expect(store.settings.defaultYouTubeFormat == .mp4)
        #expect(store.settings.defaultYouTubeMusicFormat == .mp3)
        #expect(store.settings.embedMetadata)
        #expect(store.settings.embedThumbnail)
        #expect(store.settings.createPlaylistSubfolder)
        #expect(store.settings.maxConcurrentDownloads == 2)
        #expect(store.settings.theme == .neoBrutalist)
    }

    @Test("Persists changes, theme, and clamps max concurrent downloads")
    func persistenceAndClamping() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { clearIsolatedDefaults(suiteName: suiteName, defaults: defaults) }

        let store = SettingsStore(userDefaults: defaults)
        store.settings.defaultYouTubeFormat = .mkv
        store.settings.defaultYouTubeMusicFormat = .flac
        store.settings.maxConcurrentDownloads = 99
        store.settings.cookieBrowser = .safari
        store.settings.theme = .skeuomorphic

        let reloaded = SettingsStore(userDefaults: defaults)
        #expect(reloaded.settings.defaultYouTubeFormat == .mkv)
        #expect(reloaded.settings.defaultYouTubeMusicFormat == .flac)
        #expect(reloaded.settings.maxConcurrentDownloads == 4)
        #expect(reloaded.settings.cookieBrowser == .safari)
        #expect(reloaded.settings.theme == .skeuomorphic)
    }

    @Test("Decodes legacy settings JSON without theme field and defaults to Neo-Brutalist")
    func decodesLegacySettingsWithoutTheme() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { clearIsolatedDefaults(suiteName: suiteName, defaults: defaults) }

        let legacyJSON = """
        {
          "downloadDirectoryPath": "/tmp/custom-downloads",
          "defaultYouTubeFormat": "webm",
          "defaultYouTubeResolution": "p1080",
          "defaultYouTubeMusicFormat": "opus",
          "defaultYouTubeMusicBitrate": "k256",
          "embedMetadata": false,
          "embedThumbnail": true,
          "createPlaylistSubfolder": false,
          "maxConcurrentDownloads": 3,
          "cookieBrowser": "firefox"
        }
        """
        storeRawSettingsJSON(legacyJSON, in: defaults)

        let reloaded = SettingsStore(userDefaults: defaults)
        #expect(reloaded.settings.downloadDirectoryPath == "/tmp/custom-downloads")
        #expect(reloaded.settings.defaultYouTubeFormat == .webm)
        #expect(reloaded.settings.defaultYouTubeMusicFormat == .opus)
        #expect(reloaded.settings.cookieBrowser == .firefox)
        #expect(reloaded.settings.maxConcurrentDownloads == 3)
        #expect(reloaded.settings.theme == .neoBrutalist)
    }

    @Test("Migrates legacy skeuomorphic theme JSON to Classic macOS and persists Liquid Glass")
    func migratesLegacySkeuomorphicAndPersistsLiquidGlass() {
        let (suiteName, defaults) = makeIsolatedDefaults()
        defer { clearIsolatedDefaults(suiteName: suiteName, defaults: defaults) }

        let legacySkeuoJSON = """
        {
          "theme": "skeuomorphic"
        }
        """
        storeRawSettingsJSON(legacySkeuoJSON, in: defaults)

        let migrated = SettingsStore(userDefaults: defaults)
        #expect(migrated.settings.theme == .classicMacOS)
        #expect(migrated.settings.theme == .skeuomorphic)

        migrated.settings.theme = .liquidGlass
        let reloadedLight = SettingsStore(userDefaults: defaults)
        #expect(reloadedLight.settings.theme == .liquidGlass)

        reloadedLight.settings.theme = .liquidGlassDark
        let reloadedDark = SettingsStore(userDefaults: defaults)
        #expect(reloadedDark.settings.theme == .liquidGlassDark)

        reloadedDark.settings.theme = .macOS9
        let reloadedOS9 = SettingsStore(userDefaults: defaults)
        #expect(reloadedOS9.settings.theme == .macOS9)
        #expect(AppTheme.allCases == [.neoBrutalist, .macOS9, .classicMacOS, .liquidGlass, .liquidGlassDark])
    }
}
