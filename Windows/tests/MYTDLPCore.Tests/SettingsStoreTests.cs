using MYTDLPCore.Models;
using Xunit;

namespace MYTDLPCore.Tests;

public class SettingsStoreTests
{
    private static string MakeTempSettingsFile()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"mytdlp-test-settings-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        return Path.Combine(dir, "settings.json");
    }

    private static void CleanupSettingsFile(string filePath)
    {
        var dir = Path.GetDirectoryName(filePath);
        if (!string.IsNullOrEmpty(dir) && Directory.Exists(dir))
            Directory.Delete(dir, recursive: true);
    }

    [Fact]
    public void DefaultSettingsMatchExpectedValues()
    {
        var path = MakeTempSettingsFile();
        try
        {
            var store = new SettingsStore(path);
            Assert.Equal(OutputFormat.Mp4, store.DefaultYouTubeFormat);
            Assert.Equal(OutputFormat.Mp3, store.DefaultYouTubeMusicFormat);
            Assert.Equal(AudioBitrate.K320, store.DefaultYouTubeMusicBitrate);
            Assert.True(store.EmbedMetadata);
            Assert.True(store.EmbedThumbnail);
            Assert.True(store.CreatePlaylistSubfolder);
            Assert.Equal(2, store.MaxConcurrentDownloads);
            Assert.Equal(BrowserCookieSource.None, store.CookieBrowser);
        }
        finally
        {
            CleanupSettingsFile(path);
        }
    }

    [Fact]
    public void PersistsChangesAndClampsMaxConcurrentDownloads()
    {
        var path = MakeTempSettingsFile();
        try
        {
            var store = new SettingsStore(path);
            store.DefaultYouTubeFormat = OutputFormat.Mkv;
            store.DefaultYouTubeMusicFormat = OutputFormat.Flac;
            store.MaxConcurrentDownloads = 99;
            store.CookieBrowser = BrowserCookieSource.CookiesFile;
            store.CookiesFilePath = @"C:\Users\test\cookies.txt";

            var reloaded = new SettingsStore(path);
            Assert.Equal(OutputFormat.Mkv, reloaded.DefaultYouTubeFormat);
            Assert.Equal(OutputFormat.Flac, reloaded.DefaultYouTubeMusicFormat);
            Assert.Equal(4, reloaded.MaxConcurrentDownloads);
            Assert.Equal(BrowserCookieSource.CookiesFile, reloaded.CookieBrowser);
            Assert.Equal(@"C:\Users\test\cookies.txt", reloaded.CookiesFilePath);
        }
        finally
        {
            CleanupSettingsFile(path);
        }
    }

    [Fact]
    public void DecodesPartialSettingsJsonWithDefaults()
    {
        var path = MakeTempSettingsFile();
        try
        {
            File.WriteAllText(path, """
            {
              "DownloadDirectoryPath": "C:\\Temp\\custom-downloads",
              "DefaultYouTubeFormat": "Webm",
              "DefaultYouTubeResolution": "P1080",
              "DefaultYouTubeMusicFormat": "Opus",
              "DefaultYouTubeMusicBitrate": "K256",
              "EmbedMetadata": false,
              "EmbedThumbnail": true,
              "CreatePlaylistSubfolder": false,
              "MaxConcurrentDownloads": 3,
              "CookieBrowser": "Firefox"
            }
            """);

            var reloaded = new SettingsStore(path);
            Assert.Equal(@"C:\Temp\custom-downloads", reloaded.DownloadDirectoryPath);
            Assert.Equal(OutputFormat.Webm, reloaded.DefaultYouTubeFormat);
            Assert.Equal(OutputFormat.Opus, reloaded.DefaultYouTubeMusicFormat);
            Assert.Equal(BrowserCookieSource.Firefox, reloaded.CookieBrowser);
            Assert.Equal(3, reloaded.MaxConcurrentDownloads);
            Assert.Equal(string.Empty, reloaded.CookiesFilePath);
        }
        finally
        {
            CleanupSettingsFile(path);
        }
    }
}
