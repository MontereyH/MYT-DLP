import Foundation
import Combine

public enum ManagedToolID: String, CaseIterable, Identifiable, Sendable {
    case ytDlp = "yt-dlp"
    case ffmpeg = "ffmpeg"
    case deno = "deno"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .ytDlp: return "yt-dlp"
        case .ffmpeg: return "ffmpeg + ffprobe"
        case .deno: return "deno (JS Runtime)"
        }
    }

    public var subtitle: String {
        switch self {
        case .ytDlp: return "Core YouTube & YT Music downloader"
        case .ffmpeg: return "Media muxing, conversion & cover art"
        case .deno: return "JavaScript runtime for YouTube extraction"
        }
    }

    public var isRequired: Bool {
        self == .ytDlp || self == .ffmpeg
    }
}

public struct DependencyInfo: Identifiable, Sendable, Equatable {
    public let id: ManagedToolID
    public var isInstalled: Bool
    public var installedVersion: String?
    public var latestVersion: String?
    public var updateAvailable: Bool
    public var isWorking: Bool
    public var progress: Double
    public var statusMessage: String

    public init(
        id: ManagedToolID,
        isInstalled: Bool = false,
        installedVersion: String? = nil,
        latestVersion: String? = nil,
        updateAvailable: Bool = false,
        isWorking: Bool = false,
        progress: Double = 0,
        statusMessage: String = "Not checked"
    ) {
        self.id = id
        self.isInstalled = isInstalled
        self.installedVersion = installedVersion
        self.latestVersion = latestVersion
        self.updateAvailable = updateAvailable
        self.isWorking = isWorking
        self.progress = progress
        self.statusMessage = statusMessage
    }
}

private struct GitHubReleaseResponse: Decodable {
    let tag_name: String
}

private final class FileDownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let onProgress: @Sendable (Double) -> Void
    private let lock = NSLock()
    private var continuation: CheckedContinuation<URL, Error>?

    init(onProgress: @escaping @Sendable (Double) -> Void) {
        self.onProgress = onProgress
    }

    func start(url: URL) async throws -> URL {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 600
        let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)

        return try await withCheckedThrowingContinuation { cont in
            lock.withLock {
                self.continuation = cont
            }
            var request = URLRequest(url: url)
            request.setValue("MYT-DLP/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
            let task = session.downloadTask(with: request)
            task.resume()
        }
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let ratio = min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0), 1)
        onProgress(ratio)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        let tempCopy = FileManager.default.temporaryDirectory
            .appendingPathComponent("mytdlp-dl-\(UUID().uuidString)")
        do {
            try FileManager.default.copyItem(at: location, to: tempCopy)
            resume(with: .success(tempCopy))
        } catch {
            resume(with: .failure(error))
        }
        session.finishTasksAndInvalidate()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            resume(with: .failure(error))
            session.finishTasksAndInvalidate()
        }
    }

    private func resume(with result: Result<URL, Error>) {
        let cont: CheckedContinuation<URL, Error>? = lock.withLock {
            let c = self.continuation
            self.continuation = nil
            return c
        }
        cont?.resume(with: result)
    }
}

@MainActor
public final class DependencyManager: ObservableObject {
    @Published public private(set) var tools: [ManagedToolID: DependencyInfo]
    @Published public private(set) var isBusy: Bool = false
    @Published public private(set) var isCheckingUpdates: Bool = false
    @Published public private(set) var hasCompletedInitialCheck: Bool = false
    @Published public private(set) var isReadyToPromptInstall: Bool = false
    @Published public private(set) var installLogs: [String] = []
    @Published public private(set) var lastError: String?

    public let binDirectory: URL

