import CoreGraphics
import SwiftUI
import MYTDLPCore

// MARK: - Apple Liquid Glass (Dark Mode) Palette

public enum LiquidGlassDarkPalette {
    public static let ink = Color(hex: 0xF5F7FA)
    public static let secondaryInk = Color(hex: 0xB8C0CC)
    public static let subtleInk = Color(hex: 0x8D96A5)
    public static let placeholderInk = Color.white.opacity(0.42)
    public static let cardFill = Color(hex: 0x151924).opacity(0.56)
    public static let subCardFill = Color.white.opacity(0.065)
    public static let controlFill = Color.white.opacity(0.11)
    public static let controlPressedFill = Color.white.opacity(0.19)
    public static let recessedFill = Color.black.opacity(0.32)

    public static let specularRim = LinearGradient(
        stops: [
            .init(color: Color.white.opacity(0.26), location: 0.0),
            .init(color: Color.white.opacity(0.07), location: 0.48),
            .init(color: Color.white.opacity(0.15), location: 1.0)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let appleBlue = LiquidGlassAccent(
        tint: Color(hex: 0x0A84FF),
        deepTint: Color(hex: 0x0066D6),
        softFill: Color(hex: 0x0A84FF).opacity(0.22),
        foregroundOnSoft: Color(hex: 0x70B8FF),
        foregroundOnSolid: .white
    )

    public static func accent(for semanticColor: Color, primaryAsSystemBlue: Bool = true) -> LiquidGlassAccent {
        switch semanticColor {
        case NeoPalette.yellow:
            if primaryAsSystemBlue {
                return appleBlue
            }
            return LiquidGlassAccent(
                tint: Color(hex: 0xFF9F0A),
                deepTint: Color(hex: 0xD97706),
                softFill: Color(hex: 0xFF9F0A).opacity(0.22),
                foregroundOnSoft: Color(hex: 0xFFD06A),
                foregroundOnSolid: .white
            )

        case NeoPalette.cyan:
            return LiquidGlassAccent(
                tint: Color(hex: 0x38B6FF),
                deepTint: Color(hex: 0x0A84FF),
                softFill: Color(hex: 0x38B6FF).opacity(0.20),
                foregroundOnSoft: Color(hex: 0x7AD4FF),
                foregroundOnSolid: .white
            )

        case NeoPalette.coral:
            return LiquidGlassAccent(
                tint: Color(hex: 0xFF453A),
                deepTint: Color(hex: 0xD7261C),
                softFill: Color(hex: 0xFF453A).opacity(0.22),
                foregroundOnSoft: Color(hex: 0xFF8A80),
                foregroundOnSolid: .white
            )

        case NeoPalette.magenta:
            return LiquidGlassAccent(
                tint: Color(hex: 0xFF375F),
                deepTint: Color(hex: 0xD61A40),
                softFill: Color(hex: 0xFF375F).opacity(0.22),
                foregroundOnSoft: Color(hex: 0xFF85A1),
                foregroundOnSolid: .white
            )

        case NeoPalette.mint:
            return LiquidGlassAccent(
                tint: Color(hex: 0x30D158),
                deepTint: Color(hex: 0x1FA843),
                softFill: Color(hex: 0x30D158).opacity(0.20),
                foregroundOnSoft: Color(hex: 0x6EF08E),
                foregroundOnSolid: .white
            )

        case NeoPalette.lavender:
            return LiquidGlassAccent(
                tint: Color(hex: 0x6E6CE8),
                deepTint: Color(hex: 0x4E4BC7),
                softFill: Color(hex: 0x6E6CE8).opacity(0.24),
                foregroundOnSoft: Color(hex: 0xB8B6FF),
                foregroundOnSolid: .white
            )

        case NeoPalette.orange:
            return LiquidGlassAccent(
                tint: Color(hex: 0xFF9F0A),
                deepTint: Color(hex: 0xD67600),
                softFill: Color(hex: 0xFF9F0A).opacity(0.22),
                foregroundOnSoft: Color(hex: 0xFFC56E),
                foregroundOnSolid: .white
            )

        default:
            return LiquidGlassAccent(
                tint: controlFill,
                deepTint: controlPressedFill,
                softFill: controlFill,
                foregroundOnSoft: ink,
                foregroundOnSolid: ink
            )
        }
    }
}

// MARK: - Apple Liquid Glass (Dark Mode) Theme Implementation

@MainActor
public struct LiquidGlassDarkThemeStyle: AppThemeStyle {
    public let id: AppTheme = .liquidGlassDark

    public var primaryTextColor: Color { LiquidGlassDarkPalette.ink }
    public var secondaryTextColor: Color { LiquidGlassDarkPalette.secondaryInk }
    public var subtleTextColor: Color { LiquidGlassDarkPalette.subtleInk }
    public var placeholderTextColor: Color { LiquidGlassDarkPalette.placeholderInk }
    public var placeholderSurfaceColor: Color { Color.white.opacity(0.08) }
    public var progressTintColor: Color { LiquidGlassDarkPalette.appleBlue.tint }
    public var dividerColor: Color { Color.white.opacity(0.12) }
    public var dividerWidth: CGFloat { 1 }
    public var titleFontWeight: Font.Weight { .semibold }
    public var titleEmbossColor: Color { .clear }
    public var thumbnailCornerRadius: CGFloat { 8 }
    public var thumbnailBorderColor: Color { Color.white.opacity(0.18) }
    public var thumbnailBorderWidth: CGFloat { 0.8 }
    public var selectedChoiceTint: Color { Color(hex: 0x0A84FF).opacity(0.20) }
    public var usesFloatingTopBar: Bool { true }
    public var usesTranslucentWindow: Bool { true }
    public var preferredColorScheme: ColorScheme { .dark }

    public init() {}

    // MARK: - Smoked Translucent Glass Window Backdrop

    public func makeCanvasBackground() -> AnyView {
        AnyView(
            ZStack {
                BehindWindowGlassView(material: .hudWindow, isDark: true)
                LinearGradient(
                    colors: [
                        Color(hex: 0x0C101A).opacity(0.26),
                        Color(hex: 0x070A12).opacity(0.32),
                        Color(hex: 0x0C101A).opacity(0.24)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .ignoresSafeArea()
        )
    }

    // MARK: - Floating Navigation Layer (Dark Liquid Glass)

    public func makeTopBarBackground() -> AnyView {
        AnyView(
            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.32), location: 0.0),
                    .init(color: Color.black.opacity(0.10), location: 0.62),
                    .init(color: Color.clear, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        )
    }

    public func makeHeaderDivider() -> AnyView {
        AnyView(EmptyView())
    }

    public func makeBrandMark() -> AnyView {
        AnyView(
            Image(nsImage: AppIconManager.iconImage(for: .liquidGlassDark))
                .resizable()
                .interpolation(.high)
                .frame(width: 34, height: 34)
        )
    }

    public func makeFloatingTopBar(brand: AnyView, tabs: AnyView, statusPill: AnyView) -> AnyView {
        AnyView(
            FloatingGlassContainerWrapper(spacing: 14) {
                HStack(spacing: 14) {
                    brand
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .modifier(FloatingGlassCapsuleModifier(interactive: false, tint: nil, isDark: true))

                    Spacer()

                    tabs

                    Spacer()

                    statusPill
                }
            }
        )
    }

    public func makeFloatingTabBarContainer(content: AnyView) -> AnyView {
        AnyView(
            HStack(spacing: 4) {
                content
            }
            .padding(4)
            .modifier(FloatingGlassCapsuleModifier(interactive: false, tint: nil, isDark: true))
        )
    }

    public func makeFloatingTabButton(
        title: String,
        badgeCount: Int,
        badgeFill: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> AnyView {
        let label = HStack(spacing: 6) {
            Text(Self.formattedNavTitle(title))
                .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? Color.white : Color.white.opacity(0.76))
            if badgeCount > 0 {
                makeTabBadge(count: badgeCount, fill: badgeFill)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background {
            if isSelected {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.18))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(Color.white.opacity(0.28), lineWidth: 0.7)
                    )
            }
        }
        .contentShape(Capsule(style: .continuous))

        return AnyView(
            Button(action: action) {
                label
            }
            .buttonStyle(.plain)
            .animation(.spring(response: 0.24, dampingFraction: 0.8), value: isSelected)
        )
    }

    public func makeFloatingStatusPill(
        text: String,
        fill: Color,
        action: @escaping () -> Void
    ) -> AnyView {
        let accent = LiquidGlassDarkPalette.accent(for: fill, primaryAsSystemBlue: false)
        let isNeutral = LiquidGlassPalette.isNeutralFill(fill)
        let dotColor = isNeutral ? LiquidGlassDarkPalette.subtleInk : accent.tint
        let tintColor: Color? = isNeutral ? nil : accent.tint.opacity(0.24)

        return AnyView(
            Button(action: action) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 8, height: 8)
                    Text(Self.formattedNavTitle(text))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LiquidGlassDarkPalette.ink)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .modifier(FloatingGlassCapsuleModifier(interactive: true, tint: tintColor, isDark: true))
            }
            .buttonStyle(.plain)
        )
    }

