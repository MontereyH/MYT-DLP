using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;

namespace MYTDLP.Theme;

public class NeoCard : ContentControl
{
    public static readonly DependencyProperty CardBackgroundProperty =
        DependencyProperty.Register(nameof(CardBackground), typeof(Brush), typeof(NeoCard),
            new PropertyMetadata(NeoPalette.Surface));

    public static readonly DependencyProperty CardBorderThicknessProperty =
        DependencyProperty.Register(nameof(CardBorderThickness), typeof(Thickness), typeof(NeoCard),
            new PropertyMetadata(new Thickness(3)));

    public static readonly DependencyProperty ShadowOffsetProperty =
        DependencyProperty.Register(nameof(ShadowOffset), typeof(double), typeof(NeoCard),
            new PropertyMetadata(5.0, OnShadowOffsetChanged));

    public static readonly DependencyProperty ShadowMarginProperty =
        DependencyProperty.Register(nameof(ShadowMargin), typeof(Thickness), typeof(NeoCard),
            new PropertyMetadata(new Thickness(5, 5, 0, 0)));

    public static readonly DependencyProperty BodyMarginProperty =
        DependencyProperty.Register(nameof(BodyMargin), typeof(Thickness), typeof(NeoCard),
            new PropertyMetadata(new Thickness(0, 0, 5, 5)));

    public static readonly DependencyProperty CardPaddingProperty =
        DependencyProperty.Register(nameof(CardPadding), typeof(Thickness), typeof(NeoCard),
            new PropertyMetadata(new Thickness(16)));

    public static readonly DependencyProperty CornerRadiusProperty =
        DependencyProperty.Register(nameof(CornerRadius), typeof(CornerRadius), typeof(NeoCard),
            new PropertyMetadata(new CornerRadius(4)));

    public Brush CardBackground
    {
        get => (Brush)GetValue(CardBackgroundProperty);
        set => SetValue(CardBackgroundProperty, value);
    }

    public Thickness CardBorderThickness
    {
        get => (Thickness)GetValue(CardBorderThicknessProperty);
        set => SetValue(CardBorderThicknessProperty, value);
    }

    public double ShadowOffset
    {
        get => (double)GetValue(ShadowOffsetProperty);
        set => SetValue(ShadowOffsetProperty, value);
    }

    public Thickness ShadowMargin
    {
        get => (Thickness)GetValue(ShadowMarginProperty);
        private set => SetValue(ShadowMarginProperty, value);
    }

    public Thickness BodyMargin
    {
        get => (Thickness)GetValue(BodyMarginProperty);
        private set => SetValue(BodyMarginProperty, value);
    }

    public Thickness CardPadding
    {
        get => (Thickness)GetValue(CardPaddingProperty);
        set => SetValue(CardPaddingProperty, value);
    }

    public CornerRadius CornerRadius
    {
        get => (CornerRadius)GetValue(CornerRadiusProperty);
        set => SetValue(CornerRadiusProperty, value);
    }

    private static void OnShadowOffsetChanged(DependencyObject d, DependencyPropertyChangedEventArgs e)
    {
        if (d is NeoCard card && e.NewValue is double offset)
        {
            card.ShadowMargin = new Thickness(offset, offset, 0, 0);
            card.BodyMargin = new Thickness(0, 0, offset, offset);
        }
    }

    static NeoCard()
    {
        DefaultStyleKeyProperty.OverrideMetadata(typeof(NeoCard), new FrameworkPropertyMetadata(typeof(NeoCard)));
    }
}

public class NeoButton : Button
{
    public static readonly DependencyProperty FillProperty =
        DependencyProperty.Register(nameof(Fill), typeof(Brush), typeof(NeoButton),
            new PropertyMetadata(NeoPalette.Yellow));

    public static readonly DependencyProperty ShadowOffsetProperty =
        DependencyProperty.Register(nameof(ShadowOffset), typeof(double), typeof(NeoButton),
            new PropertyMetadata(4.0, OnShadowOffsetChanged));

    public static readonly DependencyProperty ShadowMarginProperty =
        DependencyProperty.Register(nameof(ShadowMargin), typeof(Thickness), typeof(NeoButton),
            new PropertyMetadata(new Thickness(4, 4, 0, 0)));

    public static readonly DependencyProperty BodyMarginProperty =
        DependencyProperty.Register(nameof(BodyMargin), typeof(Thickness), typeof(NeoButton),
            new PropertyMetadata(new Thickness(0, 0, 4, 4)));

    public static readonly DependencyProperty PressedMarginProperty =
        DependencyProperty.Register(nameof(PressedMargin), typeof(Thickness), typeof(NeoButton),
            new PropertyMetadata(new Thickness(3, 3, 1, 1)));

    public static readonly DependencyProperty CornerRadiusProperty =
        DependencyProperty.Register(nameof(CornerRadius), typeof(CornerRadius), typeof(NeoButton),
            new PropertyMetadata(new CornerRadius(3)));

    public Brush Fill
    {
        get => (Brush)GetValue(FillProperty);
        set => SetValue(FillProperty, value);
    }

    public double ShadowOffset
    {
        get => (double)GetValue(ShadowOffsetProperty);
        set => SetValue(ShadowOffsetProperty, value);
    }

    public Thickness ShadowMargin
    {
        get => (Thickness)GetValue(ShadowMarginProperty);
        private set => SetValue(ShadowMarginProperty, value);
    }

