import Foundation

public struct ProcessResult: Sendable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String
}

public enum ProcessError: Error, LocalizedError, Sendable {
    case executableNotFound(String)
    case nonZeroExit(Int32, String)

    public var errorDescription: String? {
        switch self {
        case .executableNotFound(let path):
            return "Executable not found at \(path)"
        case .nonZeroExit(let code, let detail):
            if detail.isEmpty {
                return "Process exited with status \(code)"
            }
            return detail
        }
    }
}

private final class LockedStreamState: @unchecked Sendable {
    private let lock = NSLock()
    private var stdoutBuffer = Data()
    private var stderrBuffer = Data()
    private var stdoutClosed = false
    private var stderrClosed = false
    private var processExited = false
    private var exitStatus: Int32 = 0

    func appendStdout(_ data: Data, continuation: AsyncThrowingStream<String, Error>.Continuation) {
        let lines: [String] = lock.withLock {
            stdoutBuffer.append(data)
            return Self.drainLines(from: &stdoutBuffer)
        }
        for line in lines {
            continuation.yield(line)
        }
    }

    func appendStderr(_ data: Data, continuation: AsyncThrowingStream<String, Error>.Continuation) {
        let lines: [String] = lock.withLock {
            stderrBuffer.append(data)
            return Self.drainLines(from: &stderrBuffer)
        }
        for line in lines {
            continuation.yield(line)
        }
    }

    func markStdoutEOF(continuation: AsyncThrowingStream<String, Error>.Continuation) {
        let (remainder, shouldFinish, status): (String?, Bool, Int32) = lock.withLock {
            stdoutClosed = true
            let rem = Self.flushRemainder(from: &stdoutBuffer)
            let done = stdoutClosed && stderrClosed && processExited
            return (rem, done, exitStatus)
        }
        if let remainder {
            continuation.yield(remainder)
        }
        if shouldFinish {
            Self.finish(continuation: continuation, status: status)
        }
    }

    func markStderrEOF(continuation: AsyncThrowingStream<String, Error>.Continuation) {
        let (remainder, shouldFinish, status): (String?, Bool, Int32) = lock.withLock {
            stderrClosed = true
            let rem = Self.flushRemainder(from: &stderrBuffer)
            let done = stdoutClosed && stderrClosed && processExited
            return (rem, done, exitStatus)
        }
        if let remainder {
            continuation.yield(remainder)
        }
        if shouldFinish {
            Self.finish(continuation: continuation, status: status)
        }
    }

    func markExited(status: Int32, continuation: AsyncThrowingStream<String, Error>.Continuation) {
        let shouldFinish: Bool = lock.withLock {
            processExited = true
            exitStatus = status
            return stdoutClosed && stderrClosed && processExited
        }
        if shouldFinish {
            Self.finish(continuation: continuation, status: status)
        }
    }

    private static func drainLines(from buffer: inout Data) -> [String] {
        var lines: [String] = []
        while let range = buffer.firstRange(of: Data([0x0A])) ?? buffer.firstRange(of: Data([0x0D])) {
            let lineData = buffer.subdata(in: 0..<range.lowerBound)
            buffer.removeSubrange(0..<range.upperBound)
            if let str = String(data: lineData, encoding: .utf8), !str.isEmpty {
                lines.append(str)
            }
        }
        return lines
    }

    private static func flushRemainder(from buffer: inout Data) -> String? {
        guard !buffer.isEmpty else { return nil }
        let data = buffer
        buffer.removeAll()
        guard let str = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !str.isEmpty else {
            return nil
        }
        return str
    }

    private static func finish(continuation: AsyncThrowingStream<String, Error>.Continuation, status: Int32) {
        if status == 0 {
            continuation.finish()
        } else {
            continuation.finish(throwing: ProcessError.nonZeroExit(status, "Exited with code \(status)"))
        }
    }
}

public enum ProcessRunner {
    public static func environment(prependingBinDirectory binDir: URL?) -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        let existingPath = env["PATH"] ?? "/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        if let binDir {
            env["PATH"] = "\(binDir.path):\(existingPath)"
        }
        env["PYTHONUNBUFFERED"] = "1"
        return env
    }

    public static func runCapturingOutput(
        executableURL: URL,
        arguments: [String],
        binDirectory: URL? = nil
    ) async throws -> ProcessResult {
        guard FileManager.default.isExecutableFile(atPath: executableURL.path) else {
            throw ProcessError.executableNotFound(executableURL.path)
        }

        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments
        process.environment = environment(prependingBinDirectory: binDirectory)

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        process.standardInput = FileHandle.nullDevice

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    do {
                        try process.run()
                    } catch {
                        continuation.resume(throwing: error)
                        return
                    }

                    let group = DispatchGroup()
                    let box = CapturedDataBox()

                    group.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        let data = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                        box.setStdout(data)
                        group.leave()
                    }

                    group.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        let data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                        box.setStderr(data)
                        group.leave()
                    }

                    process.waitUntilExit()
                    group.wait()

                    let (outData, errData) = box.read()
                    let result = ProcessResult(
                        exitCode: process.terminationStatus,
                        stdout: String(data: outData, encoding: .utf8) ?? "",
                        stderr: String(data: errData, encoding: .utf8) ?? ""
                    )
                    continuation.resume(returning: result)
                }
            }
        } onCancel: {
            if process.isRunning {
                process.terminate()
            }
        }
    }

    public static func runStreaming(
        executableURL: URL,
        arguments: [String],
        binDirectory: URL? = nil
    ) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            guard FileManager.default.isExecutableFile(atPath: executableURL.path) else {
                continuation.finish(throwing: ProcessError.executableNotFound(executableURL.path))
                return
            }

            let process = Process()
            process.executableURL = executableURL
            process.arguments = arguments
            process.environment = environment(prependingBinDirectory: binDirectory)

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe
            process.standardInput = FileHandle.nullDevice

            let state = LockedStreamState()

            stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    state.markStdoutEOF(continuation: continuation)
                } else {
                    state.appendStdout(data, continuation: continuation)
                }
            }

            stderrPipe.fileHandleForReading.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    state.markStderrEOF(continuation: continuation)
                } else {
                    state.appendStderr(data, continuation: continuation)
                }
            }

            process.terminationHandler = { proc in
                state.markExited(status: proc.terminationStatus, continuation: continuation)
            }

            continuation.onTermination = { _ in
                stdoutPipe.fileHandleForReading.readabilityHandler = nil
                stderrPipe.fileHandleForReading.readabilityHandler = nil
                if process.isRunning {
                    process.terminate()
                }
            }

            do {
                try process.run()
            } catch {
                stdoutPipe.fileHandleForReading.readabilityHandler = nil
                stderrPipe.fileHandleForReading.readabilityHandler = nil
                continuation.finish(throwing: error)
            }
        }
    }
}

private final class CapturedDataBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stdout = Data()
    private var stderr = Data()

    func setStdout(_ data: Data) {
        lock.withLock { stdout = data }
    }

    func setStderr(_ data: Data) {
        lock.withLock { stderr = data }
    }

    func read() -> (Data, Data) {
        lock.withLock { (stdout, stderr) }
    }
}
