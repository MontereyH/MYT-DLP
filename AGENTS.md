# AGENTS.md — AI Coding Agent Guide for MYT-DLP

This document is written specifically for AI coding agents working in this repository. It describes the architecture, module boundaries, invariants, build/test quirks, and macOS-specific constraints of **MYT-DLP**.

---

## 1. Project Overview

**MYT-DLP** is a native macOS (`macOS 14+`) Swift 6 / SwiftUI desktop GUI wrapper around `yt-dlp`, `ffmpeg`/`ffprobe`, and `deno`, styled in a Classic Neo-Brutalist Light aesthetic and packaged as a standalone `.app` bundle via Swift Package Manager (no `.xcodeproj` required).

- **Swift Tools Version**: `6.0` (`Package.swift`)
- **Targets**:
  - `MYTDLPCore` (`Sources/MYTDLPCore/`): Pure Swift models, URL classification, argument builder, process runner, dependency installer/updater, and download queue coordinator. No SwiftUI views.
  - `MYTDLP` (`Sources/MYTDLP/`): SwiftUI desktop app (`@main` entry point, Neo-Brutalist theme primitives, views). Depends on `MYTDLPCore`.
  - `MYTDLPTests` (`Tests/MYTDLPTests/`): Swift Testing (`import Testing`) unit test suite targeting `MYTDLPCore`.

---

## 2. Repository File Map

```text
Package.swift
Scripts/
  build-app.sh                      # Release build, icon generation, Info.plist, ad-hoc codesign -> dist/MYT-DLP.app
  build-dmg.sh                      # Packages dist/MYT-DLP.app + Applications symlink + Neo-Brutalist Retina background -> dist/MYT-DLP-v1.0.dmg
  generate-dmg-bg.swift             # Generates multi-resolution Retina TIFF (660x440 @1x + 1320x880 @2x) DMG installer background
  generate-icon.swift               # Generates AppIcon.icns directly via CoreGraphics + ImageIO + ICNS binary chunks
Sources/
  MYTDLPCore/
    Models/
      AppSettings.swift             # AppSettings (Codable, Sendable) + SettingsStore (@MainActor ObservableObject, UserDefaults)
      BatchModels.swift             # BatchEntry, BatchParseResult, BatchEnqueueSummary, BatchBuilder (URL parsing + folder sanitization)
      DownloadTask.swift            # DownloadStatus, DownloadItem (capped 100-line log ring, optional batchFolderName)
      MediaFormat.swift             # MediaKind, OutputFormat, VideoResolution, AudioBitrate, BrowserCookieSource
      PlaylistModels.swift          # DetectedVideoItem, DetectedCollection, PlaylistJSONParser (NDJSON parser)
      URLClassification.swift       # SourceKind, URLAnalysisItem, InputAnalysis, URLInspector
    Services/
      CommandBuilder.swift          # Pure yt-dlp CLI argument generator + sanitizeFolderName
      DependencyManager.swift       # Self-managed binaries in ~/Library/Application Support/MYT-DLP/bin/
      DownloadManager.swift         # Playlist inspection + concurrent download queue scheduler
      ProcessRunner.swift           # Swift 6 concurrency-safe Process execution (capturing + streaming)
      ProgressParser.swift          # Parses MYTDLP|..., MYTDLP_FILE|..., and post-processing lines
  MYTDLP/
    MYTDLPApp.swift                 # AppDelegate (NSApp.setActivationPolicy(.regular)) + root WindowGroup + dynamic theme/icon wiring
    Theme/
      AppIconManager.swift          # Runtime CoreGraphics NSImage icon renderer + NSApplication.applicationIconImage switcher
      NeoBrutalTheme.swift          # Dual-theme system (@Environment(\.appTheme)): Neo-Brutalist & Skeuomorphic primitives + surface modifiers
    Views/
      MainWindowView.swift          # Top bar, DOWNLOAD / BATCH / QUEUE / SETTINGS tabs, header dependency status pill
      DownloadWorkspaceView.swift   # URL entry, auto-switching format bar, playlist picker, active strip
      BatchWorkspaceView.swift      # Batch folder naming, quick-add URL list, per-link format/quality selectors, batch enqueue
      QueueView.swift               # Queue stats, task cards, batch folder badge/open action, Finder reveal, retry/cancel, log viewer
      SettingsView.swift            # Dependency installer/updater, download dir, YT vs YT Music defaults, cookies
Tests/
  MYTDLPTests/
    TestHelpers.swift               # Foundation-only test helpers (isolated from `import Testing` — see §6)
    URLClassificationTests.swift
    CommandBuilderTests.swift
    ProgressAndPlaylistParserTests.swift
    SettingsStoreTests.swift
    DependencyManagerTests.swift
    BatchDownloadTests.swift
```

---

## 3. Core Architecture & Data Flow

