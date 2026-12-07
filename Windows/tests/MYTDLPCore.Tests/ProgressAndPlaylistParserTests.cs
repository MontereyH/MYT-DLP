using MYTDLPCore.Models;
using MYTDLPCore.Services;
using Xunit;

namespace MYTDLPCore.Tests;

public class ProgressAndPlaylistParserTests
{
    [Fact]
    public void ParsesStructuredProgressLine()
    {
        var evt = ProgressParser.Parse("MYTDLP| 42.5%| 3.20MiB/s|00:12| 48.00MiB");
        Assert.Equal(ProgressEventKind.Progress, evt.Kind);
        Assert.Equal(0.425, evt.Progress, precision: 6);
        Assert.Equal("3.20MiB/s", evt.Speed);
        Assert.Equal("00:12", evt.Eta);
        Assert.Equal("48.00MiB", evt.Size);
    }

    [Fact]
    public void ParsesOutputFilePath()
    {
        var evt = ProgressParser.Parse(@"MYTDLP_FILE|C:\Users\test\Downloads\Song [id12345].mp3");
        Assert.Equal(ProgressEventKind.OutputFile, evt.Kind);
        Assert.Equal(@"C:\Users\test\Downloads\Song [id12345].mp3", evt.Text);
    }

    [Fact]
    public void ParsesConvertingStage()
    {
        var evt = ProgressParser.Parse(@"[ExtractAudio] Destination: C:\Temp\song.mp3");
        Assert.Equal(ProgressEventKind.Converting, evt.Kind);
        Assert.Equal(@"[ExtractAudio] Destination: C:\Temp\song.mp3", evt.Text);
    }

    [Fact]
    public void ParsesDestinationTitleWithWindowsPathAndStripsVideoId()
    {
        var evt = ProgressParser.Parse(@"[download] Destination: C:\Users\test\Downloads\My Great Track [dQw4w9WgXcQ].webm");
        Assert.Equal(ProgressEventKind.Title, evt.Kind);
        Assert.Equal("My Great Track", evt.Text);
    }

    [Fact]
    public void ParsesPlaylistNdjson()
    {
        string[] lines =
        [
            """{"id":"vid1","title":"Track One","uploader":"Artist A","duration":215.4,"thumbnail":"https://i.ytimg.com/vi/vid1/hqdefault.jpg","webpage_url":"https://music.youtube.com/watch?v=vid1","playlist_title":"Synth Mix","playlist_index":1}""",
            """{"id":"vid2","title":"Track Two","channel":"Artist B","duration":180,"url":"vid2","playlist_title":"Synth Mix","playlist_index":2}"""
        ];

        var collection = PlaylistJsonParser.Parse(lines, SourceKind.YouTubeMusic, "Fallback");

        Assert.Equal("Synth Mix", collection.Title);
        Assert.True(collection.IsPlaylist);
        Assert.Equal(2, collection.Items.Count);
        Assert.Equal("Track One", collection.Items[0].Title);
        Assert.Equal("3:35", collection.Items[0].FormattedDuration);
        Assert.Equal(SourceKind.YouTubeMusic, collection.Items[0].SourceKind);
        Assert.Equal("https://music.youtube.com/watch?v=vid2", collection.Items[1].WebpageUrl);
        Assert.Equal(2, collection.SelectedCount);
        Assert.Equal(0, collection.SkippedCount);
    }
}
