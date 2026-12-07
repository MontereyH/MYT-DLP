import Foundation

func makeTestURL(_ path: String, isDirectory: Bool = false) -> URL {
    URL(fileURLWithPath: path, isDirectory: isDirectory)
}

func makeTempBinDirectory() -> URL {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("mytdlp-test-bin-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

func removeTempDirectory(_ dir: URL) {
    try? FileManager.default.removeItem(at: dir)
}

func createDummyExecutable(named name: String, in directory: URL, versionOutput: String = "1.0.0") {
    let fileURL = directory.appendingPathComponent(name)
    let script = "#!/bin/sh\necho \"\(versionOutput)\"\n"
    try? script.write(to: fileURL, atomically: true, encoding: .utf8)
    try? FileManager.default.setAttributes([.posixPermissions: NSNumber(value: 0o755)], ofItemAtPath: fileURL.path)
}

func makeIsolatedDefaults() -> (suiteName: String, defaults: UserDefaults) {
    let suiteName = "com.mytdlp.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    return (suiteName, defaults)
}

func clearIsolatedDefaults(suiteName: String, defaults: UserDefaults) {
    defaults.removePersistentDomain(forName: suiteName)
}

func storeRawSettingsJSON(_ json: String, in defaults: UserDefaults) {
    defaults.set(Data(json.utf8), forKey: "com.mytdlp.app.settings.v1")
}

func directoryExists(at url: URL) -> Bool {
    var isDir: ObjCBool = false
    return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
}

func makeTempOutputDirectory() -> URL {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("mytdlp-test-out-\(UUID().uuidString)", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

func createMockYtDlpExecutable(in directory: URL, playlistNDJSON: String = "") {
    let fileURL = directory.appendingPathComponent("yt-dlp")
    let payloadURL = directory.appendingPathComponent("playlist-fixture.ndjson")
    try? playlistNDJSON.write(to: payloadURL, atomically: true, encoding: .utf8)

    let script = """
    #!/bin/sh
    for arg in "$@"; do
        if [ "$arg" = "--dump-json" ]; then
            cat "\(payloadURL.path)"
            exit 0
        fi
    done
    exit 0
    """
    try? script.write(to: fileURL, atomically: true, encoding: .utf8)
    try? FileManager.default.setAttributes([.posixPermissions: NSNumber(value: 0o755)], ofItemAtPath: fileURL.path)
}
