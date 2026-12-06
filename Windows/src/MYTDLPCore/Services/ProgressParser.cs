using System.Globalization;
using System.Text.RegularExpressions;

namespace MYTDLPCore.Services;

public enum ProgressEventKind
{
    Progress,
    Converting,
    OutputFile,
    Title,
    Error,
    Log
}

public sealed record ProgressEvent(
    ProgressEventKind Kind,
    double Progress = 0,
    string Speed = "",
    string Eta = "",
    string Size = "",
    string Text = ""
)
{
    public static ProgressEvent MakeProgress(double progress, string speed, string eta, string size) =>
        new(ProgressEventKind.Progress, Progress: progress, Speed: speed, Eta: eta, Size: size);

    public static ProgressEvent MakeConverting(string line) =>
        new(ProgressEventKind.Converting, Text: line);

    public static ProgressEvent MakeOutputFile(string path) =>
        new(ProgressEventKind.OutputFile, Text: path);

    public static ProgressEvent MakeTitle(string title) =>
        new(ProgressEventKind.Title, Text: title);

    public static ProgressEvent MakeError(string message) =>
        new(ProgressEventKind.Error, Text: message);

    public static ProgressEvent MakeLog(string line) =>
        new(ProgressEventKind.Log, Text: line);
}

public static partial class ProgressParser
{
    [GeneratedRegex(@" \[[A-Za-z0-9_-]{6,}\]$", RegexOptions.CultureInvariant)]
    private static partial Regex TrailingIdRegex();

    public static ProgressEvent Parse(string rawLine)
    {
        var line = (rawLine ?? string.Empty).Trim();
        if (string.IsNullOrEmpty(line))
            return ProgressEvent.MakeLog(string.Empty);

        if (line.StartsWith("MYTDLP|", StringComparison.Ordinal))
        {
            var parts = line.Split('|');
            if (parts.Length >= 5)
            {
                var rawPercent = parts[1].Replace("%", "", StringComparison.Ordinal).Trim();
                double.TryParse(rawPercent, NumberStyles.Float, CultureInfo.InvariantCulture, out var percentValue);
                var normalized = Math.Clamp(percentValue / 100.0, 0, 1);
                var speed = CleanMetric(parts[2]);
                var eta = CleanMetric(parts[3]);
                var size = CleanMetric(parts[4]);
                return ProgressEvent.MakeProgress(normalized, speed, eta, size);
            }
        }

        if (line.StartsWith("MYTDLP_FILE|", StringComparison.Ordinal))
        {
            var path = line["MYTDLP_FILE|".Length..].Trim();
            if (!string.IsNullOrEmpty(path))
                return ProgressEvent.MakeOutputFile(path);
        }

        if (line.StartsWith("[ExtractAudio]", StringComparison.Ordinal)
            || line.StartsWith("[Merger]", StringComparison.Ordinal)
            || line.StartsWith("[VideoRemuxer]", StringComparison.Ordinal)
            || line.StartsWith("[VideoConvertor]", StringComparison.Ordinal)
            || line.StartsWith("[Metadata]", StringComparison.Ordinal)
            || line.StartsWith("[EmbedThumbnail]", StringComparison.Ordinal))
        {
            return ProgressEvent.MakeConverting(line);
        }

        if (line.StartsWith("[download] Destination:", StringComparison.Ordinal))
        {
            var path = line["[download] Destination:".Length..].Trim();
            var fileName = ExtractFileName(path);
            if (!string.IsNullOrEmpty(fileName))
                return ProgressEvent.MakeTitle(StripIdFromFilename(fileName));
        }

        if (line.StartsWith("ERROR:", StringComparison.Ordinal))
        {
            var message = line["ERROR:".Length..].Trim();
            return ProgressEvent.MakeError(string.IsNullOrEmpty(message) ? line : message);
        }

        return ProgressEvent.MakeLog(line);
    }

    private static string CleanMetric(string raw)
    {
        var trimmed = raw.Trim();
        if (trimmed is "NA" or "N/A" or "~NA")
            return string.Empty;
        return trimmed;
    }

    private static string ExtractFileName(string path)
    {
        var idx = path.LastIndexOfAny(['\\', '/']);
        return idx >= 0 ? path[(idx + 1)..] : path;
    }

    private static string StripIdFromFilename(string fileName)
    {
        var stem = Path.GetFileNameWithoutExtension(fileName);
        return TrailingIdRegex().Replace(stem, string.Empty);
    }
}
