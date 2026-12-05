import AppKit
import SwiftUI
import MYTDLPCore

public struct QueueView: View {
    @Binding var selectedTab: AppTab

    @EnvironmentObject private var downloadManager: DownloadManager
    @Environment(\.appTheme) private var appTheme
    @State private var expandedLogIDs: Set<UUID> = []

    public init(selectedTab: Binding<AppTab>) {
        self._selectedTab = selectedTab
    }

    public var body: some View {
        VStack(spacing: 16) {
            summaryHeader
                .padding(.horizontal, 22)
                .padding(.top, 20)

            if downloadManager.items.isEmpty {
                Spacer()
                emptyState
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 14) {
                        ForEach(downloadManager.items) { item in
                            queueRowCard(item)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 22)
                }
            }
        }
    }

    private var summaryHeader: some View {
        HStack(spacing: 12) {
            statBlock(title: "ACTIVE", count: downloadManager.activeCount, fill: NeoPalette.cyan)
            statBlock(title: "QUEUED", count: downloadManager.queuedCount, fill: NeoPalette.yellow)
            statBlock(title: "DONE", count: downloadManager.completedCount, fill: NeoPalette.mint)
            statBlock(title: "FAILED", count: downloadManager.failedCount, fill: NeoPalette.coral)

            Spacer()

            if downloadManager.activeCount > 0 || downloadManager.queuedCount > 0 {
                Button("CANCEL ALL") {
                    downloadManager.cancelAll()
                }
                .buttonStyle(NeoButtonStyle(fill: NeoPalette.coral, borderWidth: 2.5, shadowOffset: 3))
            }

            if downloadManager.items.contains(where: { $0.status == .completed || $0.status == .cancelled }) {
                Button("CLEAR FINISHED") {
                    downloadManager.clearCompleted()
                }
                .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2.5, shadowOffset: 3))
            }
        }
    }

    @ViewBuilder
    private func statBlock(title: String, count: Int, fill: Color) -> some View {
        switch appTheme {
        case .neoBrutalist:
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                Text("\(count)")
                    .font(.system(size: 15, weight: .black, design: .monospaced))
            }
            .foregroundStyle(NeoPalette.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .stroke(NeoPalette.ink, lineWidth: 2.5)
            )
            .background(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(NeoPalette.ink)
                    .offset(x: 3, y: 3)
            )
            .padding(.trailing, 3)
            .padding(.bottom, 3)

        case .skeuomorphic:
            let tone = SkeuoPalette.tone(for: fill)
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                Text("\(count)")
                    .font(.system(size: 15, weight: .heavy, design: .monospaced))
            }
            .foregroundStyle(tone.textColor)
            .shadow(
                color: tone.textIsLight ? Color.black.opacity(0.42) : Color.white.opacity(0.75),
                radius: 0,
                x: 0,
                y: tone.textIsLight ? -0.8 : 0.8
            )
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                ZStack {
                    tone.gradient
                    VStack(spacing: 0) {
                        Color.white.opacity(0.32)
                        Color.clear
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(Color.white.opacity(0.55), lineWidth: 1)
                    .padding(1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(tone.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.20), radius: 3, x: 0, y: 1.5)
        }
    }

    private var emptyState: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 28) {
            VStack(spacing: 14) {
                Image(systemName: "tray.fill")
                    .font(.system(size: 36, weight: .black))
                    .foregroundStyle(NeoPalette.ink)
                Text("NO DOWNLOADS IN QUEUE")
                    .font(.system(size: 16, weight: .black))
                    .foregroundStyle(NeoPalette.ink)
                Text("Paste a YouTube or YouTube Music URL in Download, or build a multi-link folder in Batch.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.black.opacity(0.68))
                HStack(spacing: 10) {
                    Button("GO TO DOWNLOAD") {
                        selectedTab = .download
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.yellow, shadowOffset: 4))

                    Button("OPEN BATCH") {
                        selectedTab = .batch
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.cyan, shadowOffset: 4))
                }
            }
        }
    }

    private func queueRowCard(_ item: DownloadItem) -> some View {
        let isLogExpanded = expandedLogIDs.contains(item.id)

        return NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 5, padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 7) {
                            NeoBadge(item.status.label, fill: statusColor(for: item.status))
                            NeoBadge(item.format.displayName, fill: NeoPalette.yellow)
                            if item.format.kind == .video && item.resolution != .best {
                                NeoBadge(item.resolution.shortLabel, fill: NeoPalette.canvas)
                            } else if item.format.supportsBitrate && item.bitrate != .best {
                                NeoBadge(item.bitrate.shortLabel, fill: NeoPalette.canvas)
                            }
                            if item.sourceKind == .youtubeMusic {
                                NeoBadge("YT MUSIC", fill: NeoPalette.magenta)
                            }
                            if let batchFolder = item.batchFolderName {
                                batchFolderBadge(batchFolder)
                            }
                        }

                        Text(item.title)
                            .font(.system(size: 14, weight: .black))
                            .foregroundStyle(NeoPalette.ink)
                            .lineLimit(2)

                        Text(item.destinationFolder.path)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color.black.opacity(0.6))
                            .lineLimit(1)
                    }

                    Spacer()

                    // Action buttons
                    HStack(spacing: 8) {
                        if item.batchFolderName != nil {
                            Button {
                                openFolderInFinder(item.destinationFolder)
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "folder.fill")
                                        .font(.system(size: 10, weight: .black))
                                    Text("FOLDER")
                                }
                            }
                            .buttonStyle(NeoButtonStyle(fill: NeoPalette.lavender, borderWidth: 2, shadowOffset: 2, horizontalPadding: 9, verticalPadding: 6))
                            .help("Open batch folder in Finder")
                        }

                        if item.status == .completed {
                            Button("REVEAL") {
                                revealInFinder(item: item)
                            }
                            .buttonStyle(NeoButtonStyle(fill: NeoPalette.mint, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 6))
                        }

                        if !item.status.isTerminal {
                            Button("CANCEL") {
                                downloadManager.cancel(id: item.id)
                            }
                            .buttonStyle(NeoButtonStyle(fill: NeoPalette.coral, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 6))
                        } else if case .failed = item.status {
                            Button("RETRY") {
                                downloadManager.retry(id: item.id)
                            }
                            .buttonStyle(NeoButtonStyle(fill: NeoPalette.yellow, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 6))
                        } else if item.status == .cancelled {
                            Button("RETRY") {
                                downloadManager.retry(id: item.id)
                            }
                            .buttonStyle(NeoButtonStyle(fill: NeoPalette.yellow, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 6))
                        }

                        Button(isLogExpanded ? "HIDE LOG" : "LOG") {
                            if isLogExpanded {
                                expandedLogIDs.remove(item.id)
                            } else {
                                expandedLogIDs.insert(item.id)
                            }
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.mutedSurface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 9, verticalPadding: 6))

                        if item.status.isTerminal {
                            Button {
                                downloadManager.remove(id: item.id)
                            } label: {
                                Image(systemName: "xmark")
                            }
                            .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 9, verticalPadding: 6))
                        }
                    }
                }

                // Progress + Telemetry
                VStack(alignment: .leading, spacing: 5) {
                    NeoProgressBar(value: item.progress, fill: progressBarColor(for: item.status), height: 16)

                    HStack(spacing: 14) {
                        Text("\(Int((item.progress * 100).rounded()))%")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                        if !item.totalSizeText.isEmpty {
                            Text("SIZE: \(item.totalSizeText)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                        if !item.speedText.isEmpty {
                            Text("SPEED: \(item.speedText)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                        if !item.etaText.isEmpty {
                            Text("ETA: \(item.etaText)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                        Spacer()
                        if case .failed(let reason) = item.status {
                            Text(reason)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(NeoPalette.coral)
                                .lineLimit(1)
                        }
                    }
                }

                if isLogExpanded {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 2) {
                            if item.logLines.isEmpty {
                                Text("No log output yet.")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(Color.black.opacity(0.6))
                            } else {
                                ForEach(Array(item.logLines.enumerated()), id: \.offset) { _, line in
                                    Text(line)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(NeoPalette.ink)
                                        .textSelection(.enabled)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                    }
                    .frame(height: 110)
                    .neoRecessedSurface(cornerRadius: 2)
                }
            }
        }
    }

    private func statusColor(for status: DownloadStatus) -> Color {
        switch status {
        case .queued: return NeoPalette.mutedSurface
        case .fetchingInfo: return NeoPalette.lavender
        case .downloading: return NeoPalette.cyan
        case .converting: return NeoPalette.orange
        case .completed: return NeoPalette.mint
        case .failed: return NeoPalette.coral
        case .cancelled: return NeoPalette.mutedSurface
        }
    }

    private func progressBarColor(for status: DownloadStatus) -> Color {
        switch status {
        case .completed: return NeoPalette.mint
        case .converting: return NeoPalette.orange
        case .failed: return NeoPalette.coral
        default: return NeoPalette.cyan
        }
    }

    @ViewBuilder
    private func batchFolderBadge(_ folderName: String) -> some View {
        switch appTheme {
        case .neoBrutalist:
            HStack(spacing: 4) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 9.5, weight: .black))
                Text(folderName)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .lineLimit(1)
            }
            .foregroundStyle(NeoPalette.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(NeoPalette.lavender)
            .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .stroke(NeoPalette.ink, lineWidth: 2)
            )

        case .skeuomorphic:
            let tone = SkeuoPalette.tone(for: NeoPalette.lavender)
            HStack(spacing: 4) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 9.5, weight: .bold))
                Text(folderName)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .lineLimit(1)
            }
            .foregroundStyle(tone.textColor)
            .shadow(
                color: tone.textIsLight ? Color.black.opacity(0.4) : Color.white.opacity(0.75),
                radius: 0,
                x: 0,
                y: tone.textIsLight ? -0.5 : 0.5
            )
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background {
                ZStack {
                    tone.gradient
                    VStack(spacing: 0) {
                        Color.white.opacity(0.32)
                        Color.clear
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(tone.border.opacity(0.85), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.14), radius: 1.5, x: 0, y: 1)
        }
    }

    private func openFolderInFinder(_ folderURL: URL) {
        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        NSWorkspace.shared.open(folderURL)
    }

    private func revealInFinder(item: DownloadItem) {
        if let path = item.outputFilePath, FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            NSWorkspace.shared.open(item.destinationFolder)
        }
    }
}
