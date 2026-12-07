using System.Runtime.CompilerServices;
using MYTDLPCore.Services;
using Xunit;

namespace MYTDLPCore.Tests;

internal sealed class FakeProcessRunner : IProcessRunner
{
    public Func<string, IReadOnlyList<string>, ProcessResult>? CaptureHandler { get; set; }
    public Func<string, IReadOnlyList<string>, IEnumerable<string>>? StreamHandler { get; set; }

    public Task<ProcessResult> RunCapturingOutputAsync(
        string executablePath,
        IReadOnlyList<string> arguments,
        string? binDirectory = null,
        CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();
        var result = CaptureHandler?.Invoke(executablePath, arguments) ?? new ProcessResult(0, "", "");
        return Task.FromResult(result);
    }

    public async IAsyncEnumerable<string> RunStreamingAsync(
        string executablePath,
        IReadOnlyList<string> arguments,
        string? binDirectory = null,
        [EnumeratorCancellation] CancellationToken cancellationToken = default)
    {
        var lines = StreamHandler?.Invoke(executablePath, arguments) ?? [];
        foreach (var line in lines)
        {
            cancellationToken.ThrowIfCancellationRequested();
            yield return line;
            await Task.Yield();
        }
    }
}

public class DependencyManagerTests
{
    private static string MakeTempDir()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"mytdlp-test-bin-{Guid.NewGuid():N}");
        Directory.CreateDirectory(dir);
        return dir;
    }

    [Fact]
    public async Task DelaysInstallPromptUntilBothInitialCheckAndGracePeriodComplete()
    {
        var binDir = MakeTempDir();
        try
        {
            var manager = new DependencyManager(binDirectory: binDir, processRunner: new FakeProcessRunner());
            Assert.False(manager.AreCoreDependenciesReady);
            Assert.False(manager.HasCompletedInitialCheck);
            Assert.False(manager.IsReadyToPromptInstall);
            Assert.False(manager.ShouldShowInstallPrompt);

            await manager.RefreshStatusAsync();
            Assert.True(manager.HasCompletedInitialCheck);
            Assert.False(manager.IsReadyToPromptInstall);
            Assert.False(manager.ShouldShowInstallPrompt);

            await manager.WaitForInstallPromptGracePeriodAsync(TimeSpan.FromMilliseconds(15));
            Assert.True(manager.IsReadyToPromptInstall);
            Assert.True(manager.ShouldShowInstallPrompt);
        }
        finally
        {
            if (Directory.Exists(binDir)) Directory.Delete(binDir, recursive: true);
        }
    }

    [Fact]
    public async Task DetectsPreInstalledExecutablesImmediatelyWithoutInstallPrompt()
    {
        var binDir = MakeTempDir();
        try
        {
            File.WriteAllText(Path.Combine(binDir, "yt-dlp.exe"), "stub");
            File.WriteAllText(Path.Combine(binDir, "ffmpeg.exe"), "stub");
            File.WriteAllText(Path.Combine(binDir, "ffprobe.exe"), "stub");

            var fakeRunner = new FakeProcessRunner
            {
                CaptureHandler = (exe, _) =>
                {
                    var name = Path.GetFileName(exe).ToLowerInvariant();
                    return name switch
                    {
                        "yt-dlp.exe" => new ProcessResult(0, "2026.01.01\n", ""),
                        "ffmpeg.exe" => new ProcessResult(0, "ffmpeg version 7.1 Copyright\n", ""),
                        _ => new ProcessResult(0, "", "")
                    };
                }
            };

            var manager = new DependencyManager(binDirectory: binDir, processRunner: fakeRunner);
            Assert.True(manager.AreCoreDependenciesReady);
            Assert.False(manager.ShouldShowInstallPrompt);

            await manager.RefreshStatusAsync();
            await manager.WaitForInstallPromptGracePeriodAsync(TimeSpan.FromMilliseconds(15));

            Assert.True(manager.AreCoreDependenciesReady);
            Assert.False(manager.ShouldShowInstallPrompt);
            Assert.Equal("2026.01.01", manager.Info(ManagedToolId.YtDlp).InstalledVersion);
            Assert.Equal("7.1", manager.Info(ManagedToolId.Ffmpeg).InstalledVersion);
        }
        finally
        {
            if (Directory.Exists(binDir)) Directory.Delete(binDir, recursive: true);
        }
    }
}
