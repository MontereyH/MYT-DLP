import CoreGraphics
import SwiftUI
import MYTDLPCore

// MARK: - Environment Key

private struct AppThemeEnvironmentKey: EnvironmentKey {
    static let defaultValue: AppTheme = .neoBrutalist
}

public extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeEnvironmentKey.self] }
        set { self[AppThemeEnvironmentKey.self] = newValue }
    }
}

// MARK: - Color Hex Helper

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - Extensible Theme Style Protocol

@MainActor
public protocol AppThemeStyle: Sendable {
    var id: AppTheme { get }

    var primaryTextColor: Color { get }
    var secondaryTextColor: Color { get }
    var subtleTextColor: Color { get }
    var placeholderTextColor: Color { get }
    var placeholderSurfaceColor: Color { get }
    var progressTintColor: Color { get }
    var dividerColor: Color { get }
    var dividerWidth: CGFloat { get }
    var titleFontWeight: Font.Weight { get }
    var titleEmbossColor: Color { get }
    var thumbnailCornerRadius: CGFloat { get }
    var thumbnailBorderColor: Color { get }
    var thumbnailBorderWidth: CGFloat { get }
    var selectedChoiceTint: Color { get }
    var usesFloatingTopBar: Bool { get }
    var usesTranslucentWindow: Bool { get }
    var preferredColorScheme: ColorScheme { get }

