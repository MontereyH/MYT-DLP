using System.ComponentModel;
using System.Runtime.CompilerServices;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace MYTDLPCore.Models;

public sealed class AppSettings : IEquatable<AppSettings>
{
    public string DownloadDirectoryPath { get; set; } = DefaultDownloadDirectory;
    public OutputFormat DefaultYouTubeFormat { get; set; } = OutputFormat.Mp4;
    public VideoResolution DefaultYouTubeResolution { get; set; } = VideoResolution.Best;
    public OutputFormat DefaultYouTubeMusicFormat { get; set; } = OutputFormat.Mp3;
    public AudioBitrate DefaultYouTubeMusicBitrate { get; set; } = AudioBitrate.K320;
    public bool EmbedMetadata { get; set; } = true;
    public bool EmbedThumbnail { get; set; } = true;
    public bool CreatePlaylistSubfolder { get; set; } = true;

    private int _maxConcurrentDownloads = 2;
    public int MaxConcurrentDownloads
    {
        get => _maxConcurrentDownloads;
        set => _maxConcurrentDownloads = Math.Clamp(value, 1, 4);
    }

    public BrowserCookieSource CookieBrowser { get; set; } = BrowserCookieSource.None;
    public string CookiesFilePath { get; set; } = string.Empty;

    public static string DefaultDownloadDirectory
    {
        get
        {
            var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            return Path.Combine(home, "Downloads", "MYT-DLP");
        }
    }

    public static string DefaultAppDataDirectory
    {
        get
        {
            var localAppData = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            return Path.Combine(localAppData, "MYT-DLP");
        }
    }

    [JsonIgnore]
    public string ResolvedDownloadDirectory => ExpandPath(DownloadDirectoryPath);

    public static string ExpandPath(string rawPath)
    {
        if (string.IsNullOrWhiteSpace(rawPath))
            return DefaultDownloadDirectory;

        var expanded = Environment.ExpandEnvironmentVariables(rawPath.Trim());
        if (expanded.StartsWith("~\\", StringComparison.Ordinal) || expanded.StartsWith("~/", StringComparison.Ordinal))
        {
            var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            expanded = Path.Combine(home, expanded[2..]);
        }
        return expanded;
    }

    public AppSettings Clone() => new()
    {
        DownloadDirectoryPath = DownloadDirectoryPath,
        DefaultYouTubeFormat = DefaultYouTubeFormat,
        DefaultYouTubeResolution = DefaultYouTubeResolution,
        DefaultYouTubeMusicFormat = DefaultYouTubeMusicFormat,
        DefaultYouTubeMusicBitrate = DefaultYouTubeMusicBitrate,
        EmbedMetadata = EmbedMetadata,
        EmbedThumbnail = EmbedThumbnail,
        CreatePlaylistSubfolder = CreatePlaylistSubfolder,
        MaxConcurrentDownloads = MaxConcurrentDownloads,
        CookieBrowser = CookieBrowser,
        CookiesFilePath = CookiesFilePath
    };

    public bool Equals(AppSettings? other)
    {
        if (other is null) return false;
        return DownloadDirectoryPath == other.DownloadDirectoryPath
            && DefaultYouTubeFormat == other.DefaultYouTubeFormat
            && DefaultYouTubeResolution == other.DefaultYouTubeResolution
            && DefaultYouTubeMusicFormat == other.DefaultYouTubeMusicFormat
            && DefaultYouTubeMusicBitrate == other.DefaultYouTubeMusicBitrate
            && EmbedMetadata == other.EmbedMetadata
            && EmbedThumbnail == other.EmbedThumbnail
            && CreatePlaylistSubfolder == other.CreatePlaylistSubfolder
            && MaxConcurrentDownloads == other.MaxConcurrentDownloads
            && CookieBrowser == other.CookieBrowser
            && CookiesFilePath == other.CookiesFilePath;
    }

    public override bool Equals(object? obj) => Equals(obj as AppSettings);

    public override int GetHashCode()
    {
        var hc = new HashCode();
        hc.Add(DownloadDirectoryPath);
        hc.Add(DefaultYouTubeFormat);
        hc.Add(DefaultYouTubeResolution);
        hc.Add(DefaultYouTubeMusicFormat);
        hc.Add(DefaultYouTubeMusicBitrate);
        hc.Add(EmbedMetadata);
        hc.Add(EmbedThumbnail);
        hc.Add(CreatePlaylistSubfolder);
        hc.Add(MaxConcurrentDownloads);
        hc.Add(CookieBrowser);
        hc.Add(CookiesFilePath);
        return hc.ToHashCode();
    }
}

