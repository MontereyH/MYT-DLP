import AppKit
import CoreGraphics
import SwiftUI
import MYTDLPCore

// MARK: - Mac OS 8 / Mac OS 9 Platinum Palette (Appearance Manager)

public struct PlatinumAccent: Sendable {
    public let fill: Color
    public let darkFill: Color
    public let highlight: Color
    public let softFill: Color
    public let border: Color
    public let textColor: Color
}

public enum MacOS9Palette {
    // Authentic Apple Mac OS 8/9 Platinum gray scale
    public static let windowBg = Color(hex: 0xDDDDDD)
    public static let surface = Color(hex: 0xEEEEEE)
    public static let buttonTop = Color(hex: 0xF4F4F4)
    public static let buttonMid = Color(hex: 0xDDDDDD)
    public static let buttonBottom = Color(hex: 0xCCCCCC)
    public static let recessedGray = Color(hex: 0xCCCCCC)
    public static let bevelLight = Color(hex: 0xFFFFFF)
    public static let bevelMidShadow = Color(hex: 0x999999)
    public static let bevelDarkShadow = Color(hex: 0x666666)
    public static let ink = Color(hex: 0x000000)
    public static let secondaryInk = Color(hex: 0x333333)
    public static let subtleInk = Color(hex: 0x555555)
    public static let pressedBg = Color(hex: 0x444444)

    // Classic Mac OS 8/9 Default Appearance Manager Accent ("Apple Platinum Periwinkle/Blue")
    public static let platinumBlue = PlatinumAccent(
        fill: Color(hex: 0x6666CC),
        darkFill: Color(hex: 0x333399),
        highlight: Color(hex: 0x9999FF),
        softFill: Color(hex: 0xCCCCFF),
        border: Color(hex: 0x333366),
        textColor: .white
    )

    public static func accent(for semanticColor: Color) -> PlatinumAccent {
        switch semanticColor {
        case NeoPalette.yellow:
            return PlatinumAccent(
                fill: Color(hex: 0xFFCC33),
                darkFill: Color(hex: 0xCC9900),
                highlight: Color(hex: 0xFFEE88),
                softFill: Color(hex: 0xFFF3BF),
                border: Color(hex: 0x664D00),
                textColor: .black
            )
        case NeoPalette.cyan:
            return platinumBlue
        case NeoPalette.coral:
            return PlatinumAccent(
                fill: Color(hex: 0xCC3333),
                darkFill: Color(hex: 0x991111),
                highlight: Color(hex: 0xFF8888),
                softFill: Color(hex: 0xFFD6D6),
                border: Color(hex: 0x660000),
                textColor: .white
            )
        case NeoPalette.magenta:
            return PlatinumAccent(
                fill: Color(hex: 0xCC3388),
                darkFill: Color(hex: 0x991155),
                highlight: Color(hex: 0xFF88CC),
                softFill: Color(hex: 0xFFD6EC),
                border: Color(hex: 0x660033),
                textColor: .white
            )
        case NeoPalette.mint:
            return PlatinumAccent(
                fill: Color(hex: 0x339955),
                darkFill: Color(hex: 0x116633),
                highlight: Color(hex: 0x88DD99),
                softFill: Color(hex: 0xD2F2DA),
                border: Color(hex: 0x0A4422),
                textColor: .white
            )
        case NeoPalette.lavender:
            return PlatinumAccent(
                fill: Color(hex: 0x7766CC),
                darkFill: Color(hex: 0x443399),
                highlight: Color(hex: 0xBBAAFF),
                softFill: Color(hex: 0xE2DCFF),
                border: Color(hex: 0x332266),
                textColor: .white
            )
        case NeoPalette.orange:
            return PlatinumAccent(
                fill: Color(hex: 0xDD7722),
                darkFill: Color(hex: 0xAA4400),
                highlight: Color(hex: 0xFFBB77),
                softFill: Color(hex: 0xFFE4CC),
                border: Color(hex: 0x662900),
                textColor: .white
            )
        default:
            return PlatinumAccent(
                fill: buttonMid,
                darkFill: bevelMidShadow,
                highlight: bevelLight,
                softFill: surface,
                border: ink,
                textColor: .black
            )
        }
    }