1. **URL Analysis & Auto-Format Switching**:
   - `URLInspector.analyze(_:)` parses newline-separated `http`/`https` URLs, classifies hosts (`music.youtube.com` → `.youtubeMusic`, `youtube.com`/`youtu.be` → `.youtube`, else `.other`), and distinguishes:
     - `isPurePlaylist`: `/playlist`, `/browse/`, `/album/`, `/videos`, `/releases`, or `list=` without `v=` / short link.
     - `isVideoInPlaylist`: has both `list=` and (`v=` or `youtu.be/<id>`).
     - `isBatch`: `urls.count > 1`.
   - `DownloadWorkspaceView` listens to `urlInput` changes and automatically switches format/quality to `settings.defaultYouTubeMusicFormat` (`.mp3` default) or `settings.defaultYouTubeFormat` (`.mp4` default) unless `hasManualFormatOverride` is set.
   - `DownloadWorkspaceView` also observes `settingsStore.settings` so Settings changes sync live when `!hasManualFormatOverride`.

2. **YouTube Music URL Normalization & Playlist Stripping Invariant**:
   - `URLInspector.normalizeForYtDlp(_:)` converts:
     - `https://music.youtube.com/browse/VL<id>` → `https://music.youtube.com/playlist?list=<id>`
     - `https://music.youtube.com/browse/FEmusic_liked_videos` → `https://music.youtube.com/playlist?list=LM`
   - **CRITICAL INVARIANT**: `URLInspector.stripPlaylistParameter(from:)` MUST ONLY strip `list`, `index`, `start_radio` when the URL targets a single video (`v=` present or `youtu.be/<id>`). Never strip `list=` from `/playlist` URLs, and never pass `--no-playlist` when inspecting pure playlists (`DownloadManager.inspect` and `DownloadWorkspaceView.handlePrimaryAction` guard against this).

3. **Command Generation & Parsing**:
   - `CommandBuilder.downloadArguments(...)` passes:
     - `--newline --no-playlist --progress`
     - `--progress-template "download:MYTDLP|%(progress._percent_str)s|%(progress._speed_str)s|%(progress._eta_str)s|%(progress._total_bytes_estimate_str)s"`
     - `--print "after_move:MYTDLP_FILE|%(filepath)s"`
     - `--ffmpeg-location <binDirectory>`
     - `--js-runtimes deno:<denoPath>` (when `deno` exists)
     - `--cookies-from-browser <browser>` (when selected)
     - `--embed-metadata` and `--embed-thumbnail --convert-thumbnails jpg` (when enabled and supported by `OutputFormat.supportsThumbnailEmbed`; note `wav`, `avi`, `webm` do not support thumbnail embedding).
   - `ProgressParser.parse(line:)` converts stdout/stderr lines into `ProgressEvent` values (`.progress`, `.converting`, `.outputFile`, `.title`, `.error`, `.log`).

4. **Process Execution**:
   - `ProcessRunner` executes subprocesses with `binDirectory` prepended to `PATH` and `PYTHONUNBUFFERED=1`.
   - `runCapturingOutput` drains stdout and stderr concurrently via `DispatchGroup` before `waitUntilExit()` to avoid pipe deadlocks.
   - `runStreaming` uses `AsyncThrowingStream<String, Error>` with `LockedStreamState` (`NSLock`-protected buffers) and terminates child processes on task cancellation.

5. **Self-Managed Dependencies (`DependencyManager`)**:
   - Binaries live in `~/Library/Application Support/MYT-DLP/bin/`:
     - `yt-dlp`: `https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos`
     - `ffmpeg` & `ffprobe`: `https://ffmpeg.martin-riedl.de/redirect/latest/macos/<arm64|amd64>/release/{ffmpeg,ffprobe}.zip`
     - `deno`: `https://github.com/denoland/deno/releases/latest/download/deno-<aarch64|x86_64>-apple-darwin.zip`
   - Archives are unpacked to a temp dir via `/usr/bin/unzip`, binaries are `chmod 0755`, and `/usr/bin/xattr -dr com.apple.quarantine` is run on each installed binary.
   - **Startup Grace Delay**: `DependencyManager.init` synchronously checks `FileManager.default.isExecutableFile` so already-installed binaries start as `isInstalled = true`. On launch (`MYTDLPApp.swift`), `refreshStatus()` and `waitForInstallPromptGracePeriod()` (1.5s default) run concurrently. UI prompts (`DownloadWorkspaceView.missingDependencyBanner`, `BatchWorkspaceView.missingDependencyBanner`, and `MainWindowView` `"SETUP NEEDED"` pill) gate on `dependencyManager.shouldShowInstallPrompt` (`hasCompletedInitialCheck && isReadyToPromptInstall && !areCoreDependenciesReady`) so users never see a false missing-dependency flash at startup.

