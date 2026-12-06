using System.Collections.ObjectModel;
using System.ComponentModel;
using System.IO.Compression;
using System.Net.Http.Headers;
using System.Runtime.CompilerServices;
using System.Text.Json;
using System.Text.Json.Serialization;
using MYTDLPCore.Models;

namespace MYTDLPCore.Services;

public enum ManagedToolId
{
    YtDlp,
    Ffmpeg,
    Deno
}

public static class ManagedToolIdExtensions
{
    public static readonly ManagedToolId[] AllTools =
    [
        ManagedToolId.YtDlp,
        ManagedToolId.Ffmpeg,
        ManagedToolId.Deno
    ];

    public static string DisplayName(this ManagedToolId id) => id switch
    {
        ManagedToolId.YtDlp => "yt-dlp",
        ManagedToolId.Ffmpeg => "ffmpeg + ffprobe",
        ManagedToolId.Deno => "deno (JS Runtime)",
        _ => id.ToString()
    };

    public static string Subtitle(this ManagedToolId id) => id switch
    {
        ManagedToolId.YtDlp => "Core YouTube & YT Music downloader",
        ManagedToolId.Ffmpeg => "Media muxing, conversion & cover art",
        ManagedToolId.Deno => "JavaScript runtime for YouTube extraction",
        _ => string.Empty
    };

    public static bool IsRequired(this ManagedToolId id) =>
        id is ManagedToolId.YtDlp or ManagedToolId.Ffmpeg;
}

public sealed class DependencyInfo : INotifyPropertyChanged
{
    public ManagedToolId Id { get; }
    public string DisplayName => Id.DisplayName();
    public string DisplayNameUpper => Id.DisplayName().ToUpperInvariant();
    public string Subtitle => Id.Subtitle();
    public bool IsRequired => Id.IsRequired();

    private bool _isInstalled;
    public bool IsInstalled
    {
        get => _isInstalled;
        set
        {
            if (SetField(ref _isInstalled, value))
            {
                OnPropertyChanged(nameof(ActionButtonTitle));
                OnPropertyChanged(nameof(MissingBadgeText));
            }
        }
    }

    private string? _installedVersion;
    public string? InstalledVersion
    {
        get => _installedVersion;
        set
        {
            if (SetField(ref _installedVersion, value))
                OnPropertyChanged(nameof(InstalledBadgeText));
        }
    }

    private string? _latestVersion;
    public string? LatestVersion
    {
        get => _latestVersion;
        set
        {
            if (SetField(ref _latestVersion, value))
                OnPropertyChanged(nameof(LatestBadgeText));
        }
    }

    private bool _updateAvailable;
    public bool UpdateAvailable
    {
        get => _updateAvailable;
        set
        {
            if (SetField(ref _updateAvailable, value))
                OnPropertyChanged(nameof(ActionButtonTitle));
        }
    }

    private bool _isWorking;
    public bool IsWorking
    {
        get => _isWorking;
        set
        {
            if (SetField(ref _isWorking, value))
                OnPropertyChanged(nameof(ActionButtonTitle));
        }
    }

    private double _progress;
    public double Progress
    {
        get => _progress;
        set => SetField(ref _progress, Math.Clamp(value, 0, 1));
    }

    private string _statusMessage = "Not checked";
    public string StatusMessage
    {
        get => _statusMessage;
        set => SetField(ref _statusMessage, value);
    }

    public string InstalledBadgeText => InstalledVersion ?? "INSTALLED";
    public string MissingBadgeText => IsRequired ? "MISSING (REQUIRED)" : "NOT INSTALLED";
    public string LatestBadgeText => LatestVersion is not null ? $"LATEST: {LatestVersion}" : string.Empty;

    public string ActionButtonTitle
    {
        get
        {
            if (IsWorking) return "WORKING...";
            if (!IsInstalled) return "INSTALL";
            if (UpdateAvailable) return "UPDATE";
            return "REINSTALL / UPDATE";
        }
    }

    public event PropertyChangedEventHandler? PropertyChanged;

