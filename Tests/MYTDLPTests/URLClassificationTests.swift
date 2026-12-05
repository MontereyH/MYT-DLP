import Testing
@testable import MYTDLPCore

@Suite("URL Classification Tests")
struct URLClassificationTests {
    @Test("Classifies standard YouTube watch URL")
    func standardYouTubeWatch() {
        let analysis = URLInspector.analyze("https://www.youtube.com/watch?v=dQw4w9WgXcQ")
        #expect(analysis.hasValidURL)
        #expect(analysis.primarySourceKind == .youtube)
        #expect(!analysis.isPurePlaylist)
        #expect(!analysis.isVideoInPlaylist)
        #expect(!analysis.isBatch)
        #expect(!analysis.requiresInspection(singleVideoOnly: true))
    }

    @Test("Classifies youtu.be short URL")
    func shortYouTubeURL() {
        let analysis = URLInspector.analyze("https://youtu.be/dQw4w9WgXcQ")
        #expect(analysis.hasValidURL)
        #expect(analysis.primarySourceKind == .youtube)
        #expect(!analysis.isPurePlaylist)
        #expect(!analysis.isVideoInPlaylist)
    }

    @Test("Classifies pure YouTube playlist URL")
    func pureYouTubePlaylist() {
        let analysis = URLInspector.analyze("https://www.youtube.com/playlist?list=PL1234567890")
        #expect(analysis.hasValidURL)
        #expect(analysis.primarySourceKind == .youtube)
        #expect(analysis.isPurePlaylist)
        #expect(!analysis.isVideoInPlaylist)
        #expect(analysis.requiresInspection(singleVideoOnly: true))
    }

    @Test("Classifies watch URL with list parameter and strips list")
    func watchWithListParameter() {
        let url = "https://www.youtube.com/watch?v=abc123&list=PLxyz&index=3"
        let analysis = URLInspector.analyze(url)
        #expect(analysis.hasValidURL)
        #expect(analysis.primarySourceKind == .youtube)
        #expect(analysis.isVideoInPlaylist)
        #expect(!analysis.requiresInspection(singleVideoOnly: true))
        #expect(analysis.requiresInspection(singleVideoOnly: false))

        let stripped = URLInspector.stripPlaylistParameter(from: url)
        #expect(stripped == "https://www.youtube.com/watch?v=abc123")
    }

    @Test("Classifies YouTube Music track and playlist")
    func youtubeMusicDetection() {
        let track = URLInspector.analyze("https://music.youtube.com/watch?v=song123")
        #expect(track.primarySourceKind == .youtubeMusic)
        #expect(!track.isPurePlaylist)

        let playlist = URLInspector.analyze("https://music.youtube.com/playlist?list=OLAK5uy_123")
        #expect(playlist.primarySourceKind == .youtubeMusic)
        #expect(playlist.isPurePlaylist)
        #expect(playlist.requiresInspection(singleVideoOnly: true))
    }

    @Test("Classifies multi-line batch URLs")
    func multiLineBatch() {
        let input = """
        https://music.youtube.com/watch?v=one
        https://music.youtube.com/watch?v=two
        """
        let analysis = URLInspector.analyze(input)
        #expect(analysis.urls.count == 2)
        #expect(analysis.isBatch)
        #expect(analysis.primarySourceKind == .youtubeMusic)
        #expect(analysis.requiresInspection(singleVideoOnly: true))
    }

    @Test("Ignores invalid lines")
    func invalidURLsIgnored() {
        let analysis = URLInspector.analyze("not a url\nftp://example.com/file")
        #expect(!analysis.hasValidURL)
        #expect(analysis.urls.isEmpty)
    }

    @Test("Preserves pure playlist list parameter when stripping single-video playlist params")
    func preservesPurePlaylistParam() {
        let ytMusicPlaylist = "https://music.youtube.com/playlist?list=PL12345"
        let ytPlaylist = "https://www.youtube.com/playlist?list=PL12345"
        #expect(URLInspector.stripPlaylistParameter(from: ytMusicPlaylist) == ytMusicPlaylist)
        #expect(URLInspector.stripPlaylistParameter(from: ytPlaylist) == ytPlaylist)
    }

    @Test("Normalizes YouTube Music browse playlist URLs for yt-dlp")
    func normalizesYouTubeMusicBrowseURLs() {
        #expect(
            URLInspector.normalizeForYtDlp("https://music.youtube.com/browse/VLPLAbCd123")
                == "https://music.youtube.com/playlist?list=PLAbCd123"
        )
        #expect(
            URLInspector.normalizeForYtDlp("https://music.youtube.com/browse/VLOLAK5uy_xyz")
                == "https://music.youtube.com/playlist?list=OLAK5uy_xyz"
        )
        #expect(
            URLInspector.normalizeForYtDlp("https://music.youtube.com/browse/FEmusic_liked_videos")
                == "https://music.youtube.com/playlist?list=LM"
        )
        #expect(
            URLInspector.normalizeForYtDlp("https://music.youtube.com/playlist?list=PL123")
                == "https://music.youtube.com/playlist?list=PL123"
        )
    }
}