6. **Batch Download Workspace (`BatchModels`, `BatchWorkspaceView`, `DownloadManager`)**:
   - `DownloadManager` owns the persistent batch draft state (`batchFolderName`, `batchCustomParentPath`, `batchEntries`) so navigating across tabs never drops an in-progress batch.
   - `BatchBuilder.parseEntries(from:settings:existingURLs:)` parses single or multi-line URLs, deduplicates by normalized URL, and assigns each `BatchEntry` its source-specific default format/quality (`youtube` vs `youtubeMusic`) which users can override per row.
   - `BatchBuilder.sanitizeBatchFolderName(_:)` requires a non-empty, non-traversal folder name (returning `nil` for blank or dot-only names) and resolves `<parentDir>/<sanitizedName>`.
   - `DownloadManager.enqueueBatch(...)` queues single links immediately into the shared user-named folder (tagged with `DownloadItem.batchFolderName`) and auto-expands playlist entries (respecting the `URLInspector.stripPlaylistParameter` invariant on `watch?v=...&list=...` rows toggled between `VIDEO ONLY` and `FULL PLAYLIST`).

---

## 4. UI & Design System Conventions (`NeoBrutalTheme.swift` & `AppIconManager.swift`)

- **Dual Theme Architecture (`@Environment(\.appTheme)`)**:
  - `AppSettings.theme` (`AppTheme`: `.neoBrutalist` default or `.skeuomorphic`) is injected at the root window via `.environment(\.appTheme, settingsStore.settings.theme)`.
  - `AppSettings` uses custom backward-compatible `init(from:)` (`decodeIfPresent`) so legacy `UserDefaults` payloads without `"theme"` default cleanly to `.neoBrutalist`.
  - **Neo-Brutalist (`NeoPalette`)**: Warm cream canvas (`#FFFDF5`), white surfaces, `2–3pt` solid black strokes, crisp `2–4pt` corner radii, hard unblurred offset shadows (`2–6pt`), and tactile press-down translation.
  - **Skeuomorphic (`SkeuoPalette`)**: Brushed anodized aluminum canvas with hairline texture, multi-stop 3D lighting gradients, glossy upper-half specular reflections, recessed inner-shadow wells (`.neoRecessedSurface`), soft layered drop shadows, machined chrome circular toggle knobs, and glossy Aqua progress tubes.
- **Dynamic App Icon (`AppIconManager`)**:
  - Renders cached 512×512 `NSImage` icons per `AppTheme` via `CoreGraphics` and applies them live to `NSApplication.shared.applicationIconImage` (plus the header brand mark) on launch and whenever `settings.theme` changes.
  - The theme switcher is tucked inside a collapsed `APPEARANCE & THEME` disclosure section at the bottom of `SettingsView`.
- **Activation**: `AppDelegate` calls `NSApp.setActivationPolicy(.regular)` and `NSApp.activate(ignoringOtherApps: true)` so SwiftPM-built GUI binaries get a proper menu bar, Dock icon, and keyboard focus.

---

## 5. Build, Test, and Packaging Commands

### Standard Xcode Environment
```bash
swift build
swift test
./Scripts/build-app.sh
./Scripts/build-dmg.sh
```

### Command Line Tools Only (without `Xcode.app`)
Apple's Command Line Tools ship `Testing.framework` (Swift Testing) rather than `XCTest.framework`, and `_Testing_Foundation.framework` in CLT lacks `.swiftmodule` headers. Consequently:
1. **Test file rule**: Never put `import Foundation` and `import Testing` in the same test file (that triggers the missing `_Testing_Foundation` cross-import overlay). Place any `Foundation` helpers in `Tests/MYTDLPTests/TestHelpers.swift` (which only imports `Foundation`).
2. **Test command**:
```bash
swift test --disable-xctest --enable-swift-testing \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks
```

### Sandboxed / Restricted Environments
If running inside a restricted filesystem sandbox where `~/Library/org.swift.swiftpm`, `/var/folders/.../C/clang/ModuleCache`, or `sandbox-exec` are blocked:
```bash
TMPDIR=/tmp CLANG_MODULE_CACHE_PATH=/tmp/clang-cache HOME=/tmp/swift-home \
  SWIFT_BUILD_FLAGS="--disable-sandbox" ./Scripts/build-app.sh
```
Note: `Scripts/generate-icon.swift` builds the `.icns` container directly from `CoreGraphics` + `ImageIO` PNG bytes instead of calling `/usr/bin/iconutil` or `sips` so icon generation works reliably without writing to `/var/folders`.

---

## 6. macOS Permissions & Signing Notes

- `Scripts/build-app.sh` ad-hoc signs `dist/MYT-DLP.app` (`codesign --force --deep --sign -`).
- Rebuilding changes the ad-hoc CDHash; if a user previously granted **Full Disk Access** (needed for Safari or Firefox `--cookies-from-browser` under macOS TCC), they must toggle it off and back on in **System Settings → Privacy & Security → Full Disk Access** and relaunch the app.