    public DependencyInfo(ManagedToolId id, bool isInstalled = false, string statusMessage = "Not checked")
    {
        Id = id;
        _isInstalled = isInstalled;
        _statusMessage = statusMessage;
    }

    private bool SetField<T>(ref T field, T value, [CallerMemberName] string? propertyName = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
            return false;
        field = value;
        OnPropertyChanged(propertyName);
        return true;
    }

    private void OnPropertyChanged([CallerMemberName] string? propertyName = null) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
}

public sealed class DependencyManager : INotifyPropertyChanged
{
    private const string YtDlpDownloadUrl = "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe";
    private const string FfmpegZipDownloadUrl = "https://github.com/yt-dlp/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-win64-gpl.zip";
    private const string DenoZipDownloadUrl = "https://github.com/denoland/deno/releases/latest/download/deno-x86_64-pc-windows-msvc.zip";

    private sealed class GitHubReleaseResponse
    {
        [JsonPropertyName("tag_name")]
        public string? TagName { get; set; }
    }

    private readonly IProcessRunner _processRunner;
    private readonly HttpClient _httpClient;
    private readonly SynchronizationContext? _syncContext;
    private readonly Action<Action>? _customDispatch;
    private readonly Dictionary<ManagedToolId, DependencyInfo> _tools;

    public string BinDirectory { get; }
    public string YtDlpPath => Path.Combine(BinDirectory, "yt-dlp.exe");
    public string FfmpegPath => Path.Combine(BinDirectory, "ffmpeg.exe");
    public string FfprobePath => Path.Combine(BinDirectory, "ffprobe.exe");
    public string DenoPath => Path.Combine(BinDirectory, "deno.exe");

    public ObservableCollection<DependencyInfo> ToolList { get; } = [];
    public ObservableCollection<string> InstallLogs { get; } = [];

    private bool _isBusy;
    public bool IsBusy
    {
        get => _isBusy;
        private set => SetField(ref _isBusy, value);
    }

    private bool _isCheckingUpdates;
    public bool IsCheckingUpdates
    {
        get => _isCheckingUpdates;
        private set => SetField(ref _isCheckingUpdates, value);
    }

    private bool _hasCompletedInitialCheck;
    public bool HasCompletedInitialCheck
    {
        get => _hasCompletedInitialCheck;
        private set
        {
            if (SetField(ref _hasCompletedInitialCheck, value))
                NotifyDerivedState();
        }
    }

    private bool _isReadyToPromptInstall;
    public bool IsReadyToPromptInstall
    {
        get => _isReadyToPromptInstall;
        private set
        {
            if (SetField(ref _isReadyToPromptInstall, value))
                NotifyDerivedState();
        }
    }

    private string? _lastError;
    public string? LastError
    {
        get => _lastError;
        private set => SetField(ref _lastError, value);
    }

    public bool AreCoreDependenciesReady =>
        Info(ManagedToolId.YtDlp).IsInstalled && Info(ManagedToolId.Ffmpeg).IsInstalled;

    public bool ShouldShowInstallPrompt =>
        HasCompletedInitialCheck && IsReadyToPromptInstall && !AreCoreDependenciesReady;

    public bool AnyUpdateAvailable =>
        _tools.Values.Any(t => t.UpdateAvailable);

    public string InstallLogText => string.Join(Environment.NewLine, InstallLogs);

    public event PropertyChangedEventHandler? PropertyChanged;