    public init(binDirectory: URL? = nil) {
        let resolvedBinDirectory: URL
        if let binDirectory {
            resolvedBinDirectory = binDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser
                    .appendingPathComponent("Library/Application Support", isDirectory: true)
            resolvedBinDirectory = appSupport
                .appendingPathComponent("MYT-DLP", isDirectory: true)
                .appendingPathComponent("bin", isDirectory: true)
        }
        self.binDirectory = resolvedBinDirectory

        let fm = FileManager.default
        let hasYtDlp = fm.isExecutableFile(atPath: resolvedBinDirectory.appendingPathComponent("yt-dlp").path)
        let hasFFmpeg = fm.isExecutableFile(atPath: resolvedBinDirectory.appendingPathComponent("ffmpeg").path)
            && fm.isExecutableFile(atPath: resolvedBinDirectory.appendingPathComponent("ffprobe").path)
        let hasDeno = fm.isExecutableFile(atPath: resolvedBinDirectory.appendingPathComponent("deno").path)

        self.tools = [
            .ytDlp: DependencyInfo(
                id: .ytDlp,
                isInstalled: hasYtDlp,
                statusMessage: hasYtDlp ? "Checking version..." : "Checking..."
            ),
            .ffmpeg: DependencyInfo(
                id: .ffmpeg,
                isInstalled: hasFFmpeg,
                statusMessage: hasFFmpeg ? "Checking version..." : "Checking..."
            ),
            .deno: DependencyInfo(
                id: .deno,
                isInstalled: hasDeno,
                statusMessage: hasDeno ? "Checking version..." : "Checking..."
            )
        ]
    }

    public var ytDlpURL: URL { binDirectory.appendingPathComponent("yt-dlp") }
    public var ffmpegURL: URL { binDirectory.appendingPathComponent("ffmpeg") }
    public var ffprobeURL: URL { binDirectory.appendingPathComponent("ffprobe") }
    public var denoURL: URL { binDirectory.appendingPathComponent("deno") }

    public var areCoreDependenciesReady: Bool {
        (tools[.ytDlp]?.isInstalled == true) && (tools[.ffmpeg]?.isInstalled == true)
    }

    public var shouldShowInstallPrompt: Bool {
        hasCompletedInitialCheck && isReadyToPromptInstall && !areCoreDependenciesReady
    }

    public var anyUpdateAvailable: Bool {
        tools.values.contains(where: \.updateAvailable)
    }

    public func waitForInstallPromptGracePeriod(delayNanoseconds: UInt64 = 1_500_000_000) async {
        try? await Task.sleep(nanoseconds: delayNanoseconds)
        isReadyToPromptInstall = true
    }

    public func info(for id: ManagedToolID) -> DependencyInfo {
        tools[id] ?? DependencyInfo(id: id)
    }

    public func refreshStatus() async {
        try? FileManager.default.createDirectory(at: binDirectory, withIntermediateDirectories: true)

        // yt-dlp
        if FileManager.default.isExecutableFile(atPath: ytDlpURL.path) {
            let ver = await readVersion(executable: ytDlpURL, arguments: ["--version"])
            var entry = info(for: .ytDlp)
            entry.isInstalled = true
            entry.installedVersion = ver
            entry.statusMessage = ver.map { "Installed (\($0))" } ?? "Installed"
            if let latest = entry.latestVersion, let ver {
                entry.updateAvailable = normalizeVersion(ver) != normalizeVersion(latest)
            }
            tools[.ytDlp] = entry
        } else {
            var entry = info(for: .ytDlp)
            entry.isInstalled = false
            entry.installedVersion = nil
            entry.updateAvailable = false
            entry.statusMessage = "Not installed"
            tools[.ytDlp] = entry
        }

        // ffmpeg + ffprobe
        let hasFFmpeg = FileManager.default.isExecutableFile(atPath: ffmpegURL.path)
        let hasFFprobe = FileManager.default.isExecutableFile(atPath: ffprobeURL.path)
        if hasFFmpeg && hasFFprobe {
            let ver = await readFFmpegVersion()
            var entry = info(for: .ffmpeg)
            entry.isInstalled = true
            entry.installedVersion = ver
            entry.statusMessage = ver.map { "Installed (\($0))" } ?? "Installed"
            tools[.ffmpeg] = entry
        } else {
            var entry = info(for: .ffmpeg)
            entry.isInstalled = false
            entry.installedVersion = nil
            entry.updateAvailable = false
            entry.statusMessage = hasFFmpeg ? "Missing ffprobe" : "Not installed"
            tools[.ffmpeg] = entry
        }

        // deno
        if FileManager.default.isExecutableFile(atPath: denoURL.path) {
            let ver = await readDenoVersion()
            var entry = info(for: .deno)
            entry.isInstalled = true
            entry.installedVersion = ver
            entry.statusMessage = ver.map { "Installed (\($0))" } ?? "Installed"
            if let latest = entry.latestVersion, let ver {
                entry.updateAvailable = normalizeVersion(ver) != normalizeVersion(latest)
            }
            tools[.deno] = entry
        } else {
            var entry = info(for: .deno)
            entry.isInstalled = false
            entry.installedVersion = nil
            entry.updateAvailable = false
            entry.statusMessage = "Not installed (recommended)"
            tools[.deno] = entry
        }

        hasCompletedInitialCheck = true
    }

