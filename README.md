# MYT-DLP

**MYT-DLP** is a fast, native macOS downloader for YouTube and YouTube Music built on top of [yt-dlp](https://github.com/yt-dlp/yt-dlp). It runs as a real Mac app (no browser windows or heavy Electron wrapper), manages its own tools for you, and wraps everything in a bold, high-contrast Neo-Brutalist interface.

> **Experimental AI-Coded Project:** Every line of code in this repository was intentionally written purely by AI as an experiment—it just happens to be genuinely useful in practice. Keep that in mind if you're inspecting the internals or running it on your machine.

---

## Why MYT-DLP?

- **Built specifically for Mac**: Written in Swift and SwiftUI, so it opens quickly, stays lightweight, and behaves like a native macOS app.
- **No Homebrew or terminal setup required**: You can install and update `yt-dlp`, `ffmpeg`, `ffprobe`, and `deno` right inside the app with a single click.
- **Smart YouTube vs. YouTube Music defaults**:
  - Paste a `youtube.com` or `youtu.be` link and MYT-DLP sets itself up for **MP4** video (or whatever YouTube default you prefer).
  - Paste a `music.youtube.com` link and it automatically switches to **MP3** (or your chosen YouTube Music audio format) right below the URL box.
- **Batch downloads into custom folders**: Open the **BATCH** tab to name a destination folder, list multiple YouTube and YouTube Music links (including playlists), customize each link's format/quality individually, and download everything straight into that folder.
- **Full control over playlists**: When you paste a playlist—or several links at once—MYT-DLP loads the track list with thumbnails, lengths, and checkboxes so you can pick exactly what to download and skip the rest.
- **Clean tags & artwork**: Audio and video downloads automatically embed metadata tags and album cover art when supported.

---

## Getting Started

### 1. Open the App
Launch **MYT-DLP**:
```bash
open dist/MYT-DLP.app
```
*(You can also drag `dist/MYT-DLP.app` into your `/Applications` folder if you'd like to keep it alongside your other Mac apps.)*

### 2. Install the Built-In Tools (First Run)
When you open MYT-DLP for the first time, it checks whether `yt-dlp` and `ffmpeg` are ready. If they aren't installed yet:
1. Click **INSTALL NOW** on the prompt banner (or open the **SETTINGS** tab and click **INSTALL / UPDATE ALL**).
2. MYT-DLP downloads `yt-dlp`, static `ffmpeg`/`ffprobe`, and `deno` into `~/Library/Application Support/MYT-DLP/bin/` so nothing clutters the rest of your Mac.

---

## Everyday Usage

1. **Paste a link** into the URL box on the **DOWNLOAD** tab (or click **PASTE**).
   - Want to grab several individual videos or songs at once? Paste one URL per line.
   - Pasting a video link that happens to be inside a playlist (`watch?v=...&list=...`)? Use the **THIS VIDEO ONLY** / **FULL PLAYLIST** toggle right under the box.
2. **Pick your format** right below the URL box:
   - **Video**: `MP4`, `MKV`, `WEBM`, `MOV`, or `AVI` with resolution caps (`BEST`, `4K`, `1440P`, `1080P`, `720P`, `480P`).
   - **Audio**: `MP3`, `WAV`, `FLAC`, `M4A`, `OPUS`, or `OGG` with bitrates (`BEST`, `320K`, `256K`, `192K`, `128K`, or lossless for `WAV`/`FLAC`).
3. **Download**:
   - Press **Return** or click **DOWNLOAD NOW** for a single video or track.
   - For playlists and batches, click **LOAD PLAYLIST** / **INSPECT BATCH**, uncheck anything you want to skip, and click **DOWNLOAD SELECTED**.
4. **Batch downloads into a named folder**:
   - Switch to the **BATCH** tab, enter a required folder name (with live path preview and optional parent directory override), and add or paste one or more YouTube and YouTube Music links.
   - Each link starts with its smart YouTube / YouTube Music default format and can be overridden per row (plus a **VIDEO ONLY** / **FULL PLAYLIST** toggle for `watch?v=...&list=...` links; pure playlist links auto-expand into your batch folder).
   - Click **DOWNLOAD BATCH** to queue all links into your named folder and jump to the **QUEUE** tab, where each item displays a folder badge and a quick **FOLDER** button to open it in Finder.
5. **Track progress** in the **QUEUE** tab—watch live speed and ETA, reveal finished files in Finder, retry failed jobs, or inspect raw `yt-dlp` logs if something goes wrong.

---

## Settings & Browser Cookies

Open the **SETTINGS** tab (or press `⌘,`) whenever you want to:
- **Update dependencies** (`yt-dlp`, `ffmpeg`, `deno`) with one click.
- **Change your download folder** (defaults to `~/Downloads/MYT-DLP`) and choose whether playlists get their own subfolders.
- **Set separate defaults** for regular **YouTube** links and **YouTube Music** links.
- **Enable metadata, cover art, concurrent downloads**, and **browser cookies** for age-restricted, members-only, or private playlists.
- **Switch themes (secretly tucked away)**: Scroll to the bottom of Settings and click **APPEARANCE & THEME** to switch between the default **Neo-Brutalist** look and a classic brushed-aluminum **Skeuomorphic** theme—complete with a matching dynamic macOS Dock icon.

### A Quick Note on Browser Cookie Permissions
macOS protects your browsers' saved cookies, so if you turn on **Browser cookies** in Settings, macOS may ask for permission:
- **Safari or Firefox**: Open **System Settings → Privacy & Security → Full Disk Access**, add **MYT-DLP.app**, toggle it on, and quit (`⌘Q`) and reopen MYT-DLP. *(Note: if you ever rebuild the app from source, toggle Full Disk Access off and back on so macOS recognizes the newly built app.)*
- **Chrome, Brave, Edge, or Arc**: The first time you download, macOS will ask for your password to let MYT-DLP read **`<Browser> Safe Storage`** from your Keychain—click **Allow** or **Always Allow**.

---

## Building from Source (Optional)

If you're a developer and want to build or modify MYT-DLP yourself (requires macOS 14+ and Swift Command Line Tools or Xcode):

```bash
# Run directly from source
swift run

# Build a fresh standalone .app bundle in dist/MYT-DLP.app
./Scripts/build-app.sh

# Package MYT-DLP v1.0 into a drag-and-drop installer DMG at dist/MYT-DLP-v1.0.dmg
./Scripts/build-dmg.sh
```

To run the unit test suite:
```bash
# With Xcode installed
swift test

# With Apple Command Line Tools only (no Xcode.app)
swift test --disable-xctest --enable-swift-testing \
  -Xswiftc -F -Xswiftc /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -F -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks \
  -Xlinker -rpath -Xlinker /Library/Developer/CommandLineTools/Library/Developer/Frameworks
```

*(Working with an AI coding assistant? Point it to [AGENTS.md](AGENTS.md) for the internal architecture and build notes.)*

---

## Acknowledgments

MYT-DLP is an unofficial macOS GUI wrapper and is not affiliated with any of the upstream projects below. It does **not** bundle or redistribute their binaries—instead, when you install or update dependencies inside the app, MYT-DLP fetches the official upstream builds directly and automatically from their respective repositories and build servers:

- **[yt-dlp](https://github.com/yt-dlp/yt-dlp)** — Powers all media extraction, playlist parsing, downloading, metadata tagging, and cookie handling.
- **[FFmpeg](https://ffmpeg.org/)** (static macOS builds via [Martin Riedl's FFmpeg build server](https://ffmpeg.martin-riedl.de/)) — Handles audio/video muxing, container conversions, and cover art embedding.
- **[Deno](https://github.com/denoland/deno)** — Provides the JavaScript runtime used by modern `yt-dlp` for YouTube extraction.
