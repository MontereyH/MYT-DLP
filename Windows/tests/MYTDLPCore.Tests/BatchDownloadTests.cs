using MYTDLPCore.Models;
using MYTDLPCore.Services;
using Xunit;

namespace MYTDLPCore.Tests;

public class BatchDownloadTests
{
    private static string MakeTempDir(string prefix)
    {
        var dir = Path.Combine(Path.GetTempPath(), $"mytdlp-test-{prefix}-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        return dir;
    }

    private static void Cleanup(params string[] dirs)
    {
        foreach (var d in dirs)
        {
            if (Directory.Exists(d))
                Directory.Delete(d, recursive: true);
        }
    }

    [Fact]
    public void ParsesMixedSourcesWithSourceSpecificDefaults()
    {
        var settings = new AppSettings
        {
            DefaultYouTubeFormat = OutputFormat.Mkv,
            DefaultYouTubeResolution = VideoResolution.P1080,
            DefaultYouTubeMusicFormat = OutputFormat.Flac,
            DefaultYouTubeMusicBitrate = AudioBitrate.K256
        };

        const string raw = """
            https://www.youtube.com/watch?v=vid001
            https://music.youtube.com/watch?v=song001
            not-a-valid-url
            https://www.youtube.com/watch?v=vid001
            https://music.youtube.com/browse/VLPL_CUSTOM_99
            """;

        var result = BatchBuilder.ParseEntries(raw, settings);

        Assert.Equal(3, result.Entries.Count);
        Assert.Equal(1, result.DuplicateCount);
        Assert.Equal(["not-a-valid-url"], result.InvalidLines);

        var ytEntry = result.Entries[0];
        Assert.Equal(SourceKind.YouTube, ytEntry.SourceKind);
        Assert.Equal(OutputFormat.Mkv, ytEntry.Format);
        Assert.Equal(VideoResolution.P1080, ytEntry.Resolution);
        Assert.False(ytEntry.ShouldExpandAsPlaylist);

        var ytmEntry = result.Entries[1];
        Assert.Equal(SourceKind.YouTubeMusic, ytmEntry.SourceKind);
        Assert.Equal(OutputFormat.Flac, ytmEntry.Format);
        Assert.Equal(AudioBitrate.K256, ytmEntry.Bitrate);
        Assert.False(ytmEntry.ShouldExpandAsPlaylist);

        var ytmPlaylist = result.Entries[2];
        Assert.Equal(SourceKind.YouTubeMusic, ytmPlaylist.SourceKind);
        Assert.True(ytmPlaylist.IsPurePlaylist);
        Assert.True(ytmPlaylist.ShouldExpandAsPlaylist);
        Assert.Equal("https://music.youtube.com/playlist?list=PL_CUSTOM_99", ytmPlaylist.EffectiveUrl);
    }

    [Fact]
    public void DeduplicatesAgainstExistingIncludingNormalizedBrowseUrls()
    {
        var settings = new AppSettings();
        string[] existing =
        [
            "https://music.youtube.com/playlist?list=PL_ABC",
            "https://www.youtube.com/watch?v=abc123"
        ];

        const string raw = """
            https://music.youtube.com/browse/VLPL_ABC
            https://www.youtube.com/watch?v=abc123
            https://youtu.be/newvideo99
            """;

        var result = BatchBuilder.ParseEntries(raw, settings, existing);
        Assert.Single(result.Entries);
        Assert.Equal(2, result.DuplicateCount);
        Assert.Equal("https://youtu.be/newvideo99", result.Entries[0].Url);
    }

    [Fact]
    public void WatchInPlaylistTogglePreservesStripInvariant()
    {
        var settings = new AppSettings();
        const string raw = "https://www.youtube.com/watch?v=abc123&list=PL999&index=3";
        var result = BatchBuilder.ParseEntries(raw, settings);

        Assert.Single(result.Entries);
        var entry = result.Entries[0];
        Assert.True(entry.IsVideoInPlaylist);
        Assert.False(entry.IsPurePlaylist);
        Assert.True(entry.SingleVideoOnly);
        Assert.False(entry.ShouldExpandAsPlaylist);
        Assert.Equal("https://www.youtube.com/watch?v=abc123", entry.EffectiveUrl);

        entry.SingleVideoOnly = false;
        Assert.True(entry.ShouldExpandAsPlaylist);
        Assert.Equal(raw, entry.EffectiveUrl);
    }

    [Fact]
    public void SanitizesValidBatchFolderNamesAndRejectsBlankOrTraversal()
    {
        Assert.Equal("Road Trip 2026", BatchBuilder.SanitizeBatchFolderName("  Road Trip 2026  "));
        Assert.Equal("Mix- Vol 1-2 -Best-", BatchBuilder.SanitizeBatchFolderName("Mix: Vol 1/2 *Best*"));
        Assert.Null(BatchBuilder.SanitizeBatchFolderName(""));
        Assert.Null(BatchBuilder.SanitizeBatchFolderName("   \n\t "));
        Assert.Null(BatchBuilder.SanitizeBatchFolderName("."));
        Assert.Null(BatchBuilder.SanitizeBatchFolderName(".."));
        Assert.Null(BatchBuilder.SanitizeBatchFolderName("..."));
        Assert.Equal("CON-folder", BatchBuilder.SanitizeBatchFolderName("CON"));

        const string baseDir = @"C:\Temp\mytdlp-base";
        Assert.Equal(Path.Combine(baseDir, "Lo-Fi Study"), BatchBuilder.ResolveDestinationFolder(baseDir, "Lo-Fi Study"));
        Assert.Null(BatchBuilder.ResolveDestinationFolder(baseDir, "   "));
    }

    [Fact]
    public async Task EnqueuesMixedBatchIntoNamedFolderWithPerLinkFormats()
    {
        var settingsDir = MakeTempDir("settings");
        var binDir = MakeTempDir("bin");
        var outDir = MakeTempDir("out");

        try
        {
            File.WriteAllText(Path.Combine(binDir, "yt-dlp.exe"), "stub");
            File.WriteAllText(Path.Combine(binDir, "ffmpeg.exe"), "stub");
            File.WriteAllText(Path.Combine(binDir, "ffprobe.exe"), "stub");

            var fakeRunner = new FakeProcessRunner();
            var settingsStore = new SettingsStore(Path.Combine(settingsDir, "settings.json"))
            {
                DownloadDirectoryPath = outDir
            };
            var depManager = new DependencyManager(binDir, fakeRunner);
            var manager = new DownloadManager(settingsStore, depManager, fakeRunner);

            manager.BatchFolderName = "Friday Commute";
            var addResult = manager.AddBatchUrls("""
                https://www.youtube.com/watch?v=videoOne
                https://music.youtube.com/watch?v=trackTwo
                """);
            Assert.Equal(2, addResult.Entries.Count);

            var firstId = manager.BatchEntries[0].Id;
            manager.UpdateBatchFormat(firstId, OutputFormat.Webm);
            manager.UpdateBatchResolution(firstId, VideoResolution.P720);

            var summary = await manager.StartBatchDownloadAsync();
            Assert.NotNull(summary);
            Assert.Equal(2, summary!.QueuedCount);
            Assert.Empty(summary.FailedExpansionUrls);
            Assert.Equal("Friday Commute", summary.FolderName);

            var expectedFolder = Path.Combine(outDir, "Friday Commute");
            Assert.Equal(expectedFolder, summary.DestinationFolder);
            Assert.True(Directory.Exists(expectedFolder));

            Assert.Empty(manager.BatchEntries);
            Assert.Equal(string.Empty, manager.BatchFolderName);

            Assert.Equal(2, manager.Items.Count);
            var videoItem = manager.Items.FirstOrDefault(i => i.Url.Contains("videoOne"));
            var musicItem = manager.Items.FirstOrDefault(i => i.Url.Contains("trackTwo"));

            Assert.NotNull(videoItem);
            Assert.Equal(OutputFormat.Webm, videoItem!.Format);
            Assert.Equal(VideoResolution.P720, videoItem.Resolution);
            Assert.Equal(expectedFolder, videoItem.DestinationFolder);
            Assert.Equal("Friday Commute", videoItem.BatchFolderName);

            Assert.NotNull(musicItem);
            Assert.Equal(OutputFormat.Mp3, musicItem!.Format);
            Assert.Equal(AudioBitrate.K320, musicItem.Bitrate);
            Assert.Equal(expectedFolder, musicItem.DestinationFolder);
            Assert.Equal("Friday Commute", musicItem.BatchFolderName);

            manager.CancelAll();
        }
        finally
        {
            Cleanup(settingsDir, binDir, outDir);
        }
    }

    [Fact]
    public async Task AutoExpandsPlaylistLinksInsideBatchIntoNamedFolder()
    {
        var settingsDir = MakeTempDir("settings");
        var binDir = MakeTempDir("bin");
        var outDir = MakeTempDir("out");

        try
        {
            File.WriteAllText(Path.Combine(binDir, "yt-dlp.exe"), "stub");
            File.WriteAllText(Path.Combine(binDir, "ffmpeg.exe"), "stub");
            File.WriteAllText(Path.Combine(binDir, "ffprobe.exe"), "stub");

            const string ndjson = """
                {"id":"p1","title":"Album Track 1","uploader":"Artist A","duration":200,"webpage_url":"https://music.youtube.com/watch?v=p1","playlist_title":"Ignored Original Title","playlist_index":1}
                {"id":"p2","title":"Album Track 2","uploader":"Artist A","duration":215,"webpage_url":"https://music.youtube.com/watch?v=p2","playlist_title":"Ignored Original Title","playlist_index":2}
                """;

            var fakeRunner = new FakeProcessRunner
            {
                CaptureHandler = (_, _) => new ProcessResult(0, ndjson, "")
            };
            var settingsStore = new SettingsStore(Path.Combine(settingsDir, "settings.json"))
            {
                DownloadDirectoryPath = outDir
            };
            var depManager = new DependencyManager(binDir, fakeRunner);
            var manager = new DownloadManager(settingsStore, depManager, fakeRunner);

            manager.BatchFolderName = "My Custom Album Folder";
            manager.AddBatchUrls("""
                https://www.youtube.com/watch?v=soloVid
                https://music.youtube.com/playlist?list=PL_ALBUM_1
                """);

            var playlistId = manager.BatchEntries[1].Id;
            manager.UpdateBatchFormat(playlistId, OutputFormat.Flac);

            var summary = await manager.StartBatchDownloadAsync();
            Assert.NotNull(summary);
            Assert.Equal(3, summary!.QueuedCount);
            Assert.Empty(summary.FailedExpansionUrls);

            var expectedFolder = Path.Combine(outDir, "My Custom Album Folder");
            Assert.True(Directory.Exists(expectedFolder));
            Assert.Equal(3, manager.Items.Count);

            var expandedTracks = manager.Items.Where(i => i.Title.StartsWith("Album Track")).ToList();
            Assert.Equal(2, expandedTracks.Count);
            foreach (var track in expandedTracks)
            {
                Assert.Equal(OutputFormat.Flac, track.Format);
                Assert.Equal(expectedFolder, track.DestinationFolder);
                Assert.Equal("My Custom Album Folder", track.BatchFolderName);
            }

            manager.CancelAll();
        }
        finally
        {
            Cleanup(settingsDir, binDir, outDir);
        }
    }

    [Fact]
    public async Task RejectsEmptyFolderName()
    {
        var settingsDir = MakeTempDir("settings");
        var binDir = MakeTempDir("bin");

        try
        {
            File.WriteAllText(Path.Combine(binDir, "yt-dlp.exe"), "stub");
            File.WriteAllText(Path.Combine(binDir, "ffmpeg.exe"), "stub");
            File.WriteAllText(Path.Combine(binDir, "ffprobe.exe"), "stub");

            var fakeRunner = new FakeProcessRunner();
            var settingsStore = new SettingsStore(Path.Combine(settingsDir, "settings.json"));
            var depManager = new DependencyManager(binDir, fakeRunner);
            var manager = new DownloadManager(settingsStore, depManager, fakeRunner);

            manager.BatchFolderName = "   ";
            manager.AddBatchUrls("https://www.youtube.com/watch?v=abc");

            var summary = await manager.StartBatchDownloadAsync();
            Assert.Null(summary);
            Assert.NotNull(manager.BatchError);
            Assert.Empty(manager.Items);
            Assert.Single(manager.BatchEntries);
        }
        finally
        {
            Cleanup(settingsDir, binDir);
        }
    }
}
