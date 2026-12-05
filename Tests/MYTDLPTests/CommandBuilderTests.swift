import Testing
@testable import MYTDLPCore

@Suite("Command Builder Tests")
struct CommandBuilderTests {
    private let binDir = makeTestURL("/tmp/mytdlp-bin", isDirectory: true)
    private let destDir = makeTestURL("/tmp/mytdlp-out", isDirectory: true)
    private let denoURL = makeTestURL("/tmp/mytdlp-bin/deno")

    @Test("Builds MP4 download args with 1080p cap and metadata")
    func mp4CommandArgs() {
        let args = CommandBuilder.downloadArguments(
            url: "https://www.youtube.com/watch?v=abc",
            format: .mp4,
            resolution: .p1080,
            bitrate: .k320,
            destinationFolder: destDir,
            embedMetadata: true,
            embedThumbnail: true,
            cookieBrowser: .none,
            binDirectory: binDir,
            denoPath: denoURL
        )

        #expect(args.contains("--merge-output-format"))
        #expect(args.contains("mp4"))
        #expect(args.contains("--remux-video"))
        #expect(args.contains("--embed-metadata"))
        #expect(args.contains("--embed-thumbnail"))
        #expect(args.contains("--convert-thumbnails"))
        #expect(args.contains("jpg"))
        #expect(args.contains("--js-runtimes"))
        #expect(args.contains("deno:/tmp/mytdlp-bin/deno"))
        #expect(args.contains(where: { $0.contains("[height<=1080]") }))
        #expect(args.last == "https://www.youtube.com/watch?v=abc")
    }

    @Test("Builds AVI recode args without thumbnail embed (unsupported container)")
    func aviCommandArgs() {
        let args = CommandBuilder.downloadArguments(
            url: "https://www.youtube.com/watch?v=abc",
            format: .avi,
            resolution: .best,
            bitrate: .k320,
            destinationFolder: destDir,
            embedMetadata: true,
            embedThumbnail: true,
            cookieBrowser: .chrome,
            binDirectory: binDir,
            denoPath: nil
        )

        #expect(args.contains("--recode-video"))
        #expect(args.contains("avi"))
        #expect(!args.contains("--embed-thumbnail"))
        #expect(args.contains("--cookies-from-browser"))
        #expect(args.contains("chrome"))
        #expect(!args.contains("--js-runtimes"))
    }

    @Test("Builds MP3 audio extraction args with 320K bitrate")
    func mp3CommandArgs() {
        let args = CommandBuilder.downloadArguments(
            url: "https://music.youtube.com/watch?v=track1",
            format: .mp3,
            resolution: .best,
            bitrate: .k320,
            destinationFolder: destDir,
            embedMetadata: true,
            embedThumbnail: true,
            cookieBrowser: .none,
            binDirectory: binDir,
            denoPath: denoURL
        )

        #expect(args.contains("-x"))
        #expect(args.contains("--audio-format"))
        #expect(args.contains("mp3"))
        #expect(args.contains("--audio-quality"))
        #expect(args.contains("320K"))
        #expect(args.contains("--embed-thumbnail"))
    }

    @Test("Builds WAV lossless args without bitrate or thumbnail embed")
    func wavCommandArgs() {
        let args = CommandBuilder.downloadArguments(
            url: "https://music.youtube.com/watch?v=track1",
            format: .wav,
            resolution: .best,
            bitrate: .k320,
            destinationFolder: destDir,
            embedMetadata: true,
            embedThumbnail: true,
            cookieBrowser: .none,
            binDirectory: binDir,
            denoPath: nil
        )

        #expect(args.contains("--audio-format"))
        #expect(args.contains("wav"))
        #expect(!args.contains("--audio-quality"))
        #expect(!args.contains("--embed-thumbnail"))
    }

    @Test("Sanitizes playlist folder names")
    func sanitizeFolderName() {
        let cleaned = CommandBuilder.sanitizeFolderName("My/Cool:Playlist*Name?  ")
        #expect(cleaned == "My-Cool-Playlist-Name-")
        #expect(CommandBuilder.sanitizeFolderName("   ") == "Playlist")
    }

    @Test("Builds YouTube Music playlist inspection args without --no-playlist")
    func ytMusicPlaylistInspectionArgs() {
        let playlistURL = "https://music.youtube.com/playlist?list=PL12345"
        let args = CommandBuilder.inspectionArguments(
            for: [playlistURL],
            noPlaylist: false,
            cookieBrowser: .none,
            binDirectory: binDir,
            denoPath: denoURL
        )

        #expect(!args.contains("--no-playlist"))
        #expect(args.contains("--flat-playlist"))
        #expect(args.contains("--dump-json"))
        #expect(args.last == playlistURL)
    }
}
