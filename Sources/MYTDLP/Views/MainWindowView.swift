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
        ZStack {
            NeoGridBackground()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 12)
                    .background {
                        if appTheme == .skeuomorphic {
                            ZStack(alignment: .top) {
                                SkeuoPalette.toolbarGradient
                                Color.white.opacity(0.65).frame(height: 1)
                            }
                        }
                    }

                if appTheme == .neoBrutalist {
                    Rectangle()
                        .fill(NeoPalette.ink)
                        .frame(height: 3)
                } else {
                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(SkeuoPalette.darkBorder.opacity(0.75))
                            .frame(height: 1)
                        Rectangle()
                            .fill(Color.white.opacity(0.75))
                            .frame(height: 1)
                    }
                }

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
        }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            // Brand mark
            HStack(spacing: 10) {
                if appTheme == .neoBrutalist {
                    ZStack {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(NeoPalette.yellow)
                            .frame(width: 36, height: 36)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .stroke(NeoPalette.ink, lineWidth: 2.5)
                            )
                            .background(
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(NeoPalette.ink)
                                    .offset(x: 3, y: 3)
                            )
                        Image(systemName: "arrow.down.square.fill")
                            .font(.system(size: 18, weight: .black))
                            .foregroundStyle(NeoPalette.ink)
                    }
                } else {
                    Image(nsImage: AppIconManager.iconImage(for: .skeuomorphic))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 40, height: 40)
                        .shadow(color: Color.black.opacity(0.25), radius: 2, x: 0, y: 1)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("MYT-DLP")
                        .font(.system(size: 20, weight: appTheme == .neoBrutalist ? .black : .heavy))
                        .tracking(1.0)
                        .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                        .shadow(color: appTheme == .skeuomorphic ? Color.white.opacity(0.85) : .clear, radius: 0, x: 0, y: 1)
                    Text("MACOS MEDIA GRABBER · V1.0")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(appTheme == .neoBrutalist ? Color.black.opacity(0.65) : SkeuoPalette.mutedInk)
                }
            }

            Spacer()

            // Main Tabs
            HStack(spacing: 10) {
                ForEach(AppTab.allCases) { tab in
                    tabButton(for: tab)
                }
            }

            Spacer()

            // Dependency Status Pill
            Button {
                selectedTab = .settings
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(NeoPalette.ink)
                        .frame(width: 7, height: 7)
                    Text(dependencyPillText)
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                }
            }
            .buttonStyle(
                NeoButtonStyle(
                    fill: dependencyPillColor,
                    borderWidth: 2,
                    shadowOffset: 3,
                    horizontalPadding: 11,
                    verticalPadding: 7
                )
            )
            .help("Open Settings to manage yt-dlp, ffmpeg, and deno")
        }
    }

    private func tabButton(for tab: AppTab) -> some View {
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

        return Button {
            selectedTab = tab
        } label: {
            HStack(spacing: 6) {
                Text(tab.rawValue)
                if badgeCount > 0 {
                    Text("\(badgeCount)")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(badgeFill)
                        .foregroundStyle(NeoPalette.ink)
                        .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .stroke(NeoPalette.ink, lineWidth: 1.5)
                        )
                }
            }
        }
        .buttonStyle(
            NeoButtonStyle(
                fill: isSelected ? NeoPalette.yellow : NeoPalette.surface,
                borderWidth: 2.5,
                shadowOffset: isSelected ? 4 : 2,
                horizontalPadding: 16,
                verticalPadding: 8
            )
        )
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