    public func checkLatestVersions() async {
        isCheckingUpdates = true
        defer { isCheckingUpdates = false }

        if let ytLatest = await fetchLatestGitHubTag(repo: "yt-dlp/yt-dlp") {
            var entry = info(for: .ytDlp)
            entry.latestVersion = ytLatest
            if let current = entry.installedVersion {
                entry.updateAvailable = normalizeVersion(current) != normalizeVersion(ytLatest)
            }
            tools[.ytDlp] = entry
        }

        if let denoLatest = await fetchLatestGitHubTag(repo: "denoland/deno") {
            var entry = info(for: .deno)
            entry.latestVersion = denoLatest
            if let current = entry.installedVersion {
                entry.updateAvailable = normalizeVersion(current) != normalizeVersion(denoLatest)
            }
            tools[.deno] = entry
        }
    }

    public func installOrUpdateAll() async {
        guard !isBusy else { return }
        isBusy = true
        lastError = nil
        appendLog("Starting full dependency install/update...")
        defer { isBusy = false }

        await performInstallYtDlp()
        await performInstallFFmpeg()
        await performInstallDeno()
        await refreshStatus()
        await checkLatestVersions()
        appendLog("All dependency tasks finished.")
    }

    public func installOrUpdate(_ id: ManagedToolID) async {
        guard !isBusy else { return }
        isBusy = true
        lastError = nil
        defer { isBusy = false }

        switch id {
        case .ytDlp:
            await performInstallYtDlp()
        case .ffmpeg:
            await performInstallFFmpeg()
        case .deno:
            await performInstallDeno()
        }
        await refreshStatus()
        await checkLatestVersions()
    }

    public func clearLogs() {
        installLogs.removeAll()
    }

    // MARK: - Individual Installers

    private func performInstallYtDlp() async {
        setToolWorking(.ytDlp, progress: 0, message: "Downloading yt-dlp_macos...")
        appendLog("Downloading yt-dlp from GitHub Releases...")

        do {
            try FileManager.default.createDirectory(at: binDirectory, withIntermediateDirectories: true)
            let url = URL(string: "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos")!
            let downloadedFile = try await downloadFile(from: url, for: .ytDlp)
            defer { try? FileManager.default.removeItem(at: downloadedFile) }

            setToolWorking(.ytDlp, progress: 0.92, message: "Installing yt-dlp...")
            try installBinary(from: downloadedFile, to: ytDlpURL)
            appendLog("Installed yt-dlp to \(ytDlpURL.path)")
            finishToolWorking(.ytDlp, message: "Installed")
        } catch {
            let msg = "yt-dlp install failed: \(error.localizedDescription)"
            lastError = msg
            appendLog("ERROR: \(msg)")
            finishToolWorking(.ytDlp, message: "Install failed")
        }
    }

