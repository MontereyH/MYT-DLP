import AppKit
import SwiftUI
import MYTDLPCore

public struct BatchWorkspaceView: View {
    @Binding var selectedTab: AppTab

    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var dependencyManager: DependencyManager
    @EnvironmentObject private var downloadManager: DownloadManager
    @Environment(\.appTheme) private var appTheme

    @State private var quickAddInput: String = ""
    @State private var addFeedbackText: String? = nil
    @State private var addFeedbackColor: Color = NeoPalette.mint
    @State private var partialQueueBanner: String? = nil

    public init(selectedTab: Binding<AppTab>) {
        self._selectedTab = selectedTab
    }

    private var canStartBatch: Bool {
        downloadManager.sanitizedBatchFolderName != nil
            && !downloadManager.batchEntries.isEmpty
            && dependencyManager.areCoreDependenciesReady
            && !downloadManager.isExpandingBatch
    }

    private var folderAlreadyExists: Bool {
        guard let dest = downloadManager.resolvedBatchDestinationURL else { return false }
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: dest.path, isDirectory: &isDir) && isDir.boolValue
    }

    private var wasFolderNameSanitized: Bool {
        let rawTrimmed = downloadManager.batchFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !rawTrimmed.isEmpty, let sanitized = downloadManager.sanitizedBatchFolderName else {
            return false
        }
        return rawTrimmed != sanitized
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if dependencyManager.shouldShowInstallPrompt {
                    missingDependencyBanner
                }

                folderDestinationCard
                quickAddCard
                batchEntriesCard

                if let active = downloadManager.items.first(where: { $0.status.isActive || $0.status == .queued }) {
                    activeStripCard(item: active)
                }
            }
            .padding(22)
        }
    }

    // MARK: - Missing Dependency Banner

    private var missingDependencyBanner: some View {
        NeoCard(background: NeoPalette.coral, borderWidth: 3, shadowOffset: 5, padding: 14) {
            HStack(spacing: 14) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(NeoPalette.ink)

                VStack(alignment: .leading, spacing: 3) {
                    Text("REQUIRED TOOLS NOT INSTALLED")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(NeoPalette.ink)
                    Text("Install yt-dlp and ffmpeg (plus deno) directly into MYT-DLP with one click.")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(NeoPalette.ink)
                }

                Spacer()

                if dependencyManager.isBusy {
                    NeoBadge("INSTALLING...", fill: NeoPalette.yellow)
                } else {
                    Button("INSTALL NOW") {
                        Task {
                            await dependencyManager.installOrUpdateAll()
                        }
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.yellow, shadowOffset: 3))

                    Button("SETTINGS") {
                        selectedTab = .settings
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, shadowOffset: 3))
                }
            }
        }
    }

    // MARK: - 1. Batch Folder Destination Card

    private var folderDestinationCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    NeoSectionHeader("1. NAME YOUR BATCH FOLDER")

                    if downloadManager.sanitizedBatchFolderName != nil {
                        NeoBadge("REQUIRED", fill: NeoPalette.mint)
                    } else {
                        NeoBadge("REQUIRED", fill: NeoPalette.yellow)
                    }

                    if folderAlreadyExists {
                        NeoBadge("EXISTING FOLDER · WILL ADD FILES", fill: NeoPalette.cyan)
                    }
                }

                HStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 14, weight: .black))
                            .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.mutedInk)

                        TextField(
                            "e.g. Road Trip Mix, Study Beats, Saved Talks...",
                            text: $downloadManager.batchFolderName
                        )
                        .textFieldStyle(.plain)
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .neoRecessedSurface(cornerRadius: 3)

                    if !downloadManager.batchFolderName.isEmpty {
                        Button("CLEAR") {
                            downloadManager.batchFolderName = ""
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 7))
                    }
                }

                // Destination Path Preview + Parent Directory Override
                HStack(spacing: 10) {
                    Text("SAVE TO:")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(Color.black.opacity(0.65))

                    Text(destinationPreviewPath)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(
                            downloadManager.resolvedBatchDestinationURL != nil
                                ? (appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                                : Color.black.opacity(0.48)
                        )
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .neoSubCardSurface(tint: appTheme == .neoBrutalist ? NeoPalette.mutedSurface : nil)

                    if wasFolderNameSanitized, let sanitized = downloadManager.sanitizedBatchFolderName {
                        NeoBadge("SAFE NAME: \(sanitized)", fill: NeoPalette.orange)
                    }

                    Button("CHANGE PARENT") {
                        chooseParentDirectory()
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))

                    if downloadManager.batchCustomParentPath != nil {
                        Button("RESET") {
                            downloadManager.batchCustomParentPath = nil
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.mutedSurface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 9, verticalPadding: 5))
                    }
                }
            }
        }
    }

    // MARK: - 2. Quick-Add URLs Card

    private var quickAddCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    NeoSectionHeader("2. ADD YOUTUBE & YOUTUBE MUSIC LINKS")

                    if let addFeedbackText {
                        NeoBadge(addFeedbackText, fill: addFeedbackColor)
                    }

                    Button {
                        pasteAndAddFromClipboard()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "doc.on.clipboard")
                                .font(.system(size: 11, weight: .black))
                            Text("PASTE & ADD")
                        }
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.cyan, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                }

                ZStack(alignment: .topLeading) {
                    if quickAddInput.isEmpty {
                        Text("Paste one or multiple YouTube / YouTube Music URLs (one per line) and click ADD LINKS.\nEach link automatically gets its YouTube or YT Music default format.")
                            .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color.black.opacity(0.38))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .allowsHitTesting(false)
                    }

                    TextField("", text: $quickAddInput, axis: .vertical)
                        .lineLimit(1...4)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .onKeyPress(.return) {
                            if !quickAddInput.contains("\n") && !quickAddInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                addFromQuickInput()
                                return .handled
                            }
                            return .ignored
                        }
                }
                .neoRecessedSurface(cornerRadius: 3)

                HStack(spacing: 10) {
                    Text("MIX YOUTUBE & YT MUSIC FREELY · PLAYLIST LINKS AUTO-EXPAND INTO YOUR FOLDER")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color.black.opacity(0.6))

                    Spacer()

                    if !quickAddInput.isEmpty {
                        Button("CLEAR INPUT") {
                            quickAddInput = ""
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 6))
                    }

                    Button {
                        addFromQuickInput()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 12, weight: .black))
                            Text("ADD LINKS")
                        }
                    }
                    .buttonStyle(
                        NeoButtonStyle(
                            fill: quickAddInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? NeoPalette.mutedSurface : NeoPalette.mint,
                            borderWidth: 2.5,
                            shadowOffset: 3,
                            horizontalPadding: 14,
                            verticalPadding: 7
                        )
                    )
                    .disabled(quickAddInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    // MARK: - 3. Batch Entries List Card

    private var batchEntriesCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    NeoSectionHeader("3. BATCH QUEUE LIST")

                    NeoBadge("\(downloadManager.batchEntries.count) LINK\(downloadManager.batchEntries.count == 1 ? "" : "S")", fill: NeoPalette.canvas)

                    let ytCount = downloadManager.batchEntries.filter { $0.sourceKind == .youtube }.count
                    let ytmCount = downloadManager.batchEntries.filter { $0.sourceKind == .youtubeMusic }.count
                    if ytCount > 0 {
                        NeoBadge("\(ytCount) YT", fill: NeoPalette.coral)
                    }
                    if ytmCount > 0 {
                        NeoBadge("\(ytmCount) YT MUSIC", fill: NeoPalette.magenta)
                    }

                    if !downloadManager.batchEntries.isEmpty {
                        Button("AUTO DEFAULTS") {
                            downloadManager.resetBatchFormatsToDefaults()
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.mutedSurface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                        .help("Reset every row to your Settings defaults for YouTube and YouTube Music")

                        Button("CLEAR LIST") {
                            downloadManager.clearBatchEntries()
                            addFeedbackText = nil
                            partialQueueBanner = nil
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                    }
                }

                if downloadManager.isExpandingBatch {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            NeoBadge("EXPANDING PLAYLISTS", fill: NeoPalette.cyan)
                            Text(downloadManager.batchExpansionProgressText.isEmpty ? "Fetching playlist tracks via yt-dlp..." : downloadManager.batchExpansionProgressText)
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                            Spacer()
                            Button("CANCEL") {
                                downloadManager.cancelBatchExpansion()
                            }
                            .buttonStyle(NeoButtonStyle(fill: NeoPalette.coral, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                        }
                        ProgressView()
                            .progressViewStyle(.linear)
                            .tint(NeoPalette.ink)
                    }
                    .padding(12)
                    .neoSubCardSurface(tint: NeoPalette.cyan.opacity(0.16))
                }

                if let error = downloadManager.batchError {
                    HStack(spacing: 10) {
                        Text(error)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                        Spacer()
                        if let partialQueueBanner {
                            Button(partialQueueBanner) {
                                selectedTab = .queue
                            }
                            .buttonStyle(NeoButtonStyle(fill: NeoPalette.yellow, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                        }
                        Button("DISMISS") {
                            downloadManager.batchError = nil
                            partialQueueBanner = nil
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                    }
                    .padding(10)
                    .neoSubCardSurface(tint: NeoPalette.coral.opacity(0.22))
                }

                if downloadManager.batchEntries.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "rectangle.stack.badge.plus")
                            .font(.system(size: 28, weight: .black))
                            .foregroundStyle(Color.black.opacity(0.45))
                        Text("NO LINKS ADDED YET")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                        Text("Paste one or more YouTube / YouTube Music URLs above to list them here and customize each link's format.")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.black.opacity(0.62))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
                    .padding(.horizontal, 16)
                    .neoRecessedSurface(cornerRadius: 3)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(Array(downloadManager.batchEntries.enumerated()), id: \.element.id) { index, entry in
                                batchEntryRow(index: index + 1, entry: entry)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .frame(minHeight: 140, maxHeight: 340)
                }

                // Bottom action footer
                HStack(spacing: 12) {
                    if downloadManager.batchEntries.isEmpty {
                        Text("ADD LINKS ABOVE AND NAME YOUR FOLDER TO START")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.black.opacity(0.6))
                    } else if downloadManager.sanitizedBatchFolderName == nil {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.circle.fill")
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(NeoPalette.coral)
                            Text("ENTER A FOLDER NAME IN STEP 1 TO ENABLE BATCH DOWNLOAD")
                                .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                        }
                    } else if let sanitized = downloadManager.sanitizedBatchFolderName {
                        Text("ALL \(downloadManager.batchEntries.count) LINK\(downloadManager.batchEntries.count == 1 ? "" : "S") WILL DOWNLOAD INTO \"\(sanitized)\"")
                            .font(.system(size: 10.5, weight: .black, design: .monospaced))
                            .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        Task {
                            partialQueueBanner = nil
                            if let summary = await downloadManager.startBatchDownload() {
                                if summary.queuedCount > 0 && summary.failedExpansionURLs.isEmpty {
                                    addFeedbackText = nil
                                    selectedTab = .queue
                                } else if summary.queuedCount > 0 {
                                    partialQueueBanner = "OPEN QUEUE (\(summary.queuedCount))"
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 13, weight: .black))
                            Text(downloadManager.isExpandingBatch ? "PREPARING BATCH..." : "DOWNLOAD BATCH (\(downloadManager.batchEntries.count))")
                        }
                    }
                    .buttonStyle(
                        NeoButtonStyle(
                            fill: canStartBatch ? NeoPalette.yellow : NeoPalette.mutedSurface,
                            borderWidth: 2.5,
                            shadowOffset: 4,
                            horizontalPadding: 18,
                            verticalPadding: 10
                        )
                    )
                    .disabled(!canStartBatch)
                }
            }
        }
    }

    // MARK: - Batch Row

    private func batchEntryRow(index: Int, entry: BatchEntry) -> some View {
        HStack(spacing: 10) {
            Text(String(format: "#%02d", index))
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                .frame(width: 30, alignment: .leading)

            NeoBadge(entry.sourceKind.badgeLabel, fill: badgeColor(for: entry.sourceKind))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(entry.url)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(entry.url)

                    if entry.isPurePlaylist {
                        NeoBadge("PLAYLIST", fill: NeoPalette.lavender)
                    }
                }

                if entry.isVideoInPlaylist {
                    HStack(spacing: 6) {
                        compactTogglePill(
                            "VIDEO ONLY",
                            isSelected: entry.singleVideoOnly,
                            activeColor: NeoPalette.mint
                        ) {
                            downloadManager.updateBatchSingleVideoOnly(id: entry.id, singleVideoOnly: true)
                        }
                        compactTogglePill(
                            "FULL PLAYLIST",
                            isSelected: !entry.singleVideoOnly,
                            activeColor: NeoPalette.lavender
                        ) {
                            downloadManager.updateBatchSingleVideoOnly(id: entry.id, singleVideoOnly: false)
                        }
                    }
                }
            }

            Spacer(minLength: 8)

            // Per-link Format Picker Menu
            Menu {
                Section("Video Formats") {
                    ForEach(OutputFormat.videoFormats) { fmt in
                        Button {
                            downloadManager.updateBatchFormat(id: entry.id, format: fmt)
                        } label: {
                            if entry.format == fmt {
                                Label(fmt.displayName, systemImage: "checkmark")
                            } else {
                                Text(fmt.displayName)
                            }
                        }
                    }
                }
                Section("Audio Formats") {
                    ForEach(OutputFormat.audioFormats) { fmt in
                        Button {
                            downloadManager.updateBatchFormat(id: entry.id, format: fmt)
                        } label: {
                            if entry.format == fmt {
                                Label(fmt.displayName, systemImage: "checkmark")
                            } else {
                                Text(fmt.displayName)
                            }
                        }
                    }
                }
            } label: {
                compactMenuLabel(
                    title: entry.format.displayName,
                    fill: entry.format.kind == .audio ? NeoPalette.magenta : NeoPalette.yellow
                )
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Choose output format for this link")

            // Per-link Quality / Bitrate Picker Menu
            if entry.format.kind == .video {
                Menu {
                    ForEach(VideoResolution.allCases) { res in
                        Button {
                            downloadManager.updateBatchResolution(id: entry.id, resolution: res)
                        } label: {
                            if entry.resolution == res {
                                Label(res.shortLabel, systemImage: "checkmark")
                            } else {
                                Text(res.shortLabel)
                            }
                        }
                    }
                } label: {
                    compactMenuLabel(title: entry.resolution.shortLabel, fill: NeoPalette.mint)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Choose max video resolution for this link")
            } else if entry.format.supportsBitrate {
                Menu {
                    ForEach(AudioBitrate.allCases) { rate in
                        Button {
                            downloadManager.updateBatchBitrate(id: entry.id, bitrate: rate)
                        } label: {
                            if entry.bitrate == rate {
                                Label(rate.shortLabel, systemImage: "checkmark")
                            } else {
                                Text(rate.shortLabel)
                            }
                        }
                    }
                } label: {
                    compactMenuLabel(title: entry.bitrate.shortLabel, fill: NeoPalette.mint)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Choose audio bitrate for this link")
            } else {
                NeoBadge("LOSSLESS", fill: NeoPalette.mint)
            }

            Button {
                downloadManager.removeBatchEntry(id: entry.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .black))
            }
            .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 8, verticalPadding: 5))
            .help("Remove link from batch")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .neoSubCardSurface()
    }

    @ViewBuilder
    private func compactMenuLabel(title: String, fill: Color) -> some View {
        switch appTheme {
        case .neoBrutalist:
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .black))
            }
            .foregroundStyle(NeoPalette.ink)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .stroke(NeoPalette.ink, lineWidth: 2)
            )

        case .skeuomorphic:
            let tone = SkeuoPalette.tone(for: fill)
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .bold))
            }
            .foregroundStyle(tone.textColor)
            .shadow(
                color: tone.textIsLight ? Color.black.opacity(0.4) : Color.white.opacity(0.75),
                radius: 0,
                x: 0,
                y: tone.textIsLight ? -0.5 : 0.5
            )
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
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
                    .stroke(tone.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.14), radius: 1.5, x: 0, y: 1)
        }
    }

    private func compactTogglePill(
        _ title: String,
        isSelected: Bool,
        activeColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            switch appTheme {
            case .neoBrutalist:
                Text(title)
                    .font(.system(size: 9.5, weight: .black, design: .monospaced))
                    .foregroundStyle(NeoPalette.ink)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(isSelected ? activeColor : NeoPalette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .stroke(NeoPalette.ink, lineWidth: 1.5)
                    )

            case .skeuomorphic:
                let tone = SkeuoPalette.tone(for: isSelected ? activeColor : NeoPalette.surface)
                Text(title)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(isSelected ? tone.textColor : SkeuoPalette.ink)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background {
                        if isSelected {
                            tone.gradient
                        } else {
                            SkeuoPalette.subCardGradient
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(isSelected ? tone.border : SkeuoPalette.border, lineWidth: 1)
                    )
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Active Strip Card

    private func activeStripCard(item: DownloadItem) -> some View {
        NeoCard(background: NeoPalette.cyan.opacity(0.28), borderWidth: 3, shadowOffset: 5, padding: 14) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        NeoBadge(item.status.label, fill: NeoPalette.yellow)
                        NeoBadge(item.format.displayName, fill: NeoPalette.surface)
                        if let batchFolder = item.batchFolderName {
                            NeoBadge(batchFolder.uppercased(), fill: NeoPalette.lavender)
                        }
                        Text(item.title)
                            .font(.system(size: 12, weight: .bold))
                            .lineLimit(1)
                            .foregroundStyle(NeoPalette.ink)
                        Spacer()
                        Text("\(Int((item.progress * 100).rounded()))%")
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                    }
                    NeoProgressBar(value: item.progress, fill: NeoPalette.mint, height: 14)
                }

                Button("OPEN QUEUE →") {
                    selectedTab = .queue
                }
                .buttonStyle(NeoButtonStyle(fill: NeoPalette.yellow, borderWidth: 2.5, shadowOffset: 3))
            }
        }
    }

    // MARK: - Helpers

    private var destinationPreviewPath: String {
        if let dest = downloadManager.resolvedBatchDestinationURL {
            return abbreviatedPath(dest.path)
        }
        let parent = abbreviatedPath(downloadManager.batchParentDirectoryURL.path)
        return "\(parent)/<folder-name>"
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    private func badgeColor(for source: SourceKind) -> Color {
        switch source {
        case .youtubeMusic: return NeoPalette.magenta
        case .youtube: return NeoPalette.coral
        case .other: return NeoPalette.cyan
        }
    }

    private func addFromQuickInput() {
        let result = downloadManager.addBatchURLs(from: quickAddInput)
        applyAddFeedback(result)
        if !result.entries.isEmpty {
            quickAddInput = result.invalidLines.joined(separator: "\n")
        }
    }

    private func pasteAndAddFromClipboard() {
        guard let pasted = NSPasteboard.general.string(forType: .string),
              !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            addFeedbackText = "CLIPBOARD EMPTY"
            addFeedbackColor = NeoPalette.mutedSurface
            return
        }

        let result = downloadManager.addBatchURLs(from: pasted)
        applyAddFeedback(result)
        if !result.invalidLines.isEmpty && result.entries.isEmpty {
            quickAddInput = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private func applyAddFeedback(_ result: BatchParseResult) {
        var parts: [String] = []
        if !result.entries.isEmpty {
            parts.append("ADDED \(result.entries.count)")
        }
        if result.duplicateCount > 0 {
            parts.append("\(result.duplicateCount) DUP SKIPPED")
        }
        if !result.invalidLines.isEmpty {
            parts.append("\(result.invalidLines.count) INVALID")
        }

        if parts.isEmpty {
            addFeedbackText = "NO VALID URLS"
            addFeedbackColor = NeoPalette.coral
        } else {
            addFeedbackText = parts.joined(separator: " · ")
            addFeedbackColor = result.entries.isEmpty ? NeoPalette.coral : NeoPalette.mint
        }
    }

    private func chooseParentDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = downloadManager.batchParentDirectoryURL
        panel.prompt = "Choose Parent Folder"

        if panel.runModal() == .OK, let url = panel.url {
            downloadManager.batchCustomParentPath = url.path
        }
    }
}
