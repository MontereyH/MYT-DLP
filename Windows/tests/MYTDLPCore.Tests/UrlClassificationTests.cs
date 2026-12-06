using MYTDLPCore.Models;
using Xunit;

namespace MYTDLPCore.Tests;

public class UrlClassificationTests
{
    [Fact]
    public void StandardYouTubeWatch()
    {
        var analysis = UrlInspector.Analyze("https://www.youtube.com/watch?v=dQw4w9WgXcQ");
        Assert.True(analysis.HasValidUrl);
        Assert.Equal(SourceKind.YouTube, analysis.PrimarySourceKind);
        Assert.False(analysis.IsPurePlaylist);
        Assert.False(analysis.IsVideoInPlaylist);
        Assert.False(analysis.IsBatch);
        Assert.False(analysis.RequiresInspectionFor(singleVideoOnly: true));
    }

    [Fact]
    public void ShortYouTubeUrl()
    {
        var analysis = UrlInspector.Analyze("https://youtu.be/dQw4w9WgXcQ");
        Assert.True(analysis.HasValidUrl);
        Assert.Equal(SourceKind.YouTube, analysis.PrimarySourceKind);
        Assert.False(analysis.IsPurePlaylist);
        Assert.False(analysis.IsVideoInPlaylist);
    }

    [Fact]
    public void PureYouTubePlaylist()
    {
        var analysis = UrlInspector.Analyze("https://www.youtube.com/playlist?list=PL1234567890");
        Assert.True(analysis.HasValidUrl);
        Assert.Equal(SourceKind.YouTube, analysis.PrimarySourceKind);
        Assert.True(analysis.IsPurePlaylist);
        Assert.False(analysis.IsVideoInPlaylist);
        Assert.True(analysis.RequiresInspectionFor(singleVideoOnly: true));
    }

    [Fact]
    public void WatchWithListParameterStripsList()
    {
        const string url = "https://www.youtube.com/watch?v=abc123&list=PLxyz&index=3";
        var analysis = UrlInspector.Analyze(url);
        Assert.True(analysis.HasValidUrl);
        Assert.Equal(SourceKind.YouTube, analysis.PrimarySourceKind);
        Assert.True(analysis.IsVideoInPlaylist);
        Assert.False(analysis.RequiresInspectionFor(singleVideoOnly: true));
        Assert.True(analysis.RequiresInspectionFor(singleVideoOnly: false));

        var stripped = UrlInspector.StripPlaylistParameter(url);
        Assert.Equal("https://www.youtube.com/watch?v=abc123", stripped);
    }

    [Fact]
    public void YouTubeMusicDetection()
    {
        var track = UrlInspector.Analyze("https://music.youtube.com/watch?v=song123");
        Assert.Equal(SourceKind.YouTubeMusic, track.PrimarySourceKind);
        Assert.False(track.IsPurePlaylist);

        var playlist = UrlInspector.Analyze("https://music.youtube.com/playlist?list=OLAK5uy_123");
        Assert.Equal(SourceKind.YouTubeMusic, playlist.PrimarySourceKind);
        Assert.True(playlist.IsPurePlaylist);
        Assert.True(playlist.RequiresInspectionFor(singleVideoOnly: true));
    }

    [Fact]
    public void MultiLineBatch()
    {
        const string input = """
            https://music.youtube.com/watch?v=one
            https://music.youtube.com/watch?v=two
            """;
        var analysis = UrlInspector.Analyze(input);
        Assert.Equal(2, analysis.Urls.Count);
        Assert.True(analysis.IsBatch);
        Assert.Equal(SourceKind.YouTubeMusic, analysis.PrimarySourceKind);
        Assert.True(analysis.RequiresInspectionFor(singleVideoOnly: true));
    }

    [Fact]
    public void InvalidUrlsIgnored()
    {
        var analysis = UrlInspector.Analyze("not a url\nftp://example.com/file");
        Assert.False(analysis.HasValidUrl);
        Assert.Empty(analysis.Urls);
    }

    [Fact]
    public void PreservesPurePlaylistParam()
    {
        const string ytMusicPlaylist = "https://music.youtube.com/playlist?list=PL12345";
        const string ytPlaylist = "https://www.youtube.com/playlist?list=PL12345";
        Assert.Equal(ytMusicPlaylist, UrlInspector.StripPlaylistParameter(ytMusicPlaylist));
        Assert.Equal(ytPlaylist, UrlInspector.StripPlaylistParameter(ytPlaylist));
    }

    [Fact]
    public void NormalizesYouTubeMusicBrowseUrls()
    {
        Assert.Equal(
            "https://music.youtube.com/playlist?list=PLAbCd123",
            UrlInspector.NormalizeForYtDlp("https://music.youtube.com/browse/VLPLAbCd123")
        );
        Assert.Equal(
            "https://music.youtube.com/playlist?list=OLAK5uy_xyz",
            UrlInspector.NormalizeForYtDlp("https://music.youtube.com/browse/VLOLAK5uy_xyz")
        );
        Assert.Equal(
            "https://music.youtube.com/playlist?list=LM",
            UrlInspector.NormalizeForYtDlp("https://music.youtube.com/browse/FEmusic_liked_videos")
        );
        Assert.Equal(
            "https://music.youtube.com/playlist?list=PL123",
            UrlInspector.NormalizeForYtDlp("https://music.youtube.com/playlist?list=PL123")
        );
    }
}
