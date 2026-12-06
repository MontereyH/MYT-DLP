using System.Globalization;
using System.Windows;
using System.Windows.Data;
using System.Windows.Media;
using MYTDLPCore.Models;

namespace MYTDLP.Theme;

public static class NeoPalette
{
    public static readonly Color CanvasColor = Color.FromRgb(0xFF, 0xFD, 0xF5);
    public static readonly Color SurfaceColor = Colors.White;
    public static readonly Color MutedSurfaceColor = Color.FromRgb(0xF3, 0xEF, 0xE4);
    public static readonly Color InkColor = Colors.Black;

    public static readonly Color YellowColor = Color.FromRgb(0xFF, 0xE5, 0x00);
    public static readonly Color CoralColor = Color.FromRgb(0xFF, 0x52, 0x52);
    public static readonly Color MagentaColor = Color.FromRgb(0xFF, 0x4D, 0x8D);
    public static readonly Color MintColor = Color.FromRgb(0x69, 0xF0, 0xAE);
    public static readonly Color CyanColor = Color.FromRgb(0x40, 0xC4, 0xFF);
    public static readonly Color LavenderColor = Color.FromRgb(0xD8, 0xB4, 0xFE);
    public static readonly Color OrangeColor = Color.FromRgb(0xFF, 0x9E, 0x40);

    public static readonly SolidColorBrush Canvas = Freeze(CanvasColor);
    public static readonly SolidColorBrush Surface = Freeze(SurfaceColor);
    public static readonly SolidColorBrush MutedSurface = Freeze(MutedSurfaceColor);
    public static readonly SolidColorBrush Ink = Freeze(InkColor);
    public static readonly SolidColorBrush MutedInk = Freeze(Color.FromArgb(0xAD, 0x00, 0x00, 0x00));
    public static readonly SolidColorBrush SubtleInk = Freeze(Color.FromArgb(0x99, 0x00, 0x00, 0x00));

    public static readonly SolidColorBrush Yellow = Freeze(YellowColor);
    public static readonly SolidColorBrush Coral = Freeze(CoralColor);
    public static readonly SolidColorBrush CoralTint = Freeze(Color.FromArgb(0x3D, 0xFF, 0x52, 0x52));
    public static readonly SolidColorBrush Magenta = Freeze(MagentaColor);
    public static readonly SolidColorBrush Mint = Freeze(MintColor);
    public static readonly SolidColorBrush Cyan = Freeze(CyanColor);
    public static readonly SolidColorBrush CyanStrip = Freeze(Color.FromArgb(0x47, 0x40, 0xC4, 0xFF));
    public static readonly SolidColorBrush CyanTint = Freeze(Color.FromArgb(0x29, 0x40, 0xC4, 0xFF));
    public static readonly SolidColorBrush Lavender = Freeze(LavenderColor);
    public static readonly SolidColorBrush Orange = Freeze(OrangeColor);

    private static SolidColorBrush Freeze(Color c)
    {
        var b = new SolidColorBrush(c);
        b.Freeze();
        return b;
    }

    public static Brush SourceBadgeBrush(SourceKind kind) => kind switch
    {
        SourceKind.YouTubeMusic => Magenta,
        SourceKind.YouTube => Coral,
        _ => Cyan
    };

    public static Brush StatusBadgeBrush(DownloadStatusKind status) => status switch
    {
        DownloadStatusKind.Queued => MutedSurface,
        DownloadStatusKind.FetchingInfo => Lavender,
        DownloadStatusKind.Downloading => Cyan,
        DownloadStatusKind.Converting => Orange,
        DownloadStatusKind.Completed => Mint,
        DownloadStatusKind.Failed => Coral,
        DownloadStatusKind.Cancelled => MutedSurface,
        _ => MutedSurface
    };