    public DependencyManager(
        string? binDirectory = null,
        IProcessRunner? processRunner = null,
        HttpClient? httpClient = null,
        Action<Action>? dispatch = null)
    {
        BinDirectory = binDirectory ?? Path.Combine(AppSettings.DefaultAppDataDirectory, "bin");
        _processRunner = processRunner ?? ProcessRunner.Default;
        _httpClient = httpClient ?? CreateDefaultHttpClient();
        _customDispatch = dispatch;
        _syncContext = dispatch is null ? SynchronizationContext.Current : null;

        var hasYtDlp = File.Exists(YtDlpPath);
        var hasFfmpeg = File.Exists(FfmpegPath) && File.Exists(FfprobePath);
        var hasDeno = File.Exists(DenoPath);

        _tools = new Dictionary<ManagedToolId, DependencyInfo>
        {
            [ManagedToolId.YtDlp] = new(ManagedToolId.YtDlp, hasYtDlp, hasYtDlp ? "Checking version..." : "Checking..."),
            [ManagedToolId.Ffmpeg] = new(ManagedToolId.Ffmpeg, hasFfmpeg, hasFfmpeg ? "Checking version..." : "Checking..."),
            [ManagedToolId.Deno] = new(ManagedToolId.Deno, hasDeno, hasDeno ? "Checking version..." : "Checking...")
        };

        foreach (var id in ManagedToolIdExtensions.AllTools)
        {
            ToolList.Add(_tools[id]);
        }
    }

    public DependencyInfo Info(ManagedToolId id) => _tools[id];

    public async Task WaitForInstallPromptGracePeriodAsync(TimeSpan? delay = null, CancellationToken cancellationToken = default)
    {
        try
        {
            await Task.Delay(delay ?? TimeSpan.FromMilliseconds(1500), cancellationToken).ConfigureAwait(false);
        }
        catch (OperationCanceledException)
        {
            return;
        }

        await DispatchAsync(() => IsReadyToPromptInstall = true).ConfigureAwait(false);
    }

    public async Task RefreshStatusAsync()
    {
        try
        {
            Directory.CreateDirectory(BinDirectory);
        }
        catch
        {
            // Ignore directory creation errors during status check
        }

        // yt-dlp
        if (File.Exists(YtDlpPath))
        {
            var ver = await ReadVersionAsync(YtDlpPath, ["--version"]).ConfigureAwait(false);
            _dispatch(() =>
            {
                var entry = Info(ManagedToolId.YtDlp);
                entry.IsInstalled = true;
                entry.InstalledVersion = ver;
                entry.StatusMessage = ver is not null ? $"Installed ({ver})" : "Installed";
                if (entry.LatestVersion is not null && ver is not null)
                    entry.UpdateAvailable = NormalizeVersion(ver) != NormalizeVersion(entry.LatestVersion);
            });
        }
        else
        {
            _dispatch(() =>
            {
                var entry = Info(ManagedToolId.YtDlp);
                entry.IsInstalled = false;
                entry.InstalledVersion = null;
                entry.UpdateAvailable = false;
                entry.StatusMessage = "Not installed";
            });
        }

        // ffmpeg + ffprobe
        var hasFfmpeg = File.Exists(FfmpegPath);
        var hasFfprobe = File.Exists(FfprobePath);
        if (hasFfmpeg && hasFfprobe)
        {
            var ver = await ReadFfmpegVersionAsync().ConfigureAwait(false);
            _dispatch(() =>
            {
                var entry = Info(ManagedToolId.Ffmpeg);
                entry.IsInstalled = true;
                entry.InstalledVersion = ver;
                entry.StatusMessage = ver is not null ? $"Installed ({ver})" : "Installed";
            });
        }
        else
        {
            _dispatch(() =>
            {
                var entry = Info(ManagedToolId.Ffmpeg);
                entry.IsInstalled = false;
                entry.InstalledVersion = null;
                entry.UpdateAvailable = false;
                entry.StatusMessage = hasFfmpeg ? "Missing ffprobe.exe" : "Not installed";
            });
        }

        // deno
        if (File.Exists(DenoPath))
        {
            var ver = await ReadDenoVersionAsync().ConfigureAwait(false);
            _dispatch(() =>
            {
                var entry = Info(ManagedToolId.Deno);
                entry.IsInstalled = true;
                entry.InstalledVersion = ver;
                entry.StatusMessage = ver is not null ? $"Installed ({ver})" : "Installed";
                if (entry.LatestVersion is not null && ver is not null)
                    entry.UpdateAvailable = NormalizeVersion(ver) != NormalizeVersion(entry.LatestVersion);
            });
        }
        else
        {
            _dispatch(() =>
            {
                var entry = Info(ManagedToolId.Deno);
                entry.IsInstalled = false;
                entry.InstalledVersion = null;
                entry.UpdateAvailable = false;
                entry.StatusMessage = "Not installed (recommended)";
            });
        }

        await DispatchAsync(() =>
        {
            HasCompletedInitialCheck = true;
            NotifyDerivedState();
        }).ConfigureAwait(false);
    }