    private func performInstallFFmpeg() async {
        setToolWorking(.ffmpeg, progress: 0, message: "Downloading static ffmpeg...")
        let arch = Self.isAppleSilicon ? "arm64" : "amd64"
        appendLog("Downloading static ffmpeg & ffprobe (\(arch)) from ffmpeg.martin-riedl.de...")

        do {
            try FileManager.default.createDirectory(at: binDirectory, withIntermediateDirectories: true)

            let ffmpegZipURL = URL(string: "https://ffmpeg.martin-riedl.de/redirect/latest/macos/\(arch)/release/ffmpeg.zip")!
            let ffprobeZipURL = URL(string: "https://ffmpeg.martin-riedl.de/redirect/latest/macos/\(arch)/release/ffprobe.zip")!

            let ffmpegZip = try await downloadFile(from: ffmpegZipURL, for: .ffmpeg, scale: 0.45, offset: 0.0)
            defer { try? FileManager.default.removeItem(at: ffmpegZip) }
            try await extractAndInstallBinary(zipURL: ffmpegZip, binaryName: "ffmpeg", destination: ffmpegURL)
            appendLog("Installed ffmpeg to \(ffmpegURL.path)")

            setToolWorking(.ffmpeg, progress: 0.5, message: "Downloading static ffprobe...")
            let ffprobeZip = try await downloadFile(from: ffprobeZipURL, for: .ffmpeg, scale: 0.45, offset: 0.5)
            defer { try? FileManager.default.removeItem(at: ffprobeZip) }
            try await extractAndInstallBinary(zipURL: ffprobeZip, binaryName: "ffprobe", destination: ffprobeURL)
            appendLog("Installed ffprobe to \(ffprobeURL.path)")

            finishToolWorking(.ffmpeg, message: "Installed")
        } catch {
            let msg = "ffmpeg install failed: \(error.localizedDescription)"
            lastError = msg
            appendLog("ERROR: \(msg)")
            finishToolWorking(.ffmpeg, message: "Install failed")
        }
    }

    private func performInstallDeno() async {
        setToolWorking(.deno, progress: 0, message: "Downloading deno runtime...")
        let arch = Self.isAppleSilicon ? "aarch64" : "x86_64"
        appendLog("Downloading deno (\(arch)) from GitHub Releases...")

        do {
            try FileManager.default.createDirectory(at: binDirectory, withIntermediateDirectories: true)
            let url = URL(string: "https://github.com/denoland/deno/releases/latest/download/deno-\(arch)-apple-darwin.zip")!
            let zipFile = try await downloadFile(from: url, for: .deno, scale: 0.85, offset: 0.0)
            defer { try? FileManager.default.removeItem(at: zipFile) }

            setToolWorking(.deno, progress: 0.9, message: "Extracting deno...")
            try await extractAndInstallBinary(zipURL: zipFile, binaryName: "deno", destination: denoURL)
            appendLog("Installed deno to \(denoURL.path)")
            finishToolWorking(.deno, message: "Installed")
        } catch {
            let msg = "deno install failed: \(error.localizedDescription)"
            lastError = msg
            appendLog("ERROR: \(msg)")
            finishToolWorking(.deno, message: "Install failed")
        }
    }

    // MARK: - Helpers

    private func downloadFile(
        from url: URL,
        for tool: ManagedToolID,
        scale: Double = 0.9,
        offset: Double = 0.0
    ) async throws -> URL {
        let helper = FileDownloadDelegate { [weak self] ratio in
            Task { @MainActor in
                guard let self else { return }
                var entry = self.info(for: tool)
                if entry.isWorking {
                    entry.progress = min(offset + ratio * scale, 0.98)
                    self.tools[tool] = entry
                }
            }
        }
        return try await helper.start(url: url)
    }

