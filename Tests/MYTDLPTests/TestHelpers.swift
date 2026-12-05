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