    public async Task CheckLatestVersionsAsync()
    {
        _dispatch(() => IsCheckingUpdates = true);
        try
        {
            var ytLatest = await FetchLatestGitHubTagAsync("yt-dlp/yt-dlp").ConfigureAwait(false);
            if (ytLatest is not null)
            {
                _dispatch(() =>
                {
                    var entry = Info(ManagedToolId.YtDlp);
                    entry.LatestVersion = ytLatest;
                    if (entry.InstalledVersion is not null)
                        entry.UpdateAvailable = NormalizeVersion(entry.InstalledVersion) != NormalizeVersion(ytLatest);
                });
            }

            var denoLatest = await FetchLatestGitHubTagAsync("denoland/deno").ConfigureAwait(false);
            if (denoLatest is not null)
            {
                _dispatch(() =>
                {
                    var entry = Info(ManagedToolId.Deno);
                    entry.LatestVersion = denoLatest;
                    if (entry.InstalledVersion is not null)
                        entry.UpdateAvailable = NormalizeVersion(entry.InstalledVersion) != NormalizeVersion(denoLatest);
                });
            }
        }
        finally
        {
            await DispatchAsync(() =>
            {
                IsCheckingUpdates = false;
                NotifyDerivedState();
            }).ConfigureAwait(false);
        }
    }

    public async Task InstallOrUpdateAllAsync()
    {
        if (IsBusy) return;
        _dispatch(() =>
        {
            IsBusy = true;
            LastError = null;
            AppendLog("Starting full dependency install/update...");
        });

        try
        {
            await PerformInstallYtDlpAsync().ConfigureAwait(false);
            await PerformInstallFfmpegAsync().ConfigureAwait(false);
            await PerformInstallDenoAsync().ConfigureAwait(false);
            await RefreshStatusAsync().ConfigureAwait(false);
            await CheckLatestVersionsAsync().ConfigureAwait(false);
            _dispatch(() => AppendLog("All dependency tasks finished."));
        }
        finally
        {
            await DispatchAsync(() =>
            {
                IsBusy = false;
                NotifyDerivedState();
            }).ConfigureAwait(false);
        }
    }

    public async Task InstallOrUpdateAsync(ManagedToolId id)
    {
        if (IsBusy) return;
        await DispatchAsync(() =>
        {
            IsBusy = true;
            LastError = null;
        }).ConfigureAwait(false);

        try
        {
            switch (id)
            {
                case ManagedToolId.YtDlp:
                    await PerformInstallYtDlpAsync().ConfigureAwait(false);
                    break;
                case ManagedToolId.Ffmpeg:
                    await PerformInstallFfmpegAsync().ConfigureAwait(false);
                    break;
                case ManagedToolId.Deno:
                    await PerformInstallDenoAsync().ConfigureAwait(false);
                    break;
            }

            await RefreshStatusAsync().ConfigureAwait(false);
            await CheckLatestVersionsAsync().ConfigureAwait(false);
        }
        finally
        {
            await DispatchAsync(() =>
            {
                IsBusy = false;
                NotifyDerivedState();
            }).ConfigureAwait(false);
        }
    }

    public void ClearLogs()
    {
        _dispatch(() =>
        {
            InstallLogs.Clear();
            OnPropertyChanged(nameof(InstallLogText));
        });
    }

    // MARK: - Individual Installers