    private func extractAndInstallBinary(zipURL: URL, binaryName: String, destination: URL) async throws {
        let extractDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("mytdlp-extract-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: extractDir) }

        let unzipResult = try await ProcessRunner.runCapturingOutput(
            executableURL: URL(fileURLWithPath: "/usr/bin/unzip"),
            arguments: ["-o", "-q", zipURL.path, "-d", extractDir.path]
        )
        guard unzipResult.exitCode == 0 else {
            throw ProcessError.nonZeroExit(unzipResult.exitCode, unzipResult.stderr)
        }

        guard let foundBinary = findFile(named: binaryName, inside: extractDir) else {
            throw NSError(
                domain: "MYTDLP.DependencyManager",
                code: 404,
                userInfo: [NSLocalizedDescriptionKey: "Extracted archive did not contain \(binaryName)"]
            )
        }

        try installBinary(from: foundBinary, to: destination)
    }

    private func installBinary(from source: URL, to destination: URL) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        try fm.moveItem(at: source, to: destination)
        try fm.setAttributes([.posixPermissions: NSNumber(value: 0o755)], ofItemAtPath: destination.path)

        // Strip macOS quarantine attribute synchronously if present
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
        proc.arguments = ["-dr", "com.apple.quarantine", destination.path]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()
        proc.waitUntilExit()
    }

    private func findFile(named name: String, inside root: URL) -> URL? {
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.isRegularFileKey]
        ) else {
            return nil
        }
        for case let fileURL as URL in enumerator {
            if fileURL.lastPathComponent == name {
                return fileURL
            }
        }
        return nil
    }

    private func readVersion(executable: URL, arguments: [String]) async -> String? {
        guard let res = try? await ProcessRunner.runCapturingOutput(
            executableURL: executable,
            arguments: arguments,
            binDirectory: binDirectory
        ), res.exitCode == 0 else {
            return nil
        }
        return res.stdout
            .components(separatedBy: .newlines)
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func readFFmpegVersion() async -> String? {
        guard let line = await readVersion(executable: ffmpegURL, arguments: ["-version"]) else {
            return nil
        }
        // e.g. "ffmpeg version 7.1 Copyright ..."
        let parts = line.split(separator: " ")
        if parts.count >= 3 && parts[0] == "ffmpeg" && parts[1] == "version" {
            return String(parts[2])
        }
        return line
    }

    private func readDenoVersion() async -> String? {
        guard let line = await readVersion(executable: denoURL, arguments: ["--version"]) else {
            return nil
        }
        // e.g. "deno 2.x.x (release, ...)"
        let parts = line.split(separator: " ")
        if parts.count >= 2 && parts[0] == "deno" {
            return String(parts[1])
        }
        return line
    }

    private func fetchLatestGitHubTag(repo: String) async -> String? {
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else {
            return nil
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("MYT-DLP/1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(GitHubReleaseResponse.self, from: data) else {
            return nil
        }
        return decoded.tag_name
    }

    private func normalizeVersion(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("v") || trimmed.hasPrefix("V") {
            return String(trimmed.dropFirst())
        }
        return trimmed
    }

    private func setToolWorking(_ id: ManagedToolID, progress: Double, message: String) {
        var entry = info(for: id)
        entry.isWorking = true
        entry.progress = progress
        entry.statusMessage = message
        tools[id] = entry
    }

    private func finishToolWorking(_ id: ManagedToolID, message: String) {
        var entry = info(for: id)
        entry.isWorking = false
        entry.progress = 1.0
        entry.statusMessage = message
        tools[id] = entry
    }

    private func appendLog(_ message: String) {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let stamp = formatter.string(from: Date())
        installLogs.append("[\(stamp)] \(message)")
        if installLogs.count > 120 {
            installLogs.removeFirst(installLogs.count - 120)
        }
    }

    private static var isAppleSilicon: Bool {
        #if arch(arm64)
        return true
        #else
        return false
        #endif
    }
}