    public Thickness BodyMargin
    {
        get => (Thickness)GetValue(BodyMarginProperty);
        private set => SetValue(BodyMarginProperty, value);
    }

    public Thickness PressedMargin
    {
        get => (Thickness)GetValue(PressedMarginProperty);
        private set => SetValue(PressedMarginProperty, value);
    }

    public CornerRadius CornerRadius
    {
        get => (CornerRadius)GetValue(CornerRadiusProperty);
        set => SetValue(CornerRadiusProperty, value);
    }

    private static void OnShadowOffsetChanged(DependencyObject d, DependencyPropertyChangedEventArgs e)
    {
        if (d is NeoButton btn && e.NewValue is double offset)
        {
            btn.ShadowMargin = new Thickness(offset, offset, 0, 0);
            btn.BodyMargin = new Thickness(0, 0, offset, offset);
            var shift = Math.Max(offset - 1.0, 1.0);
            var rem = Math.Max(offset - shift, 0.0);
            btn.PressedMargin = new Thickness(shift, shift, rem, rem);
        }
    }

    static NeoButton()
    {
        DefaultStyleKeyProperty.OverrideMetadata(typeof(NeoButton), new FrameworkPropertyMetadata(typeof(NeoButton)));
    }
}

public class NeoChip : ToggleButton
{
    public static readonly DependencyProperty ActiveBrushProperty =
        DependencyProperty.Register(nameof(ActiveBrush), typeof(Brush), typeof(NeoChip),
            new PropertyMetadata(NeoPalette.Yellow));

    public Brush ActiveBrush
    {
        get => (Brush)GetValue(ActiveBrushProperty);
        set => SetValue(ActiveBrushProperty, value);
    }

    static NeoChip()
    {
        DefaultStyleKeyProperty.OverrideMetadata(typeof(NeoChip), new FrameworkPropertyMetadata(typeof(NeoChip)));
    }
}

public class NeoBadge : Control
{
    public static readonly DependencyProperty TextProperty =
        DependencyProperty.Register(nameof(Text), typeof(string), typeof(NeoBadge),
            new PropertyMetadata(string.Empty));

    public static readonly DependencyProperty FillProperty =
        DependencyProperty.Register(nameof(Fill), typeof(Brush), typeof(NeoBadge),
            new PropertyMetadata(NeoPalette.Yellow));

    public string Text
    {
        get => (string)GetValue(TextProperty);
        set => SetValue(TextProperty, value);
    }

    public Brush Fill
    {
        get => (Brush)GetValue(FillProperty);
        set => SetValue(FillProperty, value);
    }

    static NeoBadge()
    {
        DefaultStyleKeyProperty.OverrideMetadata(typeof(NeoBadge), new FrameworkPropertyMetadata(typeof(NeoBadge)));
    }
}

public class NeoProgressBar : Control
{
    public static readonly DependencyProperty ValueProperty =
        DependencyProperty.Register(nameof(Value), typeof(double), typeof(NeoProgressBar),
            new PropertyMetadata(0.0));

    public static readonly DependencyProperty FillProperty =
        DependencyProperty.Register(nameof(Fill), typeof(Brush), typeof(NeoProgressBar),
            new PropertyMetadata(NeoPalette.Cyan));

    public static readonly DependencyProperty BarHeightProperty =
        DependencyProperty.Register(nameof(BarHeight), typeof(double), typeof(NeoProgressBar),
            new PropertyMetadata(16.0));

    public double Value
    {
        get => (double)GetValue(ValueProperty);
        set => SetValue(ValueProperty, value);
    }

    public Brush Fill
    {
        get => (Brush)GetValue(FillProperty);
        set => SetValue(FillProperty, value);
    }

    public double BarHeight
    {
        get => (double)GetValue(BarHeightProperty);
        set => SetValue(BarHeightProperty, value);
    }

    static NeoProgressBar()
    {
        DefaultStyleKeyProperty.OverrideMetadata(typeof(NeoProgressBar), new FrameworkPropertyMetadata(typeof(NeoProgressBar)));
    }
}

public class NeoToggleSwitch : ToggleButton
{
    public static readonly DependencyProperty ActiveBrushProperty =
        DependencyProperty.Register(nameof(ActiveBrush), typeof(Brush), typeof(NeoToggleSwitch),
            new PropertyMetadata(NeoPalette.Mint));

    public Brush ActiveBrush
    {
        get => (Brush)GetValue(ActiveBrushProperty);
        set => SetValue(ActiveBrushProperty, value);
    }

    static NeoToggleSwitch()
    {
        DefaultStyleKeyProperty.OverrideMetadata(typeof(NeoToggleSwitch), new FrameworkPropertyMetadata(typeof(NeoToggleSwitch)));
    }
}

public class NeoCheckbox : CheckBox
{
    public static readonly DependencyProperty ActiveBrushProperty =
        DependencyProperty.Register(nameof(ActiveBrush), typeof(Brush), typeof(NeoCheckbox),
            new PropertyMetadata(NeoPalette.Mint));

    public Brush ActiveBrush
    {
        get => (Brush)GetValue(ActiveBrushProperty);
        set => SetValue(ActiveBrushProperty, value);
    }

    static NeoCheckbox()
    {
        DefaultStyleKeyProperty.OverrideMetadata(typeof(NeoCheckbox), new FrameworkPropertyMetadata(typeof(NeoCheckbox)));
    }
}