    private async Task PerformInstallYtDlpAsync()
    {
        SetToolWorking(ManagedToolId.YtDlp, 0, "Downloading yt-dlp.exe...");
        _dispatch(() => AppendLog("Downloading yt-dlp.exe from GitHub Releases..."));

        string? downloadedFile = null;
        try
        {
            Directory.CreateDirectory(BinDirectory);
            downloadedFile = await DownloadFileAsync(YtDlpDownloadUrl, ManagedToolId.YtDlp, scale: 0.9, offset: 0.0).ConfigureAwait(false);

            SetToolWorking(ManagedToolId.YtDlp, 0.94, "Installing yt-dlp.exe...");
            InstallBinary(downloadedFile, YtDlpPath);
            _dispatch(() => AppendLog($"Installed yt-dlp.exe to {YtDlpPath}"));
            FinishToolWorking(ManagedToolId.YtDlp, "Installed");
        }
        catch (Exception ex)
        {
            var msg = $"yt-dlp install failed: {ex.Message}";
            _dispatch(() =>
            {
                LastError = msg;
                AppendLog($"ERROR: {msg}");
            });
            FinishToolWorking(ManagedToolId.YtDlp, "Install failed");
        }
        finally
        {
            TryDeleteFile(downloadedFile);
        }
    }

    private async Task PerformInstallFfmpegAsync()
    {
        SetToolWorking(ManagedToolId.Ffmpeg, 0, "Downloading static ffmpeg + ffprobe...");
        _dispatch(() => AppendLog("Downloading static Windows ffmpeg & ffprobe from yt-dlp/FFmpeg-Builds..."));

        string? zipFile = null;
        try
        {
            Directory.CreateDirectory(BinDirectory);
            zipFile = await DownloadFileAsync(FfmpegZipDownloadUrl, ManagedToolId.Ffmpeg, scale: 0.82, offset: 0.0).ConfigureAwait(false);

            SetToolWorking(ManagedToolId.Ffmpeg, 0.88, "Extracting ffmpeg.exe & ffprobe.exe...");
            ExtractBinariesFromZip(zipFile, new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
            {
                ["ffmpeg.exe"] = FfmpegPath,
                ["ffprobe.exe"] = FfprobePath
            });

            _dispatch(() =>
            {
                AppendLog($"Installed ffmpeg.exe to {FfmpegPath}");
                AppendLog($"Installed ffprobe.exe to {FfprobePath}");
            });
            FinishToolWorking(ManagedToolId.Ffmpeg, "Installed");
        }
        catch (Exception ex)
        {
            var msg = $"ffmpeg install failed: {ex.Message}";
            _dispatch(() =>
            {
                LastError = msg;
                AppendLog($"ERROR: {msg}");
            });
            FinishToolWorking(ManagedToolId.Ffmpeg, "Install failed");
        }
        finally
        {
            TryDeleteFile(zipFile);
        }
    }

    private async Task PerformInstallDenoAsync()
    {
        SetToolWorking(ManagedToolId.Deno, 0, "Downloading deno runtime...");
        _dispatch(() => AppendLog("Downloading deno (x86_64 Windows) from GitHub Releases..."));

        string? zipFile = null;
        try
        {
            Directory.CreateDirectory(BinDirectory);
            zipFile = await DownloadFileAsync(DenoZipDownloadUrl, ManagedToolId.Deno, scale: 0.85, offset: 0.0).ConfigureAwait(false);

            SetToolWorking(ManagedToolId.Deno, 0.9, "Extracting deno.exe...");
            ExtractBinariesFromZip(zipFile, new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
            {
                ["deno.exe"] = DenoPath
            });

            _dispatch(() => AppendLog($"Installed deno.exe to {DenoPath}"));
            FinishToolWorking(ManagedToolId.Deno, "Installed");
        }
        catch (Exception ex)
        {
            var msg = $"deno install failed: {ex.Message}";
            _dispatch(() =>
            {
                LastError = msg;
                AppendLog($"ERROR: {msg}");
            });
            FinishToolWorking(ManagedToolId.Deno, "Install failed");
        }
        finally
        {
            TryDeleteFile(zipFile);
        }
    }

    // MARK: - Helpers