public sealed class SettingsStore : INotifyPropertyChanged
{
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        PropertyNameCaseInsensitive = true,
        Converters = { new JsonStringEnumConverter() }
    };

    private readonly string _settingsFilePath;
    private AppSettings _settings;

    public event PropertyChangedEventHandler? PropertyChanged;
    public event EventHandler? SettingsChanged;

    public SettingsStore(string? settingsFilePath = null)
    {
        _settingsFilePath = settingsFilePath
            ?? Path.Combine(AppSettings.DefaultAppDataDirectory, "settings.json");

        _settings = LoadFromDisk() ?? new AppSettings();
    }

    public string SettingsFilePath => _settingsFilePath;

    public AppSettings Settings => _settings;

    public string DownloadDirectoryPath
    {
        get => _settings.DownloadDirectoryPath;
        set => Update(s => s.DownloadDirectoryPath = value, nameof(DownloadDirectoryPath));
    }

    public OutputFormat DefaultYouTubeFormat
    {
        get => _settings.DefaultYouTubeFormat;
        set => Update(s => s.DefaultYouTubeFormat = value, nameof(DefaultYouTubeFormat));
    }

    public VideoResolution DefaultYouTubeResolution
    {
        get => _settings.DefaultYouTubeResolution;
        set => Update(s => s.DefaultYouTubeResolution = value, nameof(DefaultYouTubeResolution));
    }

    public OutputFormat DefaultYouTubeMusicFormat
    {
        get => _settings.DefaultYouTubeMusicFormat;
        set => Update(s => s.DefaultYouTubeMusicFormat = value, nameof(DefaultYouTubeMusicFormat));
    }

    public AudioBitrate DefaultYouTubeMusicBitrate
    {
        get => _settings.DefaultYouTubeMusicBitrate;
        set => Update(s => s.DefaultYouTubeMusicBitrate = value, nameof(DefaultYouTubeMusicBitrate));
    }

    public bool EmbedMetadata
    {
        get => _settings.EmbedMetadata;
        set => Update(s => s.EmbedMetadata = value, nameof(EmbedMetadata));
    }

    public bool EmbedThumbnail
    {
        get => _settings.EmbedThumbnail;
        set => Update(s => s.EmbedThumbnail = value, nameof(EmbedThumbnail));
    }

    public bool CreatePlaylistSubfolder
    {
        get => _settings.CreatePlaylistSubfolder;
        set => Update(s => s.CreatePlaylistSubfolder = value, nameof(CreatePlaylistSubfolder));
    }

    public int MaxConcurrentDownloads
    {
        get => _settings.MaxConcurrentDownloads;
        set => Update(s => s.MaxConcurrentDownloads = Math.Clamp(value, 1, 4), nameof(MaxConcurrentDownloads));
    }

    public BrowserCookieSource CookieBrowser
    {
        get => _settings.CookieBrowser;
        set => Update(s => s.CookieBrowser = value, nameof(CookieBrowser));
    }

    public string CookiesFilePath
    {
        get => _settings.CookiesFilePath;
        set => Update(s => s.CookiesFilePath = value ?? string.Empty, nameof(CookiesFilePath));
    }

    public void ResetDownloadDirectory()
    {
        DownloadDirectoryPath = AppSettings.DefaultDownloadDirectory;
    }

    public void EnsureDownloadDirectoryExists()
    {
        Directory.CreateDirectory(_settings.ResolvedDownloadDirectory);
    }

    private void Update(Action<AppSettings> mutate, [CallerMemberName] string? propertyName = null)
    {
        mutate(_settings);
        SaveToDisk();
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(nameof(Settings)));
        SettingsChanged?.Invoke(this, EventArgs.Empty);
    }

    private AppSettings? LoadFromDisk()
    {
        try
        {
            if (!File.Exists(_settingsFilePath))
                return null;

            var json = File.ReadAllText(_settingsFilePath);
            var decoded = JsonSerializer.Deserialize<AppSettings>(json, JsonOptions);
            if (decoded is null)
                return null;

            if (string.IsNullOrWhiteSpace(decoded.DownloadDirectoryPath))
                decoded.DownloadDirectoryPath = AppSettings.DefaultDownloadDirectory;
            decoded.MaxConcurrentDownloads = Math.Clamp(decoded.MaxConcurrentDownloads, 1, 4);
            decoded.CookiesFilePath ??= string.Empty;
            return decoded;
        }
        catch
        {
            return null;
        }
    }

    private void SaveToDisk()
    {
        try
        {
            var dir = Path.GetDirectoryName(_settingsFilePath);
            if (!string.IsNullOrEmpty(dir))
                Directory.CreateDirectory(dir);

            var json = JsonSerializer.Serialize(_settings, JsonOptions);
            File.WriteAllText(_settingsFilePath, json);
        }
        catch
        {
            // Ignore write errors on read-only paths
        }
    }
}
