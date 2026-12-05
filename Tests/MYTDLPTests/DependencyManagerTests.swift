import Testing
@testable import MYTDLPCore

@Suite("Dependency Manager Startup Tests")
@MainActor
struct DependencyManagerTests {
    @Test("Delays missing dependency prompt until both initial check and grace period complete")
    func delaysInstallPromptOnEmptyBinDir() async {
        let binDir = makeTempBinDirectory()
        defer { removeTempDirectory(binDir) }

        let manager = DependencyManager(binDirectory: binDir)
        #expect(!manager.areCoreDependenciesReady)
        #expect(!manager.hasCompletedInitialCheck)
        #expect(!manager.isReadyToPromptInstall)
        #expect(!manager.shouldShowInstallPrompt)

        await manager.refreshStatus()
        #expect(manager.hasCompletedInitialCheck)
        #expect(!manager.isReadyToPromptInstall)
        #expect(!manager.shouldShowInstallPrompt)

        await manager.waitForInstallPromptGracePeriod(delayNanoseconds: 10_000_000)
        #expect(manager.isReadyToPromptInstall)
        #expect(manager.shouldShowInstallPrompt)
    }

    @Test("Detects pre-installed executables immediately without showing install prompt")
    func detectsInstalledExecutablesImmediately() async {
        let binDir = makeTempBinDirectory()
        defer { removeTempDirectory(binDir) }

        createDummyExecutable(named: "yt-dlp", in: binDir, versionOutput: "2025.01.01")
        createDummyExecutable(named: "ffmpeg", in: binDir, versionOutput: "ffmpeg version 7.1")
        createDummyExecutable(named: "ffprobe", in: binDir, versionOutput: "ffprobe version 7.1")

        let manager = DependencyManager(binDirectory: binDir)
        #expect(manager.areCoreDependenciesReady)
        #expect(!manager.shouldShowInstallPrompt)

        await manager.refreshStatus()
        await manager.waitForInstallPromptGracePeriod(delayNanoseconds: 10_000_000)
        #expect(manager.areCoreDependenciesReady)
        #expect(!manager.shouldShowInstallPrompt)
        #expect(manager.info(for: .ytDlp).installedVersion == "2025.01.01")
        #expect(manager.info(for: .ffmpeg).installedVersion == "7.1")
    }
}