    private async Task<string> DownloadFileAsync(string url, ManagedToolId tool, double scale, double offset)
    {
        using var response = await _httpClient.GetAsync(url, HttpCompletionOption.ResponseHeadersRead).ConfigureAwait(false);
        response.EnsureSuccessStatusCode();

        var totalBytes = response.Content.Headers.ContentLength ?? -1L;
        var tempFile = Path.Combine(Path.GetTempPath(), $"mytdlp-dl-{Guid.NewGuid():N}.tmp");

        await using var sourceStream = await response.Content.ReadAsStreamAsync().ConfigureAwait(false);
        await using var fileStream = new FileStream(tempFile, FileMode.Create, FileAccess.Write, FileShare.None, 81920, useAsync: true);

        var buffer = new byte[81920];
        long totalRead = 0;
        var lastReported = 0.0;

        while (true)
        {
            var read = await sourceStream.ReadAsync(buffer.AsMemory(0, buffer.Length)).ConfigureAwait(false);
            if (read == 0)
                break;

            await fileStream.WriteAsync(buffer.AsMemory(0, read)).ConfigureAwait(false);
            totalRead += read;

            if (totalBytes > 0)
            {
                var ratio = Math.Clamp((double)totalRead / totalBytes, 0, 1);
                var progress = Math.Min(offset + ratio * scale, 0.98);
                if (progress - lastReported >= 0.01 || ratio >= 0.999)
                {
                    lastReported = progress;
                    _dispatch(() =>
                    {
                        var entry = Info(tool);
                        if (entry.IsWorking)
                            entry.Progress = progress;
                    });
                }
            }
        }

        return tempFile;
    }

    private static void ExtractBinariesFromZip(string zipPath, Dictionary<string, string> targetFileNamesToDestination)
    {
        var remaining = new HashSet<string>(targetFileNamesToDestination.Keys, StringComparer.OrdinalIgnoreCase);

        using var archive = ZipFile.OpenRead(zipPath);
        foreach (var entry in archive.Entries)
        {
            if (string.IsNullOrEmpty(entry.Name))
                continue;

            if (targetFileNamesToDestination.TryGetValue(entry.Name, out var destination))
            {
                var tempExtract = Path.Combine(Path.GetTempPath(), $"mytdlp-ext-{Guid.NewGuid():N}-{entry.Name}");
                try
                {
                    entry.ExtractToFile(tempExtract, overwrite: true);
                    InstallBinary(tempExtract, destination);
                    remaining.Remove(entry.Name);
                }
                finally
                {
                    TryDeleteFile(tempExtract);
                }
            }
        }

        if (remaining.Count > 0)
        {
            throw new FileNotFoundException($"Extracted archive did not contain: {string.Join(", ", remaining)}");
        }
    }

    private static void InstallBinary(string sourcePath, string destinationPath)
    {
        var dir = Path.GetDirectoryName(destinationPath);
        if (!string.IsNullOrEmpty(dir))
            Directory.CreateDirectory(dir);

        File.Move(sourcePath, destinationPath, overwrite: true);
    }

    private async Task<string?> ReadVersionAsync(string executablePath, IReadOnlyList<string> arguments)
    {
        try
        {
            var res = await _processRunner.RunCapturingOutputAsync(executablePath, arguments, BinDirectory).ConfigureAwait(false);
            if (res.ExitCode != 0)
                return null;

            return res.Stdout
                .Split(['\r', '\n'], StringSplitOptions.RemoveEmptyEntries)
                .FirstOrDefault()?
                .Trim();
        }
        catch
        {
            return null;
        }
    }

