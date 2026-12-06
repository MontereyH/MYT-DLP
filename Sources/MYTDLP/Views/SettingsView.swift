import AppKit
import SwiftUI
import MYTDLPCore

public struct SettingsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var dependencyManager: DependencyManager
    @Environment(\.appTheme) private var appTheme

    @State private var showAppearanceDrawer: Bool = false

    private var themeStyle: any AppThemeStyle {
        AppThemeRegistry.style(for: appTheme)
    }

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                dependenciesCard
                downloadDirectoryCard
                defaultFormatsCard
                postProcessingCard
                hiddenAppearanceSection
            }
            .padding(22)
        }
    }

    // MARK: - 1. Dependencies Manager

    private var dependenciesCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    NeoSectionHeader("YT-DLP & DEPENDENCY MANAGER")

                    Button("CHECK UPDATES") {
                        Task {
                            await dependencyManager.refreshStatus()
                            await dependencyManager.checkLatestVersions()
                        }
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 3, horizontalPadding: 12, verticalPadding: 7))
                    .disabled(dependencyManager.isBusy || dependencyManager.isCheckingUpdates)

                    Button {
                        Task {
                            await dependencyManager.installOrUpdateAll()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                            Text(dependencyManager.isBusy ? "UPDATING..." : "INSTALL / UPDATE ALL")
                        }
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.yellow, borderWidth: 2.5, shadowOffset: 4))
                    .disabled(dependencyManager.isBusy)
                }

                VStack(spacing: 10) {
                    ForEach(ManagedToolID.allCases) { toolID in
                        toolRow(dependencyManager.info(for: toolID))
                    }
                }

                if let error = dependencyManager.lastError {
                    Text(error)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(AppThemeRegistry.style(for: appTheme).primaryTextColor)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .neoSubCardSurface(tint: NeoPalette.coral.opacity(0.25))
                }

                if !dependencyManager.installLogs.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("INSTALLER LOG")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                            Spacer()
                            Button("CLEAR") {
                                dependencyManager.clearLogs()
                            }
                            .buttonStyle(NeoButtonStyle(fill: NeoPalette.mutedSurface, borderWidth: 1.5, shadowOffset: 1.5, horizontalPadding: 8, verticalPadding: 3))
                        }

                        ScrollView {
                            VStack(alignment: .leading, spacing: 2) {
                                ForEach(Array(dependencyManager.installLogs.enumerated()), id: \.offset) { _, line in
                                    Text(line)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(themeStyle.primaryTextColor)
                                        .textSelection(.enabled)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                        }
                        .frame(height: 92)
                        .neoRecessedSurface(cornerRadius: 2)
                    }
                }

                HStack(spacing: 10) {
                    Text("BIN PATH:")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(themeStyle.secondaryTextColor)
                    Text(dependencyManager.binDirectory.path)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(themeStyle.primaryTextColor)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("OPEN BIN FOLDER") {
                        try? FileManager.default.createDirectory(at: dependencyManager.binDirectory, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(dependencyManager.binDirectory)
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.mutedSurface, borderWidth: 2, shadowOffset: 2, horizontalPadding: 10, verticalPadding: 5))
                }
            }
        }
    }

    private func toolRow(_ info: DependencyInfo) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(info.id.displayName.uppercased())
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                        if info.isInstalled {
                            NeoBadge(info.installedVersion ?? "INSTALLED", fill: NeoPalette.mint)
                        } else {
                            NeoBadge(info.id.isRequired ? "MISSING (REQUIRED)" : "NOT INSTALLED", fill: info.id.isRequired ? NeoPalette.coral : NeoPalette.mutedSurface)
                        }
                        if info.updateAvailable, let latest = info.latestVersion {
                            NeoBadge("LATEST: \(latest)", fill: NeoPalette.yellow)
                        }
                    }
                    Text(info.id.subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(themeStyle.secondaryTextColor)
                }

                Spacer()

                Button(toolButtonTitle(info)) {
                    Task {
                        await dependencyManager.installOrUpdate(info.id)
                    }
                }
                .buttonStyle(
                    NeoButtonStyle(
                        fill: info.isInstalled ? (info.updateAvailable ? NeoPalette.yellow : NeoPalette.surface) : NeoPalette.cyan,
                        borderWidth: 2,
                        shadowOffset: 3,
                        horizontalPadding: 12,
                        verticalPadding: 6
                    )
                )
                .disabled(dependencyManager.isBusy)
            }

            if info.isWorking {
                VStack(alignment: .leading, spacing: 4) {
                    NeoProgressBar(value: info.progress, fill: NeoPalette.cyan, height: 12)
                    Text(info.statusMessage)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                }
            }
        }
        .padding(12)
        .neoSubCardSurface()
    }

    private func toolButtonTitle(_ info: DependencyInfo) -> String {
        if info.isWorking { return "WORKING..." }
        if !info.isInstalled { return "INSTALL" }
        if info.updateAvailable { return "UPDATE" }
        return "REINSTALL / UPDATE"
    }

    // MARK: - 2. Download Directory

    private var downloadDirectoryCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                NeoSectionHeader("DEFAULT DOWNLOAD DIRECTORY")

                HStack(spacing: 10) {
                    Text(settingsStore.settings.downloadDirectoryPath)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(themeStyle.primaryTextColor)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .neoRecessedSurface(cornerRadius: 3)

                    Button("CHOOSE FOLDER...") {
                        chooseDownloadFolder()
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.yellow, borderWidth: 2, shadowOffset: 3))

                    Button("OPEN IN FINDER") {
                        try? settingsStore.ensureDownloadDirectoryExists()
                        NSWorkspace.shared.open(settingsStore.settings.downloadDirectoryURL)
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.surface, borderWidth: 2, shadowOffset: 3))

                    Button("RESET") {
                        settingsStore.resetDownloadDirectory()
                    }
                    .buttonStyle(NeoButtonStyle(fill: NeoPalette.mutedSurface, borderWidth: 2, shadowOffset: 3))
                }

                NeoToggleRow(
                    title: "Put playlist downloads into a named subfolder",
                    subtitle: "Creates a folder inside your download directory named after the playlist title",
                    isOn: $settingsStore.settings.createPlaylistSubfolder
                )
            }
        }
    }

    // MARK: - 3. Default File Formats (YouTube vs YouTube Music)

    private var defaultFormatsCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                NeoSectionHeader("DEFAULT DOWNLOAD FORMATS")

                HStack(alignment: .top, spacing: 16) {
                    // YouTube Default
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            NeoBadge("YOUTUBE LINKS", fill: NeoPalette.coral)
                            Spacer()
                        }

                        Text("Default Format")
                            .font(.system(size: 11, weight: .black, design: .monospaced))

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 6)], alignment: .leading, spacing: 6) {
                            ForEach(OutputFormat.allCases) { fmt in
                                NeoChip(
                                    fmt.displayName,
                                    isSelected: settingsStore.settings.defaultYouTubeFormat == fmt,
                                    activeColor: NeoPalette.yellow
                                ) {
                                    settingsStore.settings.defaultYouTubeFormat = fmt
                                }
                            }
                        }

                        if settingsStore.settings.defaultYouTubeFormat.kind == .video {
                            Text("Default Video Resolution")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                                .padding(.top, 4)

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 6)], alignment: .leading, spacing: 6) {
                                ForEach(VideoResolution.allCases) { res in
                                    NeoChip(
                                        res.shortLabel,
                                        isSelected: settingsStore.settings.defaultYouTubeResolution == res,
                                        activeColor: NeoPalette.mint
                                    ) {
                                        settingsStore.settings.defaultYouTubeResolution = res
                                    }
                                }
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .neoSubCardSurface()

                    // YouTube Music Default
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            NeoBadge("YOUTUBE MUSIC LINKS", fill: NeoPalette.magenta)
                            Spacer()
                        }

                        Text("Default Format (Auto-applied to music.youtube.com)")
                            .font(.system(size: 11, weight: .black, design: .monospaced))

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 6)], alignment: .leading, spacing: 6) {
                            ForEach(OutputFormat.audioFormats) { fmt in
                                NeoChip(
                                    fmt.displayName,
                                    isSelected: settingsStore.settings.defaultYouTubeMusicFormat == fmt,
                                    activeColor: NeoPalette.yellow
                                ) {
                                    settingsStore.settings.defaultYouTubeMusicFormat = fmt
                                }
                            }
                        }

                        if settingsStore.settings.defaultYouTubeMusicFormat.supportsBitrate {
                            Text("Default Audio Bitrate")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                                .padding(.top, 4)

                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 6)], alignment: .leading, spacing: 6) {
                                ForEach(AudioBitrate.allCases) { rate in
                                    NeoChip(
                                        rate.shortLabel,
                                        isSelected: settingsStore.settings.defaultYouTubeMusicBitrate == rate,
                                        activeColor: NeoPalette.mint
                                    ) {
                                        settingsStore.settings.defaultYouTubeMusicBitrate = rate
                                    }
                                }
                            }
                        } else {
                            NeoBadge("LOSSLESS FORMAT", fill: NeoPalette.mint)
                                .padding(.top, 6)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .neoSubCardSurface()
                }
            }
        }
    }

    // MARK: - 4. Post-Processing & Advanced

    private var postProcessingCard: some View {
        NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 6, padding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                NeoSectionHeader("METADATA, CONCURRENCY & COOKIES")

                NeoToggleRow(
                    title: "Embed metadata tags (artist, title, album, date)",
                    subtitle: "Passes --embed-metadata to yt-dlp for audio and video containers",
                    isOn: $settingsStore.settings.embedMetadata
                )

                Divider()

                NeoToggleRow(
                    title: "Embed cover art / thumbnail",
                    subtitle: "Automatically converts thumbnails to JPG and embeds them into MP3, M4A, FLAC, MP4, etc.",
                    isOn: $settingsStore.settings.embedThumbnail
                )

                Divider()

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Max concurrent downloads")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(themeStyle.primaryTextColor)
                        Text("Number of parallel yt-dlp jobs when downloading playlists or batches")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(themeStyle.secondaryTextColor)
                    }
                    Spacer()
                    ForEach(1...4, id: \.self) { count in
                        NeoChip("\(count)", isSelected: settingsStore.settings.maxConcurrentDownloads == count, activeColor: NeoPalette.cyan) {
                            settingsStore.settings.maxConcurrentDownloads = count
                        }
                    }
                }

                Divider()

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Browser cookies (--cookies-from-browser)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(themeStyle.primaryTextColor)
                        Text("Optional: use signed-in browser cookies for age-restricted, members-only, or private playlists")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(themeStyle.secondaryTextColor)
                    }
                    Spacer()
                    Picker("", selection: $settingsStore.settings.cookieBrowser) {
                        ForEach(BrowserCookieSource.allCases) { source in
                            Text(source.displayName).tag(source)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 140)
                }
            }
        }
    }

    // MARK: - 5. Hidden Appearance & Theme Switcher

    private var hiddenAppearanceSection: some View {
        let style = AppThemeRegistry.style(for: appTheme)

        return VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    showAppearanceDrawer.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: showAppearanceDrawer ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(style.secondaryTextColor)
                    Text("APPEARANCE & THEME")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(style.secondaryTextColor)
                    NeoBadge(settingsStore.settings.theme.displayName.uppercased(), fill: NeoPalette.mutedSurface)
                    Spacer()
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showAppearanceDrawer {
                NeoCard(background: NeoPalette.surface, borderWidth: 3, shadowOffset: 5, padding: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        NeoSectionHeader("THEME & APP ICON")

                        VStack(spacing: 10) {
                            ForEach(AppTheme.allCases) { themeOption in
                                themeChoiceCard(for: themeOption)
                            }
                        }
                    }
                }
            }
        }
        .padding(.top, 4)
    }

    private func themeChoiceCard(for themeOption: AppTheme) -> some View {
        let isSelected = settingsStore.settings.theme == themeOption
        let style = AppThemeRegistry.style(for: appTheme)

        return Button {
            settingsStore.settings.theme = themeOption
        } label: {
            HStack(spacing: 12) {
                Image(nsImage: AppIconManager.iconImage(for: themeOption))
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 48, height: 48)
                    .shadow(color: Color.black.opacity(0.22), radius: 2, x: 0, y: 1)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(themeOption.displayName.uppercased())
                            .font(.system(size: 12.5, weight: .black, design: .monospaced))
                            .foregroundStyle(style.primaryTextColor)
                        if isSelected {
                            NeoBadge("ACTIVE", fill: NeoPalette.mint)
                        }
                    }
                    Text(themeOption.subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(style.secondaryTextColor)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .neoSubCardSurface(tint: isSelected ? style.selectedChoiceTint : nil)
        }
        .buttonStyle(.plain)
    }

    private func chooseDownloadFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = settingsStore.settings.downloadDirectoryURL
        panel.prompt = "Select Download Folder"

        if panel.runModal() == .OK, let url = panel.url {
            settingsStore.settings.downloadDirectoryPath = url.path
        }
    }
}