    func makeCanvasBackground() -> AnyView
    func makeTopBarBackground() -> AnyView
    func makeHeaderDivider() -> AnyView
    func makeBrandMark() -> AnyView
    func makeTabBadge(count: Int, fill: Color) -> AnyView
    func makeFloatingTopBar(
        brand: AnyView,
        tabs: AnyView,
        statusPill: AnyView
    ) -> AnyView
    func makeFloatingTabBarContainer(content: AnyView) -> AnyView
    func makeFloatingTabButton(
        title: String,
        badgeCount: Int,
        badgeFill: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> AnyView
    func makeFloatingStatusPill(
        text: String,
        fill: Color,
        action: @escaping () -> Void
    ) -> AnyView

    func makeCard(
        content: AnyView,
        background: Color,
        borderWidth: CGFloat,
        shadowOffset: CGFloat,
        padding: CGFloat
    ) -> AnyView

    func makeButton(
        label: AnyView,
        isPressed: Bool,
        fill: Color,
        foreground: Color,
        borderWidth: CGFloat,
        shadowOffset: CGFloat,
        horizontalPadding: CGFloat,
        verticalPadding: CGFloat
    ) -> AnyView

    func makeBadge(text: String, fill: Color, foreground: Color) -> AnyView
    func makeFolderBadge(folderName: String) -> AnyView
    func makeChip(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView
    func makeCompactTogglePill(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView
    func makeMenuPill(title: String, fill: Color) -> AnyView
    func makeCheckbox(isChecked: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView
    func makeToggleSwitch(isOn: Bool, activeColor: Color) -> AnyView
    func makeProgressBar(value: Double, fill: Color, height: CGFloat) -> AnyView
    func makeStatBlock(title: String, count: Int, fill: Color) -> AnyView
    func makeSectionHeaderTitle(_ title: String) -> AnyView
    func makeRecessedSurface(content: AnyView, cornerRadius: CGFloat) -> AnyView
    func makeSubCardSurface(content: AnyView, isDimmed: Bool, tintColor: Color?) -> AnyView

    func drawAppIcon(in cg: CGContext, size: CGFloat)
}

public extension AppThemeStyle {
    var usesFloatingTopBar: Bool { false }
    var usesTranslucentWindow: Bool { false }
    var preferredColorScheme: ColorScheme { .light }
    var placeholderTextColor: Color { subtleTextColor.opacity(0.72) }
    var placeholderSurfaceColor: Color { NeoPalette.mutedSurface }
    var progressTintColor: Color { primaryTextColor }

    func makeFloatingTopBar(brand: AnyView, tabs: AnyView, statusPill: AnyView) -> AnyView {
        AnyView(
            HStack(spacing: 14) {
                brand
                Spacer()
                tabs
                Spacer()
                statusPill
            }
        )
    }

    func makeFloatingTabBarContainer(content: AnyView) -> AnyView {
        AnyView(
            HStack(spacing: 10) {
                content
            }
        )
    }

    func makeFloatingTabButton(
        title: String,
        badgeCount: Int,
        badgeFill: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> AnyView {
        AnyView(
            Button(action: action) {
                HStack(spacing: 6) {
                    Text(title)
                    if badgeCount > 0 {
                        makeTabBadge(count: badgeCount, fill: badgeFill)
                    }
                }
            }
            .buttonStyle(
                NeoButtonStyle(
                    fill: isSelected ? NeoPalette.yellow : NeoPalette.surface,
                    borderWidth: 2.5,
                    shadowOffset: isSelected ? 4 : 2,
                    horizontalPadding: 16,
                    verticalPadding: 8
                )
            )
        )
    }

    func makeFloatingStatusPill(
        text: String,
        fill: Color,
        action: @escaping () -> Void
    ) -> AnyView {
        AnyView(
            Button(action: action) {
                HStack(spacing: 6) {
                    Circle()
                        .frame(width: 7, height: 7)
                    Text(text)
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                }
            }
            .buttonStyle(
                NeoButtonStyle(
                    fill: fill,
                    borderWidth: 2,
                    shadowOffset: 3,
                    horizontalPadding: 11,
                    verticalPadding: 7
                )
            )
        )
    }
}

// MARK: - Theme Registry (Supports Future Custom Themes)

@MainActor
public enum AppThemeRegistry {
    private static var registeredThemes: [AppTheme: any AppThemeStyle] = [
        .neoBrutalist: NeoBrutalistThemeStyle(),
        .macOS9: MacOS9PlatinumThemeStyle(),
        .classicMacOS: ClassicMacOSThemeStyle(),
        .liquidGlass: LiquidGlassThemeStyle(),
        .liquidGlassDark: LiquidGlassDarkThemeStyle()
    ]

    public static func style(for theme: AppTheme) -> any AppThemeStyle {
        registeredThemes[theme] ?? NeoBrutalistThemeStyle()
    }

    public static func register(_ style: any AppThemeStyle, for theme: AppTheme) {
        registeredThemes[theme] = style
        AppIconManager.invalidateCache(for: theme)
    }
}

// MARK: - Shared Icon Drawing Geometry

public enum ThemeIconGeometry {
    public static func makeDownloadArrowPath(in rect: CGRect) -> CGMutablePath {
        let arrowPath = CGMutablePath()
        let cx = rect.midX
        let cy = rect.midY
        let w = rect.width
        let h = rect.height
        let shaftW = w * 0.22
        let shaftTop = rect.minY + h * 0.18
        let shaftBottom = cy + h * 0.04
        let headHalfW = w * 0.28
        let headTipY = rect.maxY - h * 0.18

        arrowPath.move(to: CGPoint(x: cx - shaftW / 2, y: shaftTop))
        arrowPath.addLine(to: CGPoint(x: cx + shaftW / 2, y: shaftTop))
        arrowPath.addLine(to: CGPoint(x: cx + shaftW / 2, y: shaftBottom))
        arrowPath.addLine(to: CGPoint(x: cx + headHalfW, y: shaftBottom))
        arrowPath.addLine(to: CGPoint(x: cx, y: headTipY))
        arrowPath.addLine(to: CGPoint(x: cx - headHalfW, y: shaftBottom))
        arrowPath.addLine(to: CGPoint(x: cx - shaftW / 2, y: shaftBottom))
        arrowPath.closeSubpath()
        return arrowPath
    }

    public static func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }
}
