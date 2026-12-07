using System.Diagnostics;
using System.Runtime.CompilerServices;
using System.Text;
using System.Threading.Channels;

namespace MYTDLPCore.Services;

public sealed record ProcessResult(int ExitCode, string Stdout, string Stderr);

public sealed class ProcessRunnerException : Exception
{
    public int? ExitCode { get; }

    public ProcessRunnerException(string message, int? exitCode = null)
        : base(message)
    {
        ExitCode = exitCode;
    }
}

public interface IProcessRunner
{
    Task<ProcessResult> RunCapturingOutputAsync(
        string executablePath,
        IReadOnlyList<string> arguments,
        string? binDirectory = null,
        CancellationToken cancellationToken = default);

    IAsyncEnumerable<string> RunStreamingAsync(
        string executablePath,
        IReadOnlyList<string> arguments,
        string? binDirectory = null,
        CancellationToken cancellationToken = default);
}

public sealed class ProcessRunner : IProcessRunner
{
    public static ProcessRunner Default { get; } = new();

    public static ProcessStartInfo CreateStartInfo(
        string executablePath,
        IReadOnlyList<string> arguments,
        string? binDirectory = null)
    {
        var psi = new ProcessStartInfo
        {
            FileName = executablePath,
            UseShellExecute = false,
            CreateNoWindow = true,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            RedirectStandardInput = true,
            StandardOutputEncoding = Encoding.UTF8,
            StandardErrorEncoding = Encoding.UTF8
        };

        foreach (var arg in arguments)
        {
            psi.ArgumentList.Add(arg);
        }

        if (!string.IsNullOrWhiteSpace(binDirectory))
        {
            var pathKey = psi.Environment.Keys.FirstOrDefault(k =>
                string.Equals(k, "PATH", StringComparison.OrdinalIgnoreCase)) ?? "PATH";
            var existingPath = psi.Environment.TryGetValue(pathKey, out var current) ? current ?? string.Empty : string.Empty;
            psi.Environment[pathKey] = string.IsNullOrEmpty(existingPath)
                ? binDirectory
                : $"{binDirectory}{Path.PathSeparator}{existingPath}";
        }

        psi.Environment["PYTHONUNBUFFERED"] = "1";
        psi.Environment["PYTHONIOENCODING"] = "utf-8";
        return psi;
    }

    public async Task<ProcessResult> RunCapturingOutputAsync(
        string executablePath,
        IReadOnlyList<string> arguments,
        string? binDirectory = null,
        CancellationToken cancellationToken = default)
    {
        if (!File.Exists(executablePath))
            throw new ProcessRunnerException($"Executable not found at {executablePath}");

        using var process = new Process { StartInfo = CreateStartInfo(executablePath, arguments, binDirectory) };
        if (!process.Start())
            throw new ProcessRunnerException($"Failed to start process: {executablePath}");

        process.StandardInput.Close();

        using var cancelReg = cancellationToken.Register(() => TryKillProcessTree(process));

        var stdoutTask = process.StandardOutput.ReadToEndAsync(cancellationToken);
        var stderrTask = process.StandardError.ReadToEndAsync(cancellationToken);

        await Task.WhenAll(stdoutTask, stderrTask, process.WaitForExitAsync(cancellationToken)).ConfigureAwait(false);

        return new ProcessResult(process.ExitCode, await stdoutTask.ConfigureAwait(false), await stderrTask.ConfigureAwait(false));
    }

    public async IAsyncEnumerable<string> RunStreamingAsync(
        string executablePath,
        IReadOnlyList<string> arguments,
        string? binDirectory = null,
        [EnumeratorCancellation] CancellationToken cancellationToken = default)
    {
        if (!File.Exists(executablePath))
            throw new ProcessRunnerException($"Executable not found at {executablePath}");

        using var process = new Process { StartInfo = CreateStartInfo(executablePath, arguments, binDirectory) };
        if (!process.Start())
            throw new ProcessRunnerException($"Failed to start process: {executablePath}");

        process.StandardInput.Close();

        var channel = Channel.CreateUnbounded<string>(new UnboundedChannelOptions
        {
            SingleReader = true,
            SingleWriter = false
        });

        using var cancelReg = cancellationToken.Register(() => TryKillProcessTree(process));

        var stdoutPump = PumpStreamLinesAsync(process.StandardOutput, channel.Writer, cancellationToken);
        var stderrPump = PumpStreamLinesAsync(process.StandardError, channel.Writer, cancellationToken);

        _ = Task.Run(async () =>
        {
            try
            {
                await Task.WhenAll(stdoutPump, stderrPump, process.WaitForExitAsync(cancellationToken)).ConfigureAwait(false);
                if (process.ExitCode == 0)
                {
                    channel.Writer.TryComplete();
                }
                else
                {
                    channel.Writer.TryComplete(
                        new ProcessRunnerException($"Exited with code {process.ExitCode}", process.ExitCode));
                }
            }
            catch (OperationCanceledException oce)
            {
                TryKillProcessTree(process);
                channel.Writer.TryComplete(oce);
            }
            catch (Exception ex)
            {
                TryKillProcessTree(process);
                channel.Writer.TryComplete(ex);
            }
        }, CancellationToken.None);

        await foreach (var line in channel.Reader.ReadAllAsync(cancellationToken).ConfigureAwait(false))
        {
            yield return line;
        }
    }

    private static async Task PumpStreamLinesAsync(
        StreamReader reader,
        ChannelWriter<string> writer,
        CancellationToken cancellationToken)
    {
        var buffer = new char[1024];
        var sb = new StringBuilder();

        while (true)
        {
            int count;
            try
            {
                count = await reader.ReadAsync(buffer.AsMemory(0, buffer.Length), cancellationToken).ConfigureAwait(false);
            }
            catch (OperationCanceledException)
            {
                break;
            }

            if (count == 0)
                break;

            for (var i = 0; i < count; i++)
            {
                var ch = buffer[i];
                if (ch is '\r' or '\n')
                {
                    if (sb.Length > 0)
                    {
                        var line = sb.ToString();
                        sb.Clear();
                        if (!string.IsNullOrEmpty(line))
                            writer.TryWrite(line);
                    }
                }
                else
                {
                    sb.Append(ch);
                }
            }
        }

        if (sb.Length > 0)
        {
            var remainder = sb.ToString().Trim();
            if (!string.IsNullOrEmpty(remainder))
                writer.TryWrite(remainder);
        }
    }

    private static void TryKillProcessTree(Process process)
    {
        try
        {
            if (!process.HasExited)
                process.Kill(entireProcessTree: true);
        }
        catch
        {
            // Ignore race if process already exited
        }
    }
}
