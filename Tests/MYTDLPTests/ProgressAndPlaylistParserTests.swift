import Testing
@testable import MYTDLPCore

@Suite("Progress and Playlist Parser Tests")
struct ProgressAndPlaylistParserTests {
    @Test("Parses structured MYTDLP progress line")
    func parsesProgressLine() {
        let event = ProgressParser.parse(line: "MYTDLP| 42.5%| 3.20MiB/s|00:12| 48.00MiB")
        #expect(event == .progress(0.425, speed: "3.20MiB/s", eta: "00:12", size: "48.00MiB"))
    }

    @Test("Parses MYTDLP_FILE output path")
    func parsesOutputFile() {
        let event = ProgressParser.parse(line: "MYTDLP_FILE|/Users/test/Downloads/Song [id123].mp3")
        #expect(event == .outputFile("/Users/test/Downloads/Song [id123].mp3"))
    }

    @Test("Parses post-processing converting markers")
    func parsesConvertingStage() {
        let event = ProgressParser.parse(line: "[ExtractAudio] Destination: /tmp/song.mp3")
        #expect(event == .converting("[ExtractAudio] Destination: /tmp/song.mp3"))
    }

    @Test("Parses NDJSON playlist entries")
    func parsesPlaylistJSON() {
        let lines = [
            #"{"id":"vid1","title":"Track One","uploader":"Artist A","duration":215.4,"thumbnail":"https://i.ytimg.com/vi/vid1/hqdefault.jpg","webpage_url":"https://music.youtube.com/watch?v=vid1","playlist_title":"Synth Mix","playlist_index":1}"#,
            #"{"id":"vid2","title":"Track Two","channel":"Artist B","duration":180,"url":"vid2","playlist_title":"Synth Mix","playlist_index":2}"#
        ]

        let collection = PlaylistJSONParser.parse(
            ndjsonLines: lines,
            fallbackSourceKind: .youtubeMusic,
            fallbackTitle: "Fallback"
        )

        #expect(collection.title == "Synth Mix")
        #expect(collection.isPlaylist)
        #expect(collection.items.count == 2)
        #expect(collection.items[0].title == "Track One")
        #expect(collection.items[0].formattedDuration == "3:35")
        #expect(collection.items[0].sourceKind == .youtubeMusic)
        #expect(collection.items[1].webpageURL == "https://music.youtube.com/watch?v=vid2")
        #expect(collection.selectedCount == 2)
        #expect(collection.skippedCount == 0)
    }
}