    public static func isNeutralFill(_ color: Color) -> Bool {
        color == NeoPalette.surface || color == NeoPalette.mutedSurface || color == NeoPalette.canvas
    }
}

// MARK: - Crisp 1px Platinum Bevel Overlays (Zero Blur, Hardware Fast)

private struct PlatinumBevelBorder: View {
    let cornerRadius: CGFloat
    let lightColor: Color
    let shadowColor: Color
    let outerBorderColor: Color?

    init(
        cornerRadius: CGFloat = 3,
        lightColor: Color = MacOS9Palette.bevelLight,
        shadowColor: Color = MacOS9Palette.bevelMidShadow,
        outerBorderColor: Color? = MacOS9Palette.ink
    ) {
        self.cornerRadius = cornerRadius
        self.lightColor = lightColor
        self.shadowColor = shadowColor
        self.outerBorderColor = outerBorderColor
    }

    var body: some View {
        ZStack {
            // Top & Left 1px bright bevel
            RoundedRectangle(cornerRadius: max(cornerRadius - 1, 0), style: .continuous)
                .stroke(
                    LinearGradient(
                        stops: [
                            .init(color: lightColor, location: 0.0),
                            .init(color: lightColor, location: 0.49),
                            .init(color: shadowColor, location: 0.51),
                            .init(color: shadowColor, location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.25
                )
                .padding(outerBorderColor != nil ? 1 : 0)

            if let outerBorderColor {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(outerBorderColor, lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Mac OS 8 / Mac OS 9 Platinum Theme Implementation

@MainActor
public struct MacOS9PlatinumThemeStyle: AppThemeStyle {
    public let id: AppTheme = .macOS9

    public var primaryTextColor: Color { MacOS9Palette.ink }
    public var secondaryTextColor: Color { MacOS9Palette.secondaryInk }
    public var subtleTextColor: Color { MacOS9Palette.subtleInk }
    public var placeholderTextColor: Color { Color(hex: 0x777777) }
    public var placeholderSurfaceColor: Color { MacOS9Palette.recessedGray }
    public var progressTintColor: Color { MacOS9Palette.platinumBlue.fill }
    public var dividerColor: Color { MacOS9Palette.bevelDarkShadow }
    public var dividerWidth: CGFloat { 1 }
    public var titleFontWeight: Font.Weight { .bold }
    public var titleEmbossColor: Color { .clear }
    public var thumbnailCornerRadius: CGFloat { 1 }
    public var thumbnailBorderColor: Color { MacOS9Palette.ink }
    public var thumbnailBorderWidth: CGFloat { 1 }
    public var selectedChoiceTint: Color { MacOS9Palette.platinumBlue.softFill }
    public var usesFloatingTopBar: Bool { false }
    public var usesTranslucentWindow: Bool { false }
    public var preferredColorScheme: ColorScheme { .light }

    // Pre-rendered 1-time GPU tiles (classic Mac 1-bit horizontal titlebar stripes & barber-pole progress stripes)
    private static let titlebarPinstripeTile: NSImage = {
        let size = NSSize(width: 4, height: 2)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor(srgbRed: 0.87, green: 0.87, blue: 0.87, alpha: 1.0).setFill()
        NSRect(x: 0, y: 0, width: 4, height: 2).fill()
        NSColor(srgbRed: 0.67, green: 0.67, blue: 0.67, alpha: 1.0).setFill()
        NSRect(x: 0, y: 0, width: 4, height: 1).fill()
        NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.90).setFill()
        NSRect(x: 0, y: 1, width: 4, height: 1).fill()
        image.unlockFocus()
        return image
    }()

    private static let subtleDitherTile: NSImage = {
        let size = NSSize(width: 2, height: 2)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor(srgbRed: 0.867, green: 0.867, blue: 0.867, alpha: 1.0).setFill()
        NSRect(x: 0, y: 0, width: 2, height: 2).fill()
        NSColor(srgbRed: 0.84, green: 0.84, blue: 0.84, alpha: 1.0).setFill()
        NSRect(x: 0, y: 0, width: 1, height: 1).fill()
        NSRect(x: 1, y: 1, width: 1, height: 1).fill()
        image.unlockFocus()
        return image
    }()

    private static let barberPoleTile: NSImage = {
        let size = NSSize(width: 12, height: 12)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.28).setFill()
        for offset in [-12.0, 0.0, 12.0] {
            let path = NSBezierPath()
            path.move(to: NSPoint(x: offset, y: 0))
            path.line(to: NSPoint(x: offset + 5, y: 0))
            path.line(to: NSPoint(x: offset + 12, y: 12))
            path.line(to: NSPoint(x: offset + 7, y: 12))
            path.close()
            path.fill()
        }
        image.unlockFocus()
        return image
    }()

    public init() {}

    // MARK: - Window Canvas & Classic Pinstripe Titlebar

    public func makeCanvasBackground() -> AnyView {
        AnyView(
            Image(nsImage: Self.subtleDitherTile)
                .resizable(resizingMode: .tile)
                .ignoresSafeArea()
        )
    }

    public func makeTopBarBackground() -> AnyView {
        AnyView(
            ZStack {
                MacOS9Palette.windowBg
                // Classic Mac OS 8/9 horizontal pinstripe band across the header bar
                Image(nsImage: Self.titlebarPinstripeTile)
                    .resizable(resizingMode: .tile)
                    .padding(.vertical, 6)
                VStack(spacing: 0) {
                    Color.white.frame(height: 1)
                    Spacer()
                    Color(hex: 0xAAAAAA).frame(height: 1)
                }
            }
        )
    }

    public func makeHeaderDivider() -> AnyView {
        AnyView(
            VStack(spacing: 0) {
                Rectangle()
                    .fill(MacOS9Palette.ink)
                    .frame(height: 1)
                Rectangle()
                    .fill(MacOS9Palette.bevelLight)
                    .frame(height: 1)
            }
        )
    }

    public func makeBrandMark() -> AnyView {
        AnyView(
            Image(nsImage: AppIconManager.iconImage(for: .macOS9))
                .resizable()
                .interpolation(.none)
                .frame(width: 36, height: 36)
        )
    }

    public func makeFloatingTopBar(brand: AnyView, tabs: AnyView, statusPill: AnyView) -> AnyView {
        AnyView(
            HStack(spacing: 12) {
                // Solid Platinum plaque breaking the horizontal pinstripes (exact Classic Mac titlebar idiom!)
                brand
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(MacOS9Palette.windowBg)
                    .overlay(
                        PlatinumBevelBorder(
                            cornerRadius: 2,
                            lightColor: MacOS9Palette.bevelLight,
                            shadowColor: MacOS9Palette.bevelMidShadow,
                            outerBorderColor: MacOS9Palette.bevelDarkShadow
                        )
                    )

                Spacer()

                tabs

                Spacer()

                statusPill
            }
        )
    }

    public func makeFloatingTabBarContainer(content: AnyView) -> AnyView {
        AnyView(
            HStack(spacing: 4) {
                content
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(MacOS9Palette.windowBg)
            .overlay(
                PlatinumBevelBorder(
                    cornerRadius: 2,
                    lightColor: MacOS9Palette.bevelDarkShadow,
                    shadowColor: MacOS9Palette.bevelLight,
                    outerBorderColor: nil
                )
            )
        )
    }

    public func makeFloatingTabButton(
        title: String,
        badgeCount: Int,
        badgeFill: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> AnyView {
        AnyView(
            Button(action: action) {
                HStack(spacing: 5) {
                    Text(Self.classicTitleCase(title))
                        .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
                        .foregroundStyle(MacOS9Palette.ink)
                    if badgeCount > 0 {
                        makeTabBadge(count: badgeCount, fill: badgeFill)
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, isSelected ? 7 : 5.5)
                .background(isSelected ? MacOS9Palette.surface : MacOS9Palette.recessedGray)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .overlay(
                    PlatinumBevelBorder(
                        cornerRadius: 3,
                        lightColor: isSelected ? MacOS9Palette.bevelLight : Color(hex: 0xE0E0E0),
                        shadowColor: isSelected ? MacOS9Palette.bevelMidShadow : MacOS9Palette.bevelDarkShadow,
                        outerBorderColor: MacOS9Palette.ink
                    )
                )
                .offset(y: isSelected ? 0 : 1)
            }
            .buttonStyle(.plain)
        )
    }

    public func makeFloatingStatusPill(
        text: String,
        fill: Color,
        action: @escaping () -> Void
    ) -> AnyView {
        let accent = MacOS9Palette.accent(for: fill)
        return AnyView(
            Button(action: action) {
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(accent.fill)
                        .frame(width: 8, height: 8)
                        .overlay(Rectangle().stroke(MacOS9Palette.ink, lineWidth: 1))
                    Text(Self.classicTitleCase(text))
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(MacOS9Palette.ink)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(MacOS9Palette.surface)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .overlay(
                    PlatinumBevelBorder(
                        cornerRadius: 3,
                        lightColor: MacOS9Palette.bevelLight,
                        shadowColor: MacOS9Palette.bevelMidShadow,
                        outerBorderColor: MacOS9Palette.ink
                    )
                )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeTabBadge(count: Int, fill: Color) -> AnyView {
        let accent = MacOS9Palette.accent(for: fill)
        return AnyView(
            Text("\(count)")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(accent.textColor)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(accent.fill)
                .overlay(Rectangle().stroke(MacOS9Palette.ink, lineWidth: 1))
        )
    }

    // MARK: - Platinum Primary Group Box (DrawThemePrimaryGroup)

    public func makeCard(
        content: AnyView,
        background: Color,
        borderWidth: CGFloat,
        shadowOffset: CGFloat,
        padding: CGFloat
    ) -> AnyView {
        let fill: Color = {
            if background == NeoPalette.surface || background == NeoPalette.canvas {
                return MacOS9Palette.surface
            }
            if background == NeoPalette.coral {
                return Color(hex: 0xFFE5E5)
            }
            if background == NeoPalette.cyan.opacity(0.28) {
                return Color(hex: 0xE6E6FA)
            }
            return MacOS9Palette.surface
        }()

        return AnyView(
            content
                .padding(padding)
                .background(fill)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                // Classic Mac OS 8/9 chiseled 2-line etched Primary Group Box frame
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(MacOS9Palette.bevelLight, lineWidth: 1)
                        .offset(x: 1, y: 1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(Color(hex: 0x888888), lineWidth: 1)
                )
        )
    }

    // MARK: - Classic Mac OS 8/9 Push Button & Default Double-Border Ring

    public func makeButton(
        label: AnyView,
        isPressed: Bool,
        fill: Color,
        foreground: Color,
        borderWidth: CGFloat,
        shadowOffset: CGFloat,
        horizontalPadding: CGFloat,
        verticalPadding: CGFloat
    ) -> AnyView {
        let isDefaultAction = (fill == NeoPalette.yellow)
        let isNeutral = MacOS9Palette.isNeutralFill(fill)
        let accent = MacOS9Palette.accent(for: fill)

        let buttonFillGradient: LinearGradient = {
            if isPressed {
                return LinearGradient(
                    colors: [MacOS9Palette.pressedBg, Color(hex: 0x5A5A5A)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            if isDefaultAction || isNeutral {
                return LinearGradient(
                    colors: [MacOS9Palette.buttonTop, MacOS9Palette.buttonMid, MacOS9Palette.buttonBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            return LinearGradient(
                colors: [Color.white, accent.softFill],
                startPoint: .top,
                endPoint: .bottom
            )
        }()

        let coreButton = label
            .font(.system(size: 12.5, weight: isDefaultAction ? .bold : .semibold))
            .foregroundStyle(isPressed ? Color.white : MacOS9Palette.ink)
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, max(verticalPadding - 2, 5))
            .background(buttonFillGradient)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(
                PlatinumBevelBorder(
                    cornerRadius: 4,
                    lightColor: isPressed ? Color(hex: 0x222222) : MacOS9Palette.bevelLight,
                    shadowColor: isPressed ? Color(hex: 0x777777) : MacOS9Palette.bevelMidShadow,
                    outerBorderColor: MacOS9Palette.ink
                )
            )

        if isDefaultAction {
            // Iconic Macintosh HIG Default Button: 3px solid black outer ring separated by a 2px Platinum moat!
            return AnyView(
                coreButton
                    .padding(2.5)
                    .background(MacOS9Palette.windowBg)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(MacOS9Palette.ink, lineWidth: 2.5)
                    )
            )
        }

        return AnyView(coreButton)
    }

    // MARK: - Badges, Folder Labels, Chips & Pop-Up Menus

    public func makeBadge(text: String, fill: Color, foreground: Color) -> AnyView {
        let isNeutral = MacOS9Palette.isNeutralFill(fill)
        let accent = MacOS9Palette.accent(for: fill)
        return AnyView(
            Text(text)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(MacOS9Palette.ink)
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(isNeutral ? MacOS9Palette.windowBg : accent.softFill)
                .overlay(
                    PlatinumBevelBorder(
                        cornerRadius: 1,
                        lightColor: MacOS9Palette.bevelLight,
                        shadowColor: MacOS9Palette.bevelMidShadow,
                        outerBorderColor: isNeutral ? MacOS9Palette.bevelDarkShadow : accent.border
                    )
                )
        )
    }

    public func makeFolderBadge(folderName: String) -> AnyView {
        AnyView(
            HStack(spacing: 4) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 9.5, weight: .bold))
                Text(folderName)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .lineLimit(1)
            }
            .foregroundStyle(MacOS9Palette.ink)
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .background(MacOS9Palette.platinumBlue.softFill)
            .overlay(
                PlatinumBevelBorder(
                    cornerRadius: 1,
                    lightColor: MacOS9Palette.bevelLight,
                    shadowColor: MacOS9Palette.platinumBlue.fill,
                    outerBorderColor: MacOS9Palette.platinumBlue.border
                )
            )
        )
    }

    public func makeChip(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let accent = MacOS9Palette.accent(for: activeColor)
        return AnyView(
            Button(action: action) {
                Text(label)
                    .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .monospaced))
                    .foregroundStyle(isSelected ? Color.white : MacOS9Palette.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        isSelected
                            ? (activeColor == NeoPalette.yellow ? MacOS9Palette.platinumBlue.fill : accent.fill)
                            : MacOS9Palette.buttonMid
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                    .overlay(
                        PlatinumBevelBorder(
                            cornerRadius: 2,
                            lightColor: isSelected ? MacOS9Palette.bevelDarkShadow : MacOS9Palette.bevelLight,
                            shadowColor: isSelected ? MacOS9Palette.bevelLight.opacity(0.6) : MacOS9Palette.bevelMidShadow,
                            outerBorderColor: MacOS9Palette.ink
                        )
                    )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeCompactTogglePill(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        AnyView(
            Button(action: action) {
                Text(label)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(isSelected ? Color.white : MacOS9Palette.ink)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2.5)
                    .background(isSelected ? MacOS9Palette.platinumBlue.fill : MacOS9Palette.windowBg)
                    .overlay(
                        PlatinumBevelBorder(
                            cornerRadius: 1,
                            lightColor: isSelected ? MacOS9Palette.platinumBlue.darkFill : MacOS9Palette.bevelLight,
                            shadowColor: isSelected ? MacOS9Palette.platinumBlue.highlight : MacOS9Palette.bevelMidShadow,
                            outerBorderColor: MacOS9Palette.ink
                        )
                    )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeMenuPill(title: String, fill: Color) -> AnyView {
        // Classic Mac OS 8/9 Platinum Pop-Up Menu Button with vertical divider & 1px black drop edge
        AnyView(
            HStack(spacing: 0) {
                Text(title)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(MacOS9Palette.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)

                Rectangle()
                    .fill(MacOS9Palette.bevelMidShadow)
                    .frame(width: 1, height: 16)
                Rectangle()
                    .fill(MacOS9Palette.bevelLight)
                    .frame(width: 1, height: 16)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundStyle(MacOS9Palette.ink)
                    .frame(width: 17, height: 20)
            }
            .background(
                LinearGradient(
                    colors: [MacOS9Palette.buttonTop, MacOS9Palette.buttonMid, MacOS9Palette.buttonBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
            .overlay(
                PlatinumBevelBorder(
                    cornerRadius: 2,
                    lightColor: MacOS9Palette.bevelLight,
                    shadowColor: MacOS9Palette.bevelMidShadow,
                    outerBorderColor: MacOS9Palette.ink
                )
            )
            .background(
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(MacOS9Palette.ink)
                    .offset(x: 1, y: 1)
            )
            .padding(.trailing, 1)
            .padding(.bottom, 1)
        )
    }

    // MARK: - Classic Platinum Checkbox, 3-Groove Toggle & Barber-Pole Progress Bar

    public func makeCheckbox(isChecked: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        AnyView(
            Button(action: action) {
                ZStack {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [MacOS9Palette.buttonTop, MacOS9Palette.buttonBottom],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 17, height: 17)
                        .overlay(
                            PlatinumBevelBorder(
                                cornerRadius: 0,
                                lightColor: MacOS9Palette.bevelLight,
                                shadowColor: MacOS9Palette.bevelMidShadow,
                                outerBorderColor: MacOS9Palette.ink
                            )
                        )

                    if isChecked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(MacOS9Palette.ink)
                    }
                }
            }
            .buttonStyle(.plain)
        )
    }

    public func makeToggleSwitch(isOn: Bool, activeColor: Color) -> AnyView {
        AnyView(
            ZStack(alignment: isOn ? .trailing : .leading) {
                // Recessed Platinum trough
                Rectangle()
                    .fill(isOn ? MacOS9Palette.platinumBlue.fill : MacOS9Palette.recessedGray)
                    .frame(width: 46, height: 22)
                    .overlay(
                        PlatinumBevelBorder(
                            cornerRadius: 0,
                            lightColor: isOn ? MacOS9Palette.platinumBlue.darkFill : MacOS9Palette.bevelDarkShadow,
                            shadowColor: MacOS9Palette.bevelLight,
                            outerBorderColor: MacOS9Palette.ink
                        )
                    )

                // Classic Platinum raised bevel thumb with signature 3 grip grooves
                ZStack {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [MacOS9Palette.buttonTop, MacOS9Palette.buttonMid],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 20, height: 18)
                        .overlay(
                            PlatinumBevelBorder(
                                cornerRadius: 0,
                                lightColor: MacOS9Palette.bevelLight,
                                shadowColor: MacOS9Palette.bevelMidShadow,
                                outerBorderColor: MacOS9Palette.ink
                            )
                        )

                    VStack(spacing: 2) {
                        ForEach(0..<3, id: \.self) { _ in
                            Rectangle()
                                .fill(MacOS9Palette.bevelDarkShadow)
                                .frame(width: 8, height: 1)
                        }
                    }
                }
                .padding(2)
            }
            .animation(.easeOut(duration: 0.10), value: isOn)
        )
    }

    public func makeProgressBar(value: Double, fill: Color, height: CGFloat) -> AnyView {
        let accent = (fill == NeoPalette.cyan) ? MacOS9Palette.platinumBlue : MacOS9Palette.accent(for: fill)
        return AnyView(
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    // Sunken Platinum track trough
                    Rectangle()
                        .fill(MacOS9Palette.recessedGray)

                    let fillWidth = max(0, geo.size.width * value)
                    if fillWidth > 0 {
                        ZStack {
                            LinearGradient(
                                stops: [
                                    .init(color: accent.highlight, location: 0.0),
                                    .init(color: accent.fill, location: 0.35),
                                    .init(color: accent.darkFill, location: 1.0)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            Image(nsImage: Self.barberPoleTile)
                                .resizable(resizingMode: .tile)
                        }
                        .frame(width: fillWidth)
                        .overlay(
                            Rectangle()
                                .stroke(accent.border, lineWidth: 1)
                        )
                        .animation(.linear(duration: 0.12), value: value)
                    }

                    // Crisp classic 1px black frame inside sunken bevel
                    PlatinumBevelBorder(
                        cornerRadius: 0,
                        lightColor: MacOS9Palette.bevelDarkShadow,
                        shadowColor: MacOS9Palette.bevelLight,
                        outerBorderColor: MacOS9Palette.ink
                    )
                }
            }
            .frame(height: max(height - 2, 13))
        )
    }

    public func makeStatBlock(title: String, count: Int, fill: Color) -> AnyView {
        let accent = MacOS9Palette.accent(for: fill)
        return AnyView(
            HStack(spacing: 7) {
                Rectangle()
                    .fill(accent.fill)
                    .frame(width: 9, height: 9)
                    .overlay(Rectangle().stroke(MacOS9Palette.ink, lineWidth: 1))
                Text(title)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(MacOS9Palette.ink)
                Text("\(count)")
                    .font(.system(size: 14, weight: .black, design: .monospaced))
                    .foregroundStyle(MacOS9Palette.ink)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(MacOS9Palette.surface)
            .overlay(
                PlatinumBevelBorder(
                    cornerRadius: 2,
                    lightColor: MacOS9Palette.bevelLight,
                    shadowColor: MacOS9Palette.bevelMidShadow,
                    outerBorderColor: MacOS9Palette.ink
                )
            )
        )
    }

    public func makeSectionHeaderTitle(_ title: String) -> AnyView {
        AnyView(
            Text(title)
                .font(.system(size: 12.5, weight: .bold))
                .tracking(0.3)
                .foregroundStyle(MacOS9Palette.ink)
        )
    }

    public func makeRecessedSurface(content: AnyView, cornerRadius: CGFloat) -> AnyView {
        // Authentic Mac OS 8/9 sunken EditText box: crisp white field, 1px black border, outer sunken Platinum bezel
        AnyView(
            content
                .background(Color.white)
                .overlay(
                    Rectangle()
                        .stroke(MacOS9Palette.ink, lineWidth: 1)
                )
                .padding(1)
                .overlay(
                    PlatinumBevelBorder(
                        cornerRadius: 0,
                        lightColor: MacOS9Palette.bevelDarkShadow,
                        shadowColor: MacOS9Palette.bevelLight,
                        outerBorderColor: nil
                    )
                )
        )
    }

    public func makeSubCardSurface(content: AnyView, isDimmed: Bool, tintColor: Color?) -> AnyView {
        AnyView(
            content
                .background(tintColor ?? (isDimmed ? MacOS9Palette.windowBg : Color.white))
                .opacity(isDimmed ? 0.72 : 1.0)
                .overlay(
                    PlatinumBevelBorder(
                        cornerRadius: 1,
                        lightColor: MacOS9Palette.bevelLight,
                        shadowColor: MacOS9Palette.bevelMidShadow,
                        outerBorderColor: Color(hex: 0x888888)
                    )
                )
        )
    }

    private static func classicTitleCase(_ raw: String) -> String {
        raw.split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }
            .joined(separator: " ")
    }

    // MARK: - Susan Kare-Inspired 32x32 Pixel-Art Classic Macintosh Dock Icon

    public func drawAppIcon(in cg: CGContext, size s: CGFloat) {
        // Crisp 32x32 pixel grid scaled cleanly with zero anti-aliasing — classic Susan Kare / Mac OS 8/9 icon craft!
        let grid: CGFloat = 32
        let px = s / grid

        cg.saveGState()
        cg.setShouldAntialias(false)
        cg.interpolationQuality = .none

        func rect(_ x: Int, _ y: Int, _ w: Int = 1, _ h: Int = 1, color: CGColor) {
            cg.setFillColor(color)
            cg.fill(CGRect(
                x: CGFloat(x) * px,
                y: CGFloat(y) * px,
                width: CGFloat(w) * px,
                height: CGFloat(h) * px
            ))
        }

        let black = ThemeIconGeometry.rgba(0, 0, 0)
        let white = ThemeIconGeometry.rgba(1, 1, 1)
        let platLight = ThemeIconGeometry.rgba(0.933, 0.933, 0.933) // #EEEEEE
        let platMid = ThemeIconGeometry.rgba(0.867, 0.867, 0.867)   // #DDDDDD
        let platShadow = ThemeIconGeometry.rgba(0.60, 0.60, 0.60)   // #999999
        let platDark = ThemeIconGeometry.rgba(0.40, 0.40, 0.40)     // #666666
        let blueLight = ThemeIconGeometry.rgba(0.60, 0.60, 1.0)     // #9999FF
        let blueMid = ThemeIconGeometry.rgba(0.40, 0.40, 0.80)      // #6666CC
        let blueDark = ThemeIconGeometry.rgba(0.20, 0.20, 0.60)     // #333399

        // 1. Hard 1px classic Mac drop shadow under window
        rect(5, 5, 24, 24, color: black)

        // 2. Outer 1px solid black frame of Classic Macintosh window (3..27 x 3..27)
        rect(3, 3, 25, 25, color: black)

        // 3. Platinum window body fill
        rect(4, 4, 23, 23, color: platLight)

        // Inner Platinum 3D bevel inside window frame
        rect(4, 4, 23, 1, color: white)
        rect(4, 4, 1, 23, color: white)
        rect(4, 26, 23, 1, color: platShadow)
        rect(26, 4, 1, 23, color: platShadow)

        // 4. Classic Macintosh Title Bar (rows 4..9) with horizontal pinstripes & Close Box!
        rect(4, 4, 23, 6, color: platMid)
        rect(4, 10, 23, 1, color: black) // Crisp black divider under titlebar

        // Horizontal titlebar pinstripes (rows 5, 7, 9)
        rect(5, 5, 21, 1, color: platDark)
        rect(5, 7, 21, 1, color: platDark)
        rect(5, 9, 21, 1, color: platDark)
        rect(5, 6, 21, 1, color: white)
        rect(5, 8, 21, 1, color: white)

        // Iconic square Close Box on top-left of titlebar!
        rect(5, 5, 5, 5, color: platMid)
        rect(6, 5, 3, 4, color: black)
        rect(7, 6, 1, 2, color: white)

        // Classic 1-bit pixel titlebar center plaque
        rect(12, 5, 9, 4, color: platMid)
        // Tiny iconic "M" pixel glyph / accent bar in titlebar
        rect(14, 6, 5, 2, color: black)
        rect(15, 6, 3, 1, color: blueLight)

        // 5. Crisp white recessed content pane inside window (rows 11..25)
        rect(6, 12, 19, 13, color: black)
        rect(7, 13, 17, 11, color: white)

        // Classic 1-bit Susan Kare 50% checkerboard dither pattern on left/right margins of content pane
        for y in 13...23 {
            for x in [7, 8, 22, 23] {
                if (x + y) % 2 == 0 {
                    rect(x, y, 1, 1, color: platMid)
                }
            }
        }

        // 6. Bold Susan Kare-style Pixel Download Arrow (centered at x=15.5)
        // Black pixel outline of shaft + arrowhead
        rect(13, 14, 5, 5, color: black) // shaft outline
        rect(10, 18, 11, 2, color: black) // arrowhead top bar
        rect(11, 20, 9, 1, color: black)
        rect(12, 21, 7, 1, color: black)
        rect(13, 22, 5, 1, color: black)
        rect(14, 23, 3, 1, color: black)
        rect(15, 24, 1, 1, color: black)

        // Platinum Blue-Periwinkle pixel fill inside arrow
        rect(14, 15, 3, 4, color: blueMid)
        rect(14, 15, 1, 4, color: blueLight) // crisp 1px top-left pixel highlight
        rect(12, 19, 7, 1, color: blueMid)
        rect(12, 19, 2, 1, color: blueLight)
        rect(13, 20, 5, 1, color: blueMid)
        rect(14, 21, 3, 1, color: blueDark)
        rect(15, 22, 1, 1, color: blueDark)

        // Crisp 1px pixel tray baseline at bottom of content box
        rect(10, 23, 3, 1, color: platDark)
        rect(18, 23, 3, 1, color: platDark)

        cg.restoreGState()
    }
}