    private async Task<string?> ReadFfmpegVersionAsync()
    {
        var line = await ReadVersionAsync(FfmpegPath, ["-version"]).ConfigureAwait(false);
        if (line is null) return null;

        var parts = line.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length >= 3 && parts[0] == "ffmpeg" && parts[1] == "version")
            return parts[2];
        return line;
    }

    private async Task<string?> ReadDenoVersionAsync()
    {
        var line = await ReadVersionAsync(DenoPath, ["--version"]).ConfigureAwait(false);
        if (line is null) return null;

        var parts = line.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        if (parts.Length >= 2 && parts[0] == "deno")
            return parts[1];
        return line;
    }

    private async Task<string?> FetchLatestGitHubTagAsync(string repo)
    {
        try
        {
            using var req = new HttpRequestMessage(HttpMethod.Get, $"https://api.github.com/repos/{repo}/releases/latest");
            req.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/vnd.github+json"));
            using var cts = new CancellationTokenSource(TimeSpan.FromSeconds(15));
            using var resp = await _httpClient.SendAsync(req, cts.Token).ConfigureAwait(false);
            if (!resp.IsSuccessStatusCode)
                return null;

            var json = await resp.Content.ReadAsStringAsync(cts.Token).ConfigureAwait(false);
            var decoded = JsonSerializer.Deserialize<GitHubReleaseResponse>(json);
            return decoded?.TagName;
        }
        catch
        {
            return null;
        }
    }

    private static string NormalizeVersion(string raw)
    {
        var trimmed = raw.Trim();
        if (trimmed.StartsWith('v') || trimmed.StartsWith('V'))
            return trimmed[1..];
        return trimmed;
    }

    private void SetToolWorking(ManagedToolId id, double progress, string message)
    {
        _dispatch(() =>
        {
            var entry = Info(id);
            entry.IsWorking = true;
            entry.Progress = progress;
            entry.StatusMessage = message;
        });
    }

    private void FinishToolWorking(ManagedToolId id, string message)
    {
        _dispatch(() =>
        {
            var entry = Info(id);
            entry.IsWorking = false;
            entry.Progress = 1.0;
            entry.StatusMessage = message;
        });
    }

    private void AppendLog(string message)
    {
        var stamp = DateTime.Now.ToString("HH:mm:ss");
        InstallLogs.Add($"[{stamp}] {message}");
        while (InstallLogs.Count > 120)
        {
            InstallLogs.RemoveAt(0);
        }
        OnPropertyChanged(nameof(InstallLogText));
    }

    private void NotifyDerivedState()
    {
        OnPropertyChanged(nameof(AreCoreDependenciesReady));
        OnPropertyChanged(nameof(ShouldShowInstallPrompt));
        OnPropertyChanged(nameof(AnyUpdateAvailable));
    }

    private static void TryDeleteFile(string? path)
    {
        if (string.IsNullOrEmpty(path)) return;
        try
        {
            if (File.Exists(path))
                File.Delete(path);
        }
        catch
        {
            // Ignore temp cleanup failure
        }
    }

    private static HttpClient CreateDefaultHttpClient()
    {
        var client = new HttpClient
        {
            Timeout = TimeSpan.FromMinutes(10)
        };
        client.DefaultRequestHeaders.UserAgent.ParseAdd("MYT-DLP/1.0 (Windows)");
        return client;
    }

    private void _dispatch(Action action)
    {
        if (_customDispatch is not null)
        {
            _customDispatch(action);
            return;
        }

        if (_syncContext is null || ReferenceEquals(SynchronizationContext.Current, _syncContext))
        {
            action();
        }
        else
        {
            _syncContext.Post(_ => action(), null);
        }
    }

    private Task DispatchAsync(Action action)
    {
        if (_customDispatch is not null)
        {
            var tcs = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            _customDispatch(() =>
            {
                try
                {
                    action();
                    tcs.TrySetResult();
                }
                catch (Exception ex)
                {
                    tcs.TrySetException(ex);
                }
            });
            return tcs.Task;
        }

        if (_syncContext is null || ReferenceEquals(SynchronizationContext.Current, _syncContext))
        {
            action();
            return Task.CompletedTask;
        }

        var done = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        _syncContext.Post(_ =>
        {
            try
            {
                action();
                done.TrySetResult();
            }
            catch (Exception ex)
            {
                done.TrySetException(ex);
            }
        }, null);
        return done.Task;
    }

    private bool SetField<T>(ref T field, T value, [CallerMemberName] string? propertyName = null)
    {
        if (EqualityComparer<T>.Default.Equals(field, value))
            return false;
        field = value;
        OnPropertyChanged(propertyName);
        return true;
    }

    private void OnPropertyChanged([CallerMemberName] string? propertyName = null) =>
        PropertyChanged?.Invoke(this, new PropertyChangedEventArgs(propertyName));
}
