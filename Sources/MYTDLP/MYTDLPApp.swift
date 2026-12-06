import AppKit
import SwiftUI
import MYTDLPCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct MYTDLPApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @StateObject private var settingsStore: SettingsStore
    @StateObject private var dependencyManager: DependencyManager
    @StateObject private var downloadManager: DownloadManager

    @State private var selectedTab: AppTab = .download

    init() {
        let store = SettingsStore()
        let deps = DependencyManager()
        let downloads = DownloadManager(settingsStore: store, dependencyManager: deps)
        _settingsStore = StateObject(wrappedValue: store)
        _dependencyManager = StateObject(wrappedValue: deps)
        _downloadManager = StateObject(wrappedValue: downloads)
    }

    var body: some Scene {
        WindowGroup("MYT-DLP") {
            let activeTheme = settingsStore.settings.theme
            let activeColorScheme = AppThemeRegistry.style(for: activeTheme).preferredColorScheme

            MainWindowView(selectedTab: $selectedTab)
                .environmentObject(settingsStore)
                .environmentObject(dependencyManager)
                .environmentObject(downloadManager)
                .environment(\.appTheme, activeTheme)
                .background(WindowAppearanceConfigurator(theme: activeTheme))
                .frame(minWidth: 920, minHeight: 680)
                .preferredColorScheme(activeColorScheme)
                .onAppear {
                    AppIconManager.applyAppIcon(for: activeTheme)
                }
                .onChange(of: activeTheme) { _, newTheme in
                    AppIconManager.applyAppIcon(for: newTheme)
                }
                .task {
                    async let statusCheck: Void = dependencyManager.refreshStatus()
                    async let gracePeriod: Void = dependencyManager.waitForInstallPromptGracePeriod()
                    _ = await (statusCheck, gracePeriod)
                    await dependencyManager.checkLatestVersions()
                }
        }
        .defaultSize(width: 1040, height: 760)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    selectedTab = .settings
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}
