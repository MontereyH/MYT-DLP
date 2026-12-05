import Foundation

public enum ProgressEvent: Equatable, Sendable {
    case progress(Double, speed: String, eta: String, size: String)
    case converting(String)
    case outputFile(String)
    case title(String)
    case error(String)
    case log(String)
}

public enum ProgressParser {
    public static func parse(line rawLine: String) -> ProgressEvent {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return .log("") }

        if line.hasPrefix("MYTDLP|") {
            let parts = line.components(separatedBy: "|")
            if parts.count >= 5 {
                let rawPercent = parts[1]
                    .replacingOccurrences(of: "%", with: "")
                    .trimmingCharacters(in: .whitespaces)
                let percentValue = Double(rawPercent) ?? 0
                let normalized = min(max(percentValue / 100.0, 0), 1)
                let speed = cleanMetric(parts[2])
                let eta = cleanMetric(parts[3])
                let size = cleanMetric(parts[4])
                return .progress(normalized, speed: speed, eta: eta, size: size)
            }
        }

        if line.hasPrefix("MYTDLP_FILE|") {
            let path = String(line.dropFirst("MYTDLP_FILE|".count))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !path.isEmpty {
                return .outputFile(path)
            }
        }

        if line.hasPrefix("[ExtractAudio]")
            || line.hasPrefix("[Merger]")
            || line.hasPrefix("[VideoRemuxer]")
            || line.hasPrefix("[VideoConvertor]")
            || line.hasPrefix("[Metadata]")
            || line.hasPrefix("[EmbedThumbnail]") {
            return .converting(line)
        }

        if line.hasPrefix("[download] Destination:") {
            let path = String(line.dropFirst("[download] Destination:".count))
                .trimmingCharacters(in: .whitespaces)
            let fileName = URL(fileURLWithPath: path).lastPathComponent
            if !fileName.isEmpty {
                return .title(stripIDFromFilename(fileName))
            }
        }

        if line.hasPrefix("ERROR:") {
            let message = String(line.dropFirst("ERROR:".count))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return .error(message.isEmpty ? line : message)
        }

        return .log(line)
    }

    private static func cleanMetric(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "NA" || trimmed == "N/A" || trimmed == "~NA" {
            return ""
        }
        return trimmed
    }

    private static func stripIDFromFilename(_ fileName: String) -> String {
        let stem = URL(fileURLWithPath: fileName).deletingPathExtension().lastPathComponent
        if let range = stem.range(of: #" \[[A-Za-z0-9_-]{6,}\]$"#, options: .regularExpression) {
            return String(stem[..<range.lowerBound])
        }
        return stem
    }
}