    public func makeTabBadge(count: Int, fill: Color) -> AnyView {
        let accent = LiquidGlassDarkPalette.accent(for: fill, primaryAsSystemBlue: false)
        return AnyView(
            Text("\(count)")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 1.5)
                .background(
                    Capsule(style: .continuous)
                        .fill(accent.tint)
                )
        )
    }

    // MARK: - Smoked Translucent Content Layer (Zero Per-Card Blurs, 120fps)

    public func makeCard(
        content: AnyView,
        background: Color,
        borderWidth: CGFloat,
        shadowOffset: CGFloat,
        padding: CGFloat
    ) -> AnyView {
        let fillColor: Color = {
            if background == NeoPalette.surface || background == NeoPalette.canvas {
                return LiquidGlassDarkPalette.cardFill
            }
            if background == NeoPalette.coral {
                return Color(hex: 0x3D1418).opacity(0.72)
            }
            if background == NeoPalette.cyan.opacity(0.28) {
                return Color(hex: 0x10243C).opacity(0.68)
            }
            return LiquidGlassDarkPalette.cardFill
        }()

        let accentStroke: Color = {
            if background == NeoPalette.coral {
                return Color(hex: 0xFF453A).opacity(0.35)
            }
            if background == NeoPalette.cyan.opacity(0.28) {
                return Color(hex: 0x0A84FF).opacity(0.32)
            }
            return Color.black.opacity(0.32)
        }()

        return AnyView(
            content
                .padding(padding)
                .background {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(fillColor)
                        .shadow(color: Color.black.opacity(0.28), radius: 10, x: 0, y: 4)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(LiquidGlassDarkPalette.specularRim, lineWidth: 1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(accentStroke, lineWidth: 0.6)
                )
        )
    }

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
        let isNeutral = LiquidGlassPalette.isNeutralFill(fill)
        let accent = LiquidGlassDarkPalette.accent(for: fill, primaryAsSystemBlue: true)
        let textColor: Color = isNeutral ? LiquidGlassDarkPalette.ink : accent.foregroundOnSolid

        return AnyView(
            label
                .font(.system(size: 12.5, weight: .semibold, design: .default))
                .foregroundStyle(textColor)
                .padding(.horizontal, horizontalPadding + 2)
                .padding(.vertical, max(verticalPadding - 1, 6))
                .background {
                    buttonBackground(isNeutral: isNeutral, isPressed: isPressed, accent: accent)
                }
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(
                            isNeutral ? Color.white.opacity(0.18) : Color.white.opacity(0.28),
                            lineWidth: 0.8
                        )
                )
                .scaleEffect(isPressed ? 0.97 : 1.0)
                .animation(.spring(response: 0.20, dampingFraction: 0.75), value: isPressed)
        )
    }

    @ViewBuilder
    private func buttonBackground(isNeutral: Bool, isPressed: Bool, accent: LiquidGlassAccent) -> some View {
        if isNeutral {
            Capsule(style: .continuous)
                .fill(isPressed ? LiquidGlassDarkPalette.controlPressedFill : LiquidGlassDarkPalette.controlFill)
        } else {
            ZStack {
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                isPressed ? accent.deepTint : accent.tint,
                                accent.deepTint
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(isPressed ? 0.08 : 0.22), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
            }
        }
    }

    public func makeBadge(text: String, fill: Color, foreground: Color) -> AnyView {
        let isNeutral = LiquidGlassPalette.isNeutralFill(fill)
        let accent = LiquidGlassDarkPalette.accent(for: fill, primaryAsSystemBlue: false)

        return AnyView(
            Text(text)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(isNeutral ? LiquidGlassDarkPalette.secondaryInk : accent.foregroundOnSoft)
                .padding(.horizontal, 9)
                .padding(.vertical, 3.5)
                .background(
                    Capsule(style: .continuous)
                        .fill(isNeutral ? LiquidGlassDarkPalette.controlFill : accent.softFill)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(
                            isNeutral ? Color.white.opacity(0.14) : accent.tint.opacity(0.32),
                            lineWidth: 0.7
                        )
                )
        )
    }

    public func makeFolderBadge(folderName: String) -> AnyView {
        let accent = LiquidGlassDarkPalette.accent(for: NeoPalette.lavender, primaryAsSystemBlue: false)
        return AnyView(
            HStack(spacing: 4) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 9.5, weight: .semibold))
                Text(folderName)
                    .font(.system(size: 10.5, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(accent.foregroundOnSoft)
            .padding(.horizontal, 9)
            .padding(.vertical, 3.5)
            .background(
                Capsule(style: .continuous)
                    .fill(accent.softFill)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(accent.tint.opacity(0.32), lineWidth: 0.7)
            )
        )
    }

    public func makeChip(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let accent = LiquidGlassDarkPalette.accent(for: activeColor, primaryAsSystemBlue: true)
        let fg: Color = isSelected ? accent.foregroundOnSolid : LiquidGlassDarkPalette.ink
        let bg: Color = isSelected ? accent.tint : LiquidGlassDarkPalette.controlFill
        let border: Color = isSelected ? Color.white.opacity(0.30) : Color.white.opacity(0.14)

        return AnyView(
            Button(action: action) {
                Text(label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(fg)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(bg)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(border, lineWidth: 0.75)
                    )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeCompactTogglePill(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let accent = LiquidGlassDarkPalette.accent(for: activeColor, primaryAsSystemBlue: true)
        return AnyView(
            Button(action: action) {
                Text(label)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : LiquidGlassDarkPalette.secondaryInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isSelected ? accent.tint : LiquidGlassDarkPalette.controlFill)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(isSelected ? Color.white.opacity(0.25) : Color.white.opacity(0.14), lineWidth: 0.6)
                    )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeMenuPill(title: String, fill: Color) -> AnyView {
        let accent = LiquidGlassDarkPalette.accent(for: fill, primaryAsSystemBlue: true)
        return AnyView(
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8.5, weight: .semibold))
            }
            .foregroundStyle(accent.foregroundOnSoft)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(accent.softFill)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(accent.tint.opacity(0.34), lineWidth: 0.75)
            )
        )
    }

    public func makeCheckbox(isChecked: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let accent = LiquidGlassDarkPalette.appleBlue
        return AnyView(
            Button(action: action) {
                ZStack {
                    if isChecked {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(accent.tint)
                            .frame(width: 20, height: 20)
                        Image(systemName: "checkmark")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(.white)
                    } else {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 20, height: 20)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(Color.white.opacity(0.28), lineWidth: 1)
                            )
                    }
                }
            }
            .buttonStyle(.plain)
        )
    }

    public func makeToggleSwitch(isOn: Bool, activeColor: Color) -> AnyView {
        AnyView(
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule(style: .continuous)
                    .fill(isOn ? Color(hex: 0x30D158) : Color.white.opacity(0.18))
                    .frame(width: 46, height: 25)

                Capsule(style: .continuous)
                    .fill(Color.white)
                    .frame(width: 25, height: 21)
                    .padding(2)
            }
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: isOn)
        )
    }

    public func makeProgressBar(value: Double, fill: Color, height: CGFloat) -> AnyView {
        let accent = LiquidGlassDarkPalette.accent(for: fill, primaryAsSystemBlue: true)
        return AnyView(
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.12))

                    let fillWidth = max(0, geo.size.width * value)
                    if fillWidth > 0 {
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [accent.tint, accent.deepTint],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: fillWidth)
                            .animation(.easeOut(duration: 0.14), value: value)
                    }
                }
            }
            .frame(height: max(height - 5, 8))
        )
    }

    public func makeStatBlock(title: String, count: Int, fill: Color) -> AnyView {
        let accent = LiquidGlassDarkPalette.accent(for: fill, primaryAsSystemBlue: false)
        return AnyView(
            HStack(spacing: 8) {
                Circle()
                    .fill(accent.tint)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(LiquidGlassDarkPalette.secondaryInk)
                Text("\(count)")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(LiquidGlassDarkPalette.ink)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 7.5)
            .background {
                Capsule(style: .continuous)
                    .fill(LiquidGlassDarkPalette.cardFill)
                    .shadow(color: Color.black.opacity(0.22), radius: 5, x: 0, y: 2)
            }
            .overlay(
                Capsule(style: .continuous)
                    .stroke(LiquidGlassDarkPalette.specularRim, lineWidth: 0.9)
            )
        )
    }

    public func makeSectionHeaderTitle(_ title: String) -> AnyView {
        AnyView(
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .tracking(0.2)
                .foregroundStyle(LiquidGlassDarkPalette.ink)
        )
    }

    public func makeRecessedSurface(content: AnyView, cornerRadius: CGFloat) -> AnyView {
        let r = max(cornerRadius, 10)
        return AnyView(
            content
                .background(LiquidGlassDarkPalette.recessedFill)
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .stroke(Color.white.opacity(0.16), lineWidth: 0.9)
                )
        )
    }

    public func makeSubCardSurface(content: AnyView, isDimmed: Bool, tintColor: Color?) -> AnyView {
        AnyView(
            content
                .background(tintColor ?? LiquidGlassDarkPalette.subCardFill)
                .opacity(isDimmed ? 0.56 : 1.0)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(Color.white.opacity(0.13), lineWidth: 0.75)
                )
        )
    }

    private static func formattedNavTitle(_ raw: String) -> String {
        raw.split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }
            .joined(separator: " ")
    }

    public func drawAppIcon(in cg: CGContext, size s: CGFloat) {
        // Modern macOS Dark Mode Liquid Glass icon (obsidian-midnight glass + luminous refraction)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let margin = s * 0.09
        let bodySize = s - margin * 2
        let bodyRect = CGRect(x: margin, y: margin - s * 0.008, width: bodySize, height: bodySize)
        let corner = bodySize * 0.23
        let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

        // 1. Deep elevation shadow
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.024), blur: s * 0.065, color: ThemeIconGeometry.rgba(0, 0, 0, 0.55))
        cg.setFillColor(ThemeIconGeometry.rgba(0.06, 0.09, 0.16))
        cg.addPath(bodyPath)
        cg.fillPath()
        cg.restoreGState()

        // 2. Midnight obsidian-cobalt optical backdrop
        cg.saveGState()
        cg.addPath(bodyPath)
        cg.clip()

        let bgColors = [
            ThemeIconGeometry.rgba(0.11, 0.18, 0.34),
            ThemeIconGeometry.rgba(0.06, 0.09, 0.17),
            ThemeIconGeometry.rgba(0.03, 0.05, 0.10)
        ] as CFArray
        if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.55, 1.0]) {
            cg.drawLinearGradient(
                bgGrad,
                start: CGPoint(x: bodyRect.minX, y: bodyRect.minY),
                end: CGPoint(x: bodyRect.maxX, y: bodyRect.maxY),
                options: []
            )
        }

        // Luminous Apple Blue caustic refraction bloom
        let bloomColors = [
            ThemeIconGeometry.rgba(0.18, 0.64, 1.0, 0.52),
            ThemeIconGeometry.rgba(0.32, 0.42, 0.98, 0.18),
            ThemeIconGeometry.rgba(0.0, 0.0, 0.0, 0.0)
        ] as CFArray
        if let bloomGrad = CGGradient(colorsSpace: colorSpace, colors: bloomColors, locations: [0.0, 0.46, 1.0]) {
            cg.drawRadialGradient(
                bloomGrad,
                startCenter: CGPoint(x: bodyRect.minX + bodySize * 0.32, y: bodyRect.minY + bodySize * 0.24),
                startRadius: 0,
                endCenter: CGPoint(x: bodyRect.minX + bodySize * 0.32, y: bodyRect.minY + bodySize * 0.24),
                endRadius: bodySize * 0.72,
                options: []
            )
        }
        cg.restoreGState()

        // Outer subtle specular rim
        cg.setStrokeColor(ThemeIconGeometry.rgba(0.75, 0.88, 1.0, 0.38))
        cg.setLineWidth(max(2.0, s * 0.009))
        cg.addPath(bodyPath)
        cg.strokePath()

        // 3. Concentric floating smoked Liquid Glass inner squircle
        let plateInset = bodySize * 0.14
        let plateRect = bodyRect.insetBy(dx: plateInset, dy: plateInset)
        let plateCorner = corner * 0.68
        let platePath = CGPath(roundedRect: plateRect, cornerWidth: plateCorner, cornerHeight: plateCorner, transform: nil)

        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.014), blur: s * 0.036, color: ThemeIconGeometry.rgba(0, 0, 0, 0.42))
        cg.addPath(platePath)
        cg.clip()

        let glassLayerColors = [
            ThemeIconGeometry.rgba(0.55, 0.78, 1.0, 0.28),
            ThemeIconGeometry.rgba(0.18, 0.26, 0.42, 0.26),
            ThemeIconGeometry.rgba(0.45, 0.65, 1.0, 0.18)
        ] as CFArray
        if let glassGrad = CGGradient(colorsSpace: colorSpace, colors: glassLayerColors, locations: [0.0, 0.55, 1.0]) {
            cg.drawLinearGradient(
                glassGrad,
                start: CGPoint(x: plateRect.minX, y: plateRect.minY),
                end: CGPoint(x: plateRect.maxX, y: plateRect.maxY),
                options: []
            )
        }
        cg.restoreGState()

        cg.setStrokeColor(ThemeIconGeometry.rgba(0.82, 0.92, 1.0, 0.55))
        cg.setLineWidth(max(1.8, s * 0.007))
        cg.addPath(platePath)
        cg.strokePath()

        // 4. Luminous ice-white floating download arrow with soft cyan glow
        let arrowBounds = plateRect.insetBy(dx: plateRect.width * 0.09, dy: plateRect.height * 0.09)
        let arrowPath = ThemeIconGeometry.makeDownloadArrowPath(in: arrowBounds)

        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: 0), blur: s * 0.032, color: ThemeIconGeometry.rgba(0.22, 0.68, 1.0, 0.65))
        cg.setFillColor(ThemeIconGeometry.rgba(0.95, 0.98, 1.0, 0.98))
        cg.addPath(arrowPath)
        cg.fillPath()
        cg.restoreGState()
    }
}
