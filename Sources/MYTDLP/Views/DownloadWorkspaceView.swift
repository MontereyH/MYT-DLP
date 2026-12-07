import AppKit
import SwiftUI
import MYTDLPCore

public struct DownloadWorkspaceView: View {
    @Binding var selectedTab: AppTab

    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var dependencyManager: DependencyManager
    @EnvironmentObject private var downloadManager: DownloadManager
    @Environment(\.appTheme) private var appTheme

    @State private var urlInput: String = ""
    @State private var singleVideoOnly: Bool = true
    @State private var selectedKind: MediaKind = .video
    @State private var selectedFormat: OutputFormat = .mp4
    @State private var selectedResolution: VideoResolution = .best
    @State private var selectedBitrate: AudioBitrate = .k320
    @State private var hasManualFormatOverride: Bool = false
    @State private var lastAutoSource: SourceKind? = nil
    @State private var playlistSearch: String = ""
    @State private var feedbackBanner: String? = nil

    public init(selectedTab: Binding<AppTab>) {
        self._selectedTab = selectedTab
    }

    private var themeStyle: any AppThemeStyle {
        AppThemeRegistry.style(for: appTheme)
    }

    private var analysis: InputAnalysis {
        URLInspector.analyze(urlInput)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if dependencyManager.shouldShowInstallPrompt {
                    missingDependencyBanner
                }

                urlEntryCard
                formatCard

                if downloadManager.isInspecting
                    || downloadManager.inspectionError != nil
                    || downloadManager.detectedCollection != nil {
                    playlistPickerCard
                }

                if let active = downloadManager.items.first(where: { $0.status.isActive || $0.status == .queued }) {
                    activeStripCard(item: active)
                }
            }
            .padding(22)
        }
        .onAppear {
            if lastAutoSource == nil && !hasManualFormatOverride {
                applyDefaultFormat(for: .youtube)
            }
        }
        .onChange(of: urlInput) { _, newValue in
            handleURLInputChanged(newValue)
        }
        .onChange(of: settingsStore.settings) { _, _ in
            if !hasManualFormatOverride {
                applyDefaultFormat(for: analysis.hasValidURL ? analysis.primarySourceKind : .youtube)
            }
        }
    }

    // MARK: - Missing Dependency Banner

    private var missingDependencyBanner: some View {
        NeoCard(background: NeoPalette.coral, borderWidth: 3, shadowOffset: 5, padding: 14) {
            HStack(spacing: 14) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(themeStyle.primaryTextColor)

                VStack(alignment: .leading, spacing: 3) {
                    Text("REQUIRED TOOLS NOT INSTALLED")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(themeStyle.primaryTextColor)
                    Text("Install yt-dlp and ffmpeg (plus deno) directly into MYT-DLP with one click.")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(themeStyle.primaryTextColor)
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

    // MARK: - URL Entry Card

    private var urlEntryCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    NeoSectionHeader("1. ENTER YOUTUBE OR YOUTUBE MUSIC URL")

                    if analysis.hasValidURL {
                        NeoBadge(sourceBadgeTitle, fill: sourceBadgeColor)
                        if analysis.isBatch {
                            NeoBadge("BATCH (\(analysis.urls.count))", fill: NeoPalette.cyan)
                        } else if analysis.isPurePlaylist || (analysis.isVideoInPlaylist && !singleVideoOnly) {
                            NeoBadge("PLAYLIST", fill: NeoPalette.lavender)
                        }
                    }

                    Button("PASTE") {
                        pasteFromClipboard()
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.mutedSurface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))

                    if !urlInput.isEmpty {
                        Button("CLEAR") {
                            urlInput = ""
                            hasManualFormatOverride = false
                            lastAutoSource = nil
                            feedbackBanner = nil
                            downloadManager.clearDetectedCollection()
                            applyDefaultFormat(for: .youtube)
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                    }
                }

                // Input Field
                ZStack(alignment: .topLeading) {
                    if urlInput.isEmpty {
                        Text("https://www.youtube.com/watch?v=...  or  https://music.youtube.com/watch?v=...\nPaste one URL, a playlist link, or multiple URLs (one per line).")
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundStyle(themeStyle.placeholderTextColor)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 11)
                            .allowsHitTesting(false)
                    }

                    TextField("", text: $urlInput, axis: .vertical)
                        .lineLimit(1...5)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(themeStyle.primaryTextColor)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .onKeyPress(.return) {
                            if !urlInput.contains("\n") && analysis.hasValidURL {
                                handlePrimaryAction()
                                return .handled
                            }
                            return .ignored
                        }
                }
                .neoRecessedSurface(cornerRadius: 3)

                // Footer row: Watch+Playlist toggle, hint, primary CTA
                HStack(spacing: 12) {
                    if analysis.isVideoInPlaylist {
                        HStack(spacing: 6) {
                            NeoChip("THIS VIDEO ONLY", isSelected: singleVideoOnly, activeColor: NeoPalette.mint) {
                                singleVideoOnly = true
                            }
                            NeoChip("FULL PLAYLIST", isSelected: !singleVideoOnly, activeColor: NeoPalette.lavender) {
                                singleVideoOnly = false
                            }
                        }
                    } else if analysis.hasValidURL && analysis.primarySourceKind == .youtubeMusic {
                        Text("YT MUSIC DETECTED — AUTO-CONFIGURED FOR \(settingsStore.settings.defaultYouTubeMusicFormat.displayName)")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(themeStyle.primaryTextColor)
                    } else {
                        Text("PRESS RETURN TO START · MULTI-LINE PASTE FOR BATCH")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(themeStyle.subtleTextColor)
                    }

                    Spacer()

                    if let feedbackBanner {
                        NeoBadge(feedbackBanner, fill: NeoPalette.mint)
                    }

                    Button {
                        handlePrimaryAction()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: primaryActionIcon)
                                .font(.system(size: 13, weight: .black))
                            Text(primaryActionLabel)
                        }
                    }
                    .buttonStyle(
                        NeoButtonStyle(
                            fill: analysis.hasValidURL ? NeoPalette.yellow : NeoPalette.mutedSurface,
                            borderWidth: 2.5,
                            shadowOffset: 4,
                            horizontalPadding: 18,
                            verticalPadding: 10
                        )
                    )
                    .disabled(!analysis.hasValidURL || !dependencyManager.areCoreDependenciesReady)
                }
            }
        }
    }

    // MARK: - Format & Quality Card (Directly below URL entry point)

    private var formatCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    NeoSectionHeader("2. OUTPUT FORMAT & CONVERSION")

                    if hasManualFormatOverride {
                        NeoBadge("CUSTOM", fill: NeoPalette.cyan)
                    } else if analysis.hasValidURL && analysis.primarySourceKind == .youtubeMusic {
                        NeoBadge("YT MUSIC DEFAULT", fill: NeoPalette.magenta)
                    } else {
                        NeoBadge("YOUTUBE DEFAULT", fill: NeoPalette.coral)
                    }
                }

                // Video vs Audio mode + Format Chips
                HStack(alignment: .center, spacing: 12) {
                    HStack(spacing: 6) {
                        NeoChip("VIDEO", isSelected: selectedKind == .video, activeColor: NeoPalette.cyan) {
                            switchKind(.video)
                        }
                        NeoChip("AUDIO", isSelected: selectedKind == .audio, activeColor: NeoPalette.magenta) {
                            switchKind(.audio)
                        }
                    }

                    let style = AppThemeRegistry.style(for: appTheme)
                    Rectangle()
                        .fill(style.dividerColor)
                        .frame(width: style.dividerWidth, height: 26)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            let formats = selectedKind == .video ? OutputFormat.videoFormats : OutputFormat.audioFormats
                            ForEach(formats) { fmt in
                                NeoChip(
                                    fmt.displayName,
                                    isSelected: selectedFormat == fmt,
                                    activeColor: NeoPalette.yellow
                                ) {
                                    selectedFormat = fmt
                                    hasManualFormatOverride = true
                                }
                            }
                        }
                    }
                }

                // Quality Row + Destination Folder
                HStack(alignment: .center, spacing: 12) {
                    if selectedKind == .video {
                        Text("QUALITY:")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(themeStyle.primaryTextColor)

                        ForEach(VideoResolution.allCases) { res in
                            NeoChip(res.shortLabel, isSelected: selectedResolution == res, activeColor: NeoPalette.mint) {
                                selectedResolution = res
                                hasManualFormatOverride = true
                            }
                        }
                    } else if selectedFormat.isLosslessAudio {
                        Text("BITRATE:")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(themeStyle.primaryTextColor)
                        NeoBadge("LOSSLESS PCM / FLAC", fill: NeoPalette.mint)
                    } else {
                        Text("BITRATE:")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(themeStyle.primaryTextColor)

                        ForEach(AudioBitrate.allCases) { rate in
                            NeoChip(rate.shortLabel, isSelected: selectedBitrate == rate, activeColor: NeoPalette.mint) {
                                selectedBitrate = rate
                                hasManualFormatOverride = true
                            }
                        }
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        Text("SAVE TO:")
                            .font(.system(size: 10, weight: .black, design: .monospaced))
                            .foregroundStyle(themeStyle.secondaryTextColor)
                        Text(settingsStore.settings.downloadDirectoryURL.lastPathComponent)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(themeStyle.primaryTextColor)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .neoSubCardSurface(tint: appTheme == .neoBrutalist ? NeoPalette.mutedSurface : nil)
                        Button("CHANGE") {
                            chooseDownloadDirectory()
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 9, verticalPadding: 4))
                    }
                }
            }
        }
    }

    // MARK: - Playlist / Batch Picker Card

    private var playlistPickerCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                if downloadManager.isInspecting {
                    HStack(spacing: 12) {
                        NeoSectionHeader("3. INSPECTING PLAYLIST / LINKS...", badge: "LOADING", badgeColor: NeoPalette.cyan)
                        Button("CANCEL") {
                            downloadManager.cancelInspection()
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.coral, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                    }
                    ProgressView()
                        .progressViewStyle(.linear)
                        .tint(themeStyle.progressTintColor)
                    Text("Fetching track list from yt-dlp...")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(themeStyle.secondaryTextColor)
                } else if let error = downloadManager.inspectionError {
                    HStack {
                        NeoSectionHeader("3. COULD NOT LOAD PLAYLIST", badge: "ERROR", badgeColor: NeoPalette.coral)
                        Button("DISMISS") {
                            downloadManager.clearDetectedCollection()
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                    }
                    Text(error)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(AppThemeRegistry.style(for: appTheme).primaryTextColor)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .neoSubCardSurface(tint: NeoPalette.coral.opacity(0.22))
                } else if let collection = downloadManager.detectedCollection {
                    let filteredItems = filteredPlaylistItems(from: collection)
                    let filteredIDs = Set(filteredItems.map(\.id))

                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Text("3. \(collection.title.uppercased())")
                                    .font(.system(size: 14, weight: .black))
                                    .lineLimit(1)
                                    .foregroundStyle(themeStyle.primaryTextColor)
                                NeoBadge("\(collection.selectedCount) SELECTED · \(collection.skippedCount) SKIPPED", fill: NeoPalette.mint)
                            }
                            Text("Uncheck any videos or tracks you want to skip.")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(themeStyle.secondaryTextColor)
                        }

                        Spacer()

                        Button {
                            let count = downloadManager.enqueueSelectedFromCollection(
                                format: selectedFormat,
                                resolution: selectedResolution,
                                bitrate: selectedBitrate
                            )
                            if count > 0 {
                                feedbackBanner = "QUEUED \(count) ITEM\(count == 1 ? "" : "S")"
                                selectedTab = .queue
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.down.circle.fill")
                                Text("DOWNLOAD SELECTED (\(collection.selectedCount))")
                            }
                        }
                        .buttonStyle(
                            NeoButtonStyle(
                                fill: collection.selectedCount > 0 ? NeoPalette.yellow : NeoPalette.mutedSurface,
                                borderWidth: 2.5,
                                shadowOffset: 4
                            )
                        )
                        .disabled(collection.selectedCount == 0)
                    }

                    // Bulk Selection & Filter Toolbar
                    HStack(spacing: 8) {
                        Button("SELECT ALL") {
                            downloadManager.setAllSelected(true, matchingIds: playlistSearch.isEmpty ? nil : filteredIDs)
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))

                        Button("DESELECT ALL") {
                            downloadManager.setAllSelected(false, matchingIds: playlistSearch.isEmpty ? nil : filteredIDs)
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))

                        Button("INVERT") {
                            downloadManager.invertSelection(matchingIds: playlistSearch.isEmpty ? nil : filteredIDs)
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))

                        Spacer()

                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 12, weight: .bold))
                            TextField("Filter titles...", text: $playlistSearch)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .frame(width: 190)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .neoRecessedSurface(cornerRadius: 2)

                        Button("CLOSE") {
                            downloadManager.clearDetectedCollection()
                        }
                        .buttonStyle(NeoButtonStyle(fill: NeoPalette.mutedSurface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                    }

                    // Playlist Items List
                    ScrollView {
                        LazyVStack(spacing: 8) {
                            ForEach(filteredItems) { item in
                                playlistItemRow(item)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .frame(minHeight: 180, maxHeight: 360)
                }
            }
        }
    }

    private func playlistItemRow(_ item: DetectedVideoItem) -> some View {
        HStack(spacing: 12) {
            NeoCheckbox(isChecked: item.isSelected, activeColor: NeoPalette.mint) {
                downloadManager.toggleSelection(itemID: item.id)
            }

            Text(String(format: "#%02d", item.index))
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundStyle(themeStyle.primaryTextColor)
                .frame(width: 34, alignment: .leading)

            thumbnailView(url: item.thumbnailURL)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(themeStyle.primaryTextColor)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    Text(item.uploader)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(themeStyle.secondaryTextColor)
                        .lineLimit(1)
                    if item.sourceKind == .youtubeMusic {
                        NeoBadge("YT MUSIC", fill: NeoPalette.magenta)
                    }
                }
            }

            Spacer()

            if !item.isSelected {
                NeoBadge("SKIP", fill: NeoPalette.mutedSurface)
            }

            NeoBadge(item.formattedDuration, fill: NeoPalette.canvas)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .neoSubCardSurface(isDimmed: !item.isSelected)
        .contentShape(Rectangle())
        .onTapGesture {
            downloadManager.toggleSelection(itemID: item.id)
        }
    }

    private func thumbnailView(url: URL?) -> some View {
        let style = AppThemeRegistry.style(for: appTheme)
        return Group {
            if let url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        placeholderThumbnail
                    }
                }
            } else {
                placeholderThumbnail
            }
        }
        .frame(width: 64, height: 38)
        .clipShape(RoundedRectangle(cornerRadius: style.thumbnailCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: style.thumbnailCornerRadius, style: .continuous)
                .stroke(style.thumbnailBorderColor, lineWidth: style.thumbnailBorderWidth)
        )
    }

    private var placeholderThumbnail: some View {
        ZStack {
            themeStyle.placeholderSurfaceColor
            Image(systemName: "play.rectangle.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(themeStyle.placeholderTextColor)
        }
    }

    // MARK: - Active Strip Card

    private func activeStripCard(item: DownloadItem) -> some View {
        NeoCard(background: NeoPalette.cyan.opacity(0.28), borderWidth: 3, shadowOffset: 5, padding: 14) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        NeoBadge(item.status.label, fill: NeoPalette.yellow)
                        NeoBadge(item.format.displayName, fill: NeoPalette.surface)
                        Text(item.title)
                            .font(.system(size: 12, weight: .bold))
                            .lineLimit(1)
                            .foregroundStyle(themeStyle.primaryTextColor)
                        Spacer()
                        Text("\(Int((item.progress * 100).rounded()))%")
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundStyle(themeStyle.primaryTextColor)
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

    private var sourceBadgeTitle: String {
        analysis.primarySourceKind.badgeLabel
    }

    private var sourceBadgeColor: Color {
        switch analysis.primarySourceKind {
        case .youtubeMusic: return NeoPalette.magenta
        case .youtube: return NeoPalette.coral
        case .other: return NeoPalette.cyan
        }
    }

    private var primaryActionLabel: String {
        if analysis.requiresInspection(singleVideoOnly: singleVideoOnly) {
            return analysis.isBatch ? "INSPECT BATCH" : "LOAD PLAYLIST"
        }
        return "DOWNLOAD NOW"
    }

    private var primaryActionIcon: String {
        if analysis.requiresInspection(singleVideoOnly: singleVideoOnly) {
            return "list.bullet.rectangle"
        }
        return "arrow.down.circle.fill"
    }

    private func handleURLInputChanged(_ newValue: String) {
        feedbackBanner = nil
        let currentAnalysis = URLInspector.analyze(newValue)
        if !currentAnalysis.hasValidURL {
            if newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                hasManualFormatOverride = false
                lastAutoSource = nil
                applyDefaultFormat(for: .youtube)
            }
            return
        }

        let detectedSource = currentAnalysis.primarySourceKind
        if !hasManualFormatOverride && lastAutoSource != detectedSource {
            applyDefaultFormat(for: detectedSource)
            lastAutoSource = detectedSource
        }
    }

    private func applyDefaultFormat(for source: SourceKind) {
        let s = settingsStore.settings
        switch source {
        case .youtubeMusic:
            selectedFormat = s.defaultYouTubeMusicFormat
            selectedKind = s.defaultYouTubeMusicFormat.kind
            selectedBitrate = s.defaultYouTubeMusicBitrate
            selectedResolution = s.defaultYouTubeResolution
        case .youtube, .other:
            selectedFormat = s.defaultYouTubeFormat
            selectedKind = s.defaultYouTubeFormat.kind
            selectedResolution = s.defaultYouTubeResolution
            selectedBitrate = s.defaultYouTubeMusicBitrate
        }
    }

    private func switchKind(_ kind: MediaKind) {
        selectedKind = kind
        hasManualFormatOverride = true
        if selectedFormat.kind != kind {
            selectedFormat = kind == .video
                ? settingsStore.settings.defaultYouTubeFormat
                : settingsStore.settings.defaultYouTubeMusicFormat
            if selectedFormat.kind != kind {
                selectedFormat = kind == .video ? .mp4 : .mp3
            }
        }
    }

    private func handlePrimaryAction() {
        let currentAnalysis = analysis
        guard currentAnalysis.hasValidURL else { return }

        if currentAnalysis.requiresInspection(singleVideoOnly: singleVideoOnly) {
            playlistSearch = ""
            downloadManager.inspect(
                rawInput: urlInput,
                singleVideoOnly: currentAnalysis.isPurePlaylist ? false : singleVideoOnly
            )
        } else if let rawURL = currentAnalysis.urls.first {
            let finalURL = (currentAnalysis.isVideoInPlaylist && singleVideoOnly)
                ? URLInspector.stripPlaylistParameter(from: rawURL)
                : rawURL
            downloadManager.clearDetectedCollection()
            downloadManager.enqueueSingle(
                url: finalURL,
                sourceKind: currentAnalysis.primarySourceKind,
                format: selectedFormat,
                resolution: selectedResolution,
                bitrate: selectedBitrate
            )
            feedbackBanner = "ADDED TO QUEUE"
        }
    }

    private func filteredPlaylistItems(from collection: DetectedCollection) -> [DetectedVideoItem] {
        let query = playlistSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return collection.items }
        return collection.items.filter {
            $0.title.lowercased().contains(query) || $0.uploader.lowercased().contains(query)
        }
    }

    private func pasteFromClipboard() {
        if let pasted = NSPasteboard.general.string(forType: .string) {
            urlInput = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private func chooseDownloadDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = settingsStore.settings.downloadDirectoryURL
        panel.prompt = "Choose Download Folder"

        if panel.runModal() == .OK, let url = panel.url {
            settingsStore.settings.downloadDirectoryPath = url.path
        }
    }
}
