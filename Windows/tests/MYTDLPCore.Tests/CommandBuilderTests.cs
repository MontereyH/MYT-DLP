using MYTDLPCore.Models;
using MYTDLPCore.Services;
using Xunit;

namespace MYTDLPCore.Tests;

public class CommandBuilderTests
{
    private const string BinDir = @"C:\Temp\mytdlp-bin";
    private const string DestDir = @"C:\Temp\mytdlp-out";
    private const string DenoPath = @"C:\Temp\mytdlp-bin\deno.exe";

    [Fact]
    public void Mp4CommandArgsWith1080pAndMetadata()
    {
        var args = CommandBuilder.DownloadArguments(
            url: "https://www.youtube.com/watch?v=abc",
            format: OutputFormat.Mp4,
            resolution: VideoResolution.P1080,
            bitrate: AudioBitrate.K320,
            destinationFolder: DestDir,
            embedMetadata: true,
            embedThumbnail: true,
            cookieBrowser: BrowserCookieSource.None,
            binDirectory: BinDir,
            denoPath: DenoPath
        );

        Assert.Contains("--merge-output-format", args);
        Assert.Contains("mp4", args);
        Assert.Contains("--remux-video", args);
        Assert.Contains("--embed-metadata", args);
        Assert.Contains("--embed-thumbnail", args);
        Assert.Contains("--convert-thumbnails", args);
        Assert.Contains("jpg", args);
        Assert.Contains("--js-runtimes", args);
        Assert.Contains($"deno:{DenoPath}", args);
        Assert.Contains(args, a => a.Contains("[height<=1080]"));
        Assert.Equal("https://www.youtube.com/watch?v=abc", args[^1]);
    }

    [Fact]
    public void AviRecodeArgsWithoutThumbnailEmbed()
    {
        var args = CommandBuilder.DownloadArguments(
            url: "https://www.youtube.com/watch?v=abc",
            format: OutputFormat.Avi,
            resolution: VideoResolution.Best,
            bitrate: AudioBitrate.K320,
            destinationFolder: DestDir,
            embedMetadata: true,
            embedThumbnail: true,
            cookieBrowser: BrowserCookieSource.Firefox,
            binDirectory: BinDir,
            denoPath: null
        );

        Assert.Contains("--recode-video", args);
        Assert.Contains("avi", args);
        Assert.DoesNotContain("--embed-thumbnail", args);
        Assert.Contains("--cookies-from-browser", args);
        Assert.Contains("firefox", args);
        Assert.DoesNotContain("--js-runtimes", args);
    }

    [Fact]
    public void CookiesFilePassesCookiesFlag()
    {
        var args = CommandBuilder.DownloadArguments(
            url: "https://www.youtube.com/watch?v=abc",
            format: OutputFormat.Mp4,
            resolution: VideoResolution.Best,
            bitrate: AudioBitrate.K320,
            destinationFolder: DestDir,
            embedMetadata: true,
            embedThumbnail: true,
            cookieBrowser: BrowserCookieSource.CookiesFile,
            binDirectory: BinDir,
            denoPath: null,
            cookiesFilePath: @"C:\Users\test\cookies.txt"
        );

        Assert.Contains("--cookies", args);
        Assert.Contains(@"C:\Users\test\cookies.txt", args);
        Assert.DoesNotContain("--cookies-from-browser", args);
    }

    [Fact]
    public void Mp3AudioExtractionArgsWith320K()
    {
        var args = CommandBuilder.DownloadArguments(
            url: "https://music.youtube.com/watch?v=track1",
            format: OutputFormat.Mp3,
            resolution: VideoResolution.Best,
            bitrate: AudioBitrate.K320,
            destinationFolder: DestDir,
            embedMetadata: true,
            embedThumbnail: true,
            cookieBrowser: BrowserCookieSource.None,
            binDirectory: BinDir,
            denoPath: DenoPath
        );

        Assert.Contains("-x", args);
        Assert.Contains("--audio-format", args);
        Assert.Contains("mp3", args);
        Assert.Contains("--audio-quality", args);
        Assert.Contains("320K", args);
        Assert.Contains("--embed-thumbnail", args);
    }

    [Fact]
    public void WavLosslessArgsWithoutBitrateOrThumbnail()
    {
        var args = CommandBuilder.DownloadArguments(
            url: "https://music.youtube.com/watch?v=track1",
            format: OutputFormat.Wav,
            resolution: VideoResolution.Best,
            bitrate: AudioBitrate.K320,
            destinationFolder: DestDir,
            embedMetadata: true,
            embedThumbnail: true,
            cookieBrowser: BrowserCookieSource.None,
            binDirectory: BinDir,
            denoPath: null
        );

        Assert.Contains("--audio-format", args);
        Assert.Contains("wav", args);
        Assert.DoesNotContain("--audio-quality", args);
        Assert.DoesNotContain("--embed-thumbnail", args);
    }

    [Fact]
    public void SanitizesPlaylistFolderNames()
    {
        Assert.Equal("My-Cool-Playlist-Name-", CommandBuilder.SanitizeFolderName("My/Cool:Playlist*Name?  "));
        Assert.Equal("Playlist", CommandBuilder.SanitizeFolderName("   "));
    }

    [Fact]
    public void YtMusicPlaylistInspectionArgsWithoutNoPlaylist()
    {
        const string playlistUrl = "https://music.youtube.com/playlist?list=PL12345";
        var args = CommandBuilder.InspectionArguments(
            urls: [playlistUrl],
            noPlaylist: false,
            cookieBrowser: BrowserCookieSource.None,
            binDirectory: BinDir,
            denoPath: DenoPath
        );

        Assert.DoesNotContain("--no-playlist", args);
        Assert.Contains("--flat-playlist", args);
        Assert.Contains("--dump-json", args);
        Assert.Equal(playlistUrl, args[^1]);
    }
}
