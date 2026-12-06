import SwiftUI
import MYTDLPCore

public enum AppTab: String, CaseIterable, Identifiable {
    case download = "DOWNLOAD"
    case batch = "BATCH"
    case queue = "QUEUE"
    case settings = "SETTINGS"

    public var id: String { rawValue }
}

public struct MainWindowView: View {
    @Binding var selectedTab: AppTab

    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var dependencyManager: DependencyManager
    @EnvironmentObject private var downloadManager: DownloadManager
    @Environment(\.appTheme) private var appTheme

    public init(selectedTab: Binding<AppTab>) {
        self._selectedTab = selectedTab
    }

    public var body: some View {
        let style = AppThemeRegistry.style(for: appTheme)

        ZStack {
            NeoGridBackground()

            if style.usesFloatingTopBar {
                ZStack(alignment: .top) {
                    tabContent
                        .safeAreaInset(edge: .top, spacing: 0) {
                            Color.clear.frame(height: 76)
                        }

                    topBar
                        .padding(.horizontal, 20)
                        .padding(.top, 14)
                        .padding(.bottom, 16)
                        .background {
                            ThemeTopBarBackground()
                        }
                }
            } else {
                VStack(spacing: 0) {
                    topBar
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 12)
                        .background {
                            ThemeTopBarBackground()
                        }

                    ThemeHeaderDivider()

                    tabContent
                }
            }
        }
    }

    private var tabContent: some View {
        Group {
            switch selectedTab {
            case .download:
                DownloadWorkspaceView(selectedTab: $selectedTab)
            case .batch:
                BatchWorkspaceView(selectedTab: $selectedTab)
            case .queue:
                QueueView(selectedTab: $selectedTab)
            case .settings:
                SettingsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var topBar: some View {
        let style = AppThemeRegistry.style(for: appTheme)

        let brandView = AnyView(
            HStack(spacing: 10) {
                ThemeBrandMark()

                VStack(alignment: .leading, spacing: 1) {
                    Text("MYT-DLP")
                        .font(.system(size: style.usesFloatingTopBar ? 16 : 20, weight: style.titleFontWeight))
                        .tracking(style.usesFloatingTopBar ? 0.3 : 1.0)
                        .foregroundStyle(style.primaryTextColor)
                        .shadow(color: style.titleEmbossColor, radius: 0, x: 0, y: 1)
                    Text(style.usesFloatingTopBar ? "macOS Media Grabber" : "MACOS MEDIA GRABBER · V1.0")
                        .font(.system(size: 9, weight: style.usesFloatingTopBar ? .medium : .bold, design: style.usesFloatingTopBar ? .default : .monospaced))
                        .foregroundStyle(style.secondaryTextColor)
                }
            }
        )

        let tabsView = style.makeFloatingTabBarContainer(
            content: AnyView(
                ForEach(AppTab.allCases) { tab in
                    tabButton(for: tab, style: style)
                }
            )
        )

        let statusView = AnyView(
            style.makeFloatingStatusPill(
                text: dependencyPillText,
                fill: dependencyPillColor
            ) {
                selectedTab = .settings
            }
            .help("Open Settings to manage yt-dlp, ffmpeg, and deno")
        )

        return style.makeFloatingTopBar(
            brand: brandView,
            tabs: tabsView,
            statusPill: statusView
        )
    }

    private func tabButton(for tab: AppTab, style: any AppThemeStyle) -> some View {
        let isSelected = selectedTab == tab
        let badgeCount: Int = {
            switch tab {
            case .queue:
                return downloadManager.activeCount + downloadManager.queuedCount
            case .batch:
                return downloadManager.batchEntries.count
            default:
                return 0
            }
        }()
        let badgeFill: Color = tab == .batch ? NeoPalette.cyan : NeoPalette.coral

        return style.makeFloatingTabButton(
            title: tab.rawValue,
            badgeCount: badgeCount,
            badgeFill: badgeFill,
            isSelected: isSelected
        ) {
            selectedTab = tab
        }
    }

    private var dependencyPillText: String {
        if dependencyManager.isBusy {
            return "INSTALLING..."
        }
        if !dependencyManager.areCoreDependenciesReady && !dependencyManager.shouldShowInstallPrompt {
            return "CHECKING..."
        }
        if dependencyManager.shouldShowInstallPrompt {
            return "SETUP NEEDED"
        }
        if dependencyManager.anyUpdateAvailable {
            return "UPDATE READY"
        }
        return "TOOLS READY"
    }

    private var dependencyPillColor: Color {
        if dependencyManager.isBusy {
            return NeoPalette.cyan
        }
        if !dependencyManager.areCoreDependenciesReady && !dependencyManager.shouldShowInstallPrompt {
            return NeoPalette.mutedSurface
        }
        if dependencyManager.shouldShowInstallPrompt {
            return NeoPalette.coral
        }
        if dependencyManager.anyUpdateAvailable {
            return NeoPalette.yellow
        }
        return NeoPalette.mint
    }
}