    public static Brush ProgressBarBrush(DownloadStatusKind status) => status switch
    {
        DownloadStatusKind.Completed => Mint,
        DownloadStatusKind.Converting => Orange,
        DownloadStatusKind.Failed => Coral,
        _ => Cyan
    };
}

public sealed class BoolToVisibilityConverter : IValueConverter
{
    public bool Invert { get; set; }

    public object Convert(object value, Type targetType, object parameter, CultureInfo culture)
    {
        var flag = value is bool b && b;
        if (Invert) flag = !flag;
        return flag ? Visibility.Visible : Visibility.Collapsed;
    }

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class NullOrEmptyToVisibilityConverter : IValueConverter
{
    public bool Invert { get; set; }

    public object Convert(object value, Type targetType, object parameter, CultureInfo culture)
    {
        var hasValue = value switch
        {
            null => false,
            string s => !string.IsNullOrWhiteSpace(s),
            int n => n > 0,
            _ => true
        };
        if (Invert) hasValue = !hasValue;
        return hasValue ? Visibility.Visible : Visibility.Collapsed;
    }

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class SourceKindToBrushConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) =>
        value is SourceKind kind ? NeoPalette.SourceBadgeBrush(kind) : NeoPalette.Cyan;

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class DownloadStatusToBrushConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) =>
        value is DownloadStatusKind status ? NeoPalette.StatusBadgeBrush(status) : NeoPalette.MutedSurface;

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class DownloadStatusToProgressBrushConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) =>
        value is DownloadStatusKind status ? NeoPalette.ProgressBarBrush(status) : NeoPalette.Cyan;

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class FormatKindToBrushConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) =>
        value is OutputFormat fmt && fmt.Kind() == MediaKind.Audio ? NeoPalette.Magenta : NeoPalette.Yellow;

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class EnumDisplayNameConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) => value switch
    {
        OutputFormat fmt => fmt.DisplayName(),
        VideoResolution res => res.ShortLabel(),
        AudioBitrate rate => rate.ShortLabel(),
        BrowserCookieSource browser => browser.DisplayName(),
        SourceKind src => src.BadgeLabel(),
        _ => value?.ToString() ?? string.Empty
    };

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class InverseBoolConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) =>
        value is bool b ? !b : true;

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        value is bool b ? !b : false;
}

public sealed class BoolToOpacityConverter : IValueConverter
{
    public double TrueOpacity { get; set; } = 1.0;
    public double FalseOpacity { get; set; } = 0.6;

    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) =>
        value is bool b && b ? TrueOpacity : FalseOpacity;

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class ProgressWidthConverter : IMultiValueConverter
{
    public object Convert(object[] values, Type targetType, object parameter, CultureInfo culture)
    {
        if (values.Length >= 2 && values[0] is double actualWidth && values[1] is double progress)
        {
            if (double.IsNaN(actualWidth) || actualWidth <= 0) return 0.0;
            return Math.Max(0, actualWidth * Math.Clamp(progress, 0, 1));
        }
        return 0.0;
    }

    public object[] ConvertBack(object value, Type[] targetTypes, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class RequiredToMissingBrushConverter : IValueConverter
{
    public object Convert(object value, Type targetType, object parameter, CultureInfo culture) =>
        value is bool isRequired && isRequired ? NeoPalette.Coral : NeoPalette.MutedSurface;

    public object ConvertBack(object value, Type targetType, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}

public sealed class ToolActionBrushConverter : IMultiValueConverter
{
    public object Convert(object[] values, Type targetType, object parameter, CultureInfo culture)
    {
        var isInstalled = values.Length > 0 && values[0] is bool b0 && b0;
        var updateAvailable = values.Length > 1 && values[1] is bool b1 && b1;
        if (!isInstalled) return NeoPalette.Cyan;
        return updateAvailable ? NeoPalette.Yellow : NeoPalette.Surface;
    }

    public object[] ConvertBack(object value, Type[] targetTypes, object parameter, CultureInfo culture) =>
        throw new NotSupportedException();
}
