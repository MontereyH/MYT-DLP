import CoreGraphics
import SwiftUI
import MYTDLPCore

// MARK: - Apple Liquid Glass (Modern macOS) Palette

public struct LiquidGlassAccent: Sendable {
    public let tint: Color
    public let deepTint: Color
    public let softFill: Color
    public let foregroundOnSoft: Color
    public let foregroundOnSolid: Color
}

public enum LiquidGlassPalette {
    // Modern macOS HIG semantic neutrals (content layer)
    public static let canvas = Color(hex: 0xF3F4F8)
    public static let cardSurface = Color.white
    public static let subCardSurface = Color(hex: 0xF7F8FA)
    public static let controlFill = Color(hex: 0xEFF1F6)
    public static let controlPressedFill = Color(hex: 0xE2E6EE)
    public static let ink = Color(hex: 0x1D1D1F)
    public static let secondaryInk = Color(hex: 0x515154)
    public static let subtleInk = Color(hex: 0x6E6E73)
    public static let hairline = Color.black.opacity(0.08)

    public static let specularRim = LinearGradient(
        stops: [
            .init(color: Color.white.opacity(0.95), location: 0.0),
            .init(color: Color.white.opacity(0.28), location: 0.48),
            .init(color: Color.white.opacity(0.65), location: 1.0)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static let appleBlue = LiquidGlassAccent(
        tint: Color(hex: 0x007AFF),
        deepTint: Color(hex: 0x0062D1),
        softFill: Color(hex: 0x007AFF).opacity(0.12),
        foregroundOnSoft: Color(hex: 0x005EC4),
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
                softFill: Color(hex: 0xFF9F0A).opacity(0.14),
                foregroundOnSoft: Color(hex: 0x9A4F00),
                foregroundOnSolid: .white
            )

        case NeoPalette.cyan:
            return LiquidGlassAccent(
                tint: Color(hex: 0x0A84FF),
                deepTint: Color(hex: 0x0062CC),
                softFill: Color(hex: 0x32ADE6).opacity(0.14),
                foregroundOnSoft: Color(hex: 0x006699),
                foregroundOnSolid: .white
            )

        case NeoPalette.coral:
            return LiquidGlassAccent(
                tint: Color(hex: 0xFF3B30),
                deepTint: Color(hex: 0xD7261C),
                softFill: Color(hex: 0xFF3B30).opacity(0.12),
                foregroundOnSoft: Color(hex: 0xC61D15),
                foregroundOnSolid: .white
            )

        case NeoPalette.magenta:
            return LiquidGlassAccent(
                tint: Color(hex: 0xFF2D55),
                deepTint: Color(hex: 0xD61A40),
                softFill: Color(hex: 0xFF2D55).opacity(0.12),
                foregroundOnSoft: Color(hex: 0xBF1336),
                foregroundOnSolid: .white
            )

        case NeoPalette.mint:
            return LiquidGlassAccent(
                tint: Color(hex: 0x28CD41),
                deepTint: Color(hex: 0x1A9E31),
                softFill: Color(hex: 0x30D158).opacity(0.14),
                foregroundOnSoft: Color(hex: 0x147A26),
                foregroundOnSolid: .white
            )

        case NeoPalette.lavender:
            return LiquidGlassAccent(
                tint: Color(hex: 0x5856D6),
                deepTint: Color(hex: 0x3E3CB5),
                softFill: Color(hex: 0x5856D6).opacity(0.12),
                foregroundOnSoft: Color(hex: 0x3D3BB0),
                foregroundOnSolid: .white
            )

        case NeoPalette.orange:
            return LiquidGlassAccent(
                tint: Color(hex: 0xFF9500),
                deepTint: Color(hex: 0xD67600),
                softFill: Color(hex: 0xFF9500).opacity(0.14),
                foregroundOnSoft: Color(hex: 0xA85700),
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

    public static func isNeutralFill(_ color: Color) -> Bool {
        color == NeoPalette.surface || color == NeoPalette.mutedSurface || color == NeoPalette.canvas
    }
}

// MARK: - Native Liquid Glass Modifiers (Floating Navigation Layer Only)

struct FloatingGlassCapsuleModifier: ViewModifier {
    let interactive: Bool
    let tint: Color?
    let isDark: Bool

    init(interactive: Bool, tint: Color?, isDark: Bool = false) {
        self.interactive = interactive
        self.tint = tint
        self.isDark = isDark
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            let base: Glass = {
                var g = Glass.regular
                if let tint {
                    g = g.tint(tint)
                }
                if interactive {
                    g = g.interactive()
                }
                return g
            }()
            content
                .glassEffect(base, in: Capsule(style: .continuous))
        } else {
            content
                .background {
                    ZStack {
                        Capsule(style: .continuous)
                            .fill(.ultraThinMaterial)
                        Capsule(style: .continuous)
                            .fill(
                                tint?.opacity(isDark ? 0.24 : 0.18)
                                    ?? (isDark ? Color.white.opacity(0.10) : Color.white.opacity(0.58))
                            )
                    }
                    .shadow(color: Color.black.opacity(isDark ? 0.28 : 0.08), radius: 8, x: 0, y: 3)
                }
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(
                            isDark
                                ? LinearGradient(
                                    colors: [Color.white.opacity(0.32), Color.white.opacity(0.08), Color.white.opacity(0.18)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                                : LiquidGlassPalette.specularRim,
                            lineWidth: 1
                        )
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(Color.black.opacity(isDark ? 0.35 : 0.07), lineWidth: 0.5)
                )
        }
    }
}

struct FloatingGlassContainerWrapper<Content: View>: View {
    let spacing: CGFloat
    let content: Content

    init(spacing: CGFloat = 14, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    @ViewBuilder
    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

// MARK: - Apple Liquid Glass Theme Implementation

@MainActor
public struct LiquidGlassThemeStyle: AppThemeStyle {
    public let id: AppTheme = .liquidGlass

    public var primaryTextColor: Color { LiquidGlassPalette.ink }
    public var secondaryTextColor: Color { LiquidGlassPalette.secondaryInk }
    public var subtleTextColor: Color { LiquidGlassPalette.subtleInk }
    public var dividerColor: Color { Color.black.opacity(0.08) }
    public var dividerWidth: CGFloat { 1 }
    public var titleFontWeight: Font.Weight { .semibold }
    public var titleEmbossColor: Color { .clear }
    public var thumbnailCornerRadius: CGFloat { 8 }
    public var thumbnailBorderColor: Color { Color.black.opacity(0.08) }
    public var thumbnailBorderWidth: CGFloat { 0.8 }
    public var selectedChoiceTint: Color { Color(hex: 0x007AFF).opacity(0.10) }
    public var usesFloatingTopBar: Bool { true }
    public var usesTranslucentWindow: Bool { true }
    public var preferredColorScheme: ColorScheme { .light }
    public var placeholderTextColor: Color { Color.black.opacity(0.42) }
    public var placeholderSurfaceColor: Color { Color.white.opacity(0.55) }
    public var progressTintColor: Color { LiquidGlassPalette.appleBlue.tint }

    public init() {}

    // MARK: - Translucent Glass Window Backdrop (Single Hardware WindowServer Blur)

    public func makeCanvasBackground() -> AnyView {
        AnyView(
            ZStack {
                BehindWindowGlassView(material: .hudWindow, isDark: false)
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.28),
                        Color(hex: 0xE8F0FA).opacity(0.18),
                        Color.white.opacity(0.22)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            .ignoresSafeArea()
        )
    }

    // MARK: - Floating Navigation Layer (True Liquid Glass)

    public func makeTopBarBackground() -> AnyView {
        // Whisper-soft top scroll-edge luminance fade so cards glide gracefully beneath glass pills
        AnyView(
            LinearGradient(
                stops: [
                    .init(color: Color.white.opacity(0.32), location: 0.0),
                    .init(color: Color.white.opacity(0.10), location: 0.60),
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
            Image(nsImage: AppIconManager.iconImage(for: .liquidGlass))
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
                        .modifier(FloatingGlassCapsuleModifier(interactive: false, tint: nil))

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
            .modifier(FloatingGlassCapsuleModifier(interactive: false, tint: nil))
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
                .foregroundStyle(isSelected ? Color(hex: 0x0066D6) : LiquidGlassPalette.ink)
            if badgeCount > 0 {
                makeTabBadge(count: badgeCount, fill: badgeFill)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background {
            if isSelected {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.92))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(Color.black.opacity(0.06), lineWidth: 0.5)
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
        let accent = LiquidGlassPalette.accent(for: fill, primaryAsSystemBlue: false)
        let isNeutral = LiquidGlassPalette.isNeutralFill(fill)
        let dotColor = isNeutral ? LiquidGlassPalette.subtleInk : accent.tint
        let tintColor: Color? = isNeutral ? nil : accent.tint.opacity(0.18)

        return AnyView(
            Button(action: action) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 8, height: 8)
                    Text(Self.formattedNavTitle(text))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(isNeutral ? LiquidGlassPalette.secondaryInk : LiquidGlassPalette.ink)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .modifier(FloatingGlassCapsuleModifier(interactive: true, tint: tintColor))
            }
            .buttonStyle(.plain)
        )
    }

    public func makeTabBadge(count: Int, fill: Color) -> AnyView {
        let accent = LiquidGlassPalette.accent(for: fill, primaryAsSystemBlue: false)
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

    // MARK: - Content Layer Surfaces (Translucent Glass Sheets Over Window Glass — Zero Per-Card Blurs)

    public func makeCard(
        content: AnyView,
        background: Color,
        borderWidth: CGFloat,
        shadowOffset: CGFloat,
        padding: CGFloat
    ) -> AnyView {
        let fillColor: Color = {
            if background == NeoPalette.surface || background == NeoPalette.canvas {
                return Color.white.opacity(0.62)
            }
            if background == NeoPalette.coral {
                return Color(hex: 0xFFECEC).opacity(0.78)
            }
            if background == NeoPalette.cyan.opacity(0.28) {
                return Color(hex: 0xE6F2FF).opacity(0.72)
            }
            return Color.white.opacity(0.62)
        }()

        let borderColor: Color = {
            if background == NeoPalette.coral {
                return Color(hex: 0xFF3B30).opacity(0.28)
            }
            if background == NeoPalette.cyan.opacity(0.28) {
                return Color(hex: 0x007AFF).opacity(0.24)
            }
            return Color.black.opacity(0.07)
        }()

        return AnyView(
            content
                .padding(padding)
                .background {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(fillColor)
                        .shadow(color: Color.black.opacity(0.055), radius: 7, x: 0, y: 2.5)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(LiquidGlassPalette.specularRim, lineWidth: 1.1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(borderColor, lineWidth: 0.6)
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
        let accent = LiquidGlassPalette.accent(for: fill, primaryAsSystemBlue: true)
        let textColor: Color = isNeutral ? LiquidGlassPalette.ink : accent.foregroundOnSolid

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
                            isNeutral ? Color.black.opacity(0.09) : Color.white.opacity(0.28),
                            lineWidth: 0.75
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
                .fill(isPressed ? LiquidGlassPalette.controlPressedFill : LiquidGlassPalette.controlFill)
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
                            colors: [Color.white.opacity(isPressed ? 0.08 : 0.24), Color.clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
            }
        }
    }

    public func makeBadge(text: String, fill: Color, foreground: Color) -> AnyView {
        let isNeutral = LiquidGlassPalette.isNeutralFill(fill)
        let accent = LiquidGlassPalette.accent(for: fill, primaryAsSystemBlue: false)

        return AnyView(
            Text(text)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(isNeutral ? LiquidGlassPalette.secondaryInk : accent.foregroundOnSoft)
                .padding(.horizontal, 9)
                .padding(.vertical, 3.5)
                .background(
                    Capsule(style: .continuous)
                        .fill(isNeutral ? LiquidGlassPalette.controlFill : accent.softFill)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(
                            isNeutral ? Color.black.opacity(0.06) : accent.tint.opacity(0.20),
                            lineWidth: 0.6
                        )
                )
        )
    }

    public func makeFolderBadge(folderName: String) -> AnyView {
        let accent = LiquidGlassPalette.accent(for: NeoPalette.lavender, primaryAsSystemBlue: false)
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
                    .stroke(accent.tint.opacity(0.20), lineWidth: 0.6)
            )
        )
    }

    public func makeChip(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let accent = LiquidGlassPalette.accent(for: activeColor, primaryAsSystemBlue: true)
        let fg: Color = isSelected ? accent.foregroundOnSolid : LiquidGlassPalette.ink
        let bg: Color = isSelected ? accent.tint : LiquidGlassPalette.controlFill
        let border: Color = isSelected ? Color.white.opacity(0.25) : Color.black.opacity(0.07)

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
                            .stroke(border, lineWidth: 0.7)
                    )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeCompactTogglePill(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let accent = LiquidGlassPalette.accent(for: activeColor, primaryAsSystemBlue: true)
        return AnyView(
            Button(action: action) {
                Text(label)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : LiquidGlassPalette.secondaryInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isSelected ? accent.tint : LiquidGlassPalette.controlFill)
                    )
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(isSelected ? Color.clear : Color.black.opacity(0.07), lineWidth: 0.6)
                    )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeMenuPill(title: String, fill: Color) -> AnyView {
        let accent = LiquidGlassPalette.accent(for: fill, primaryAsSystemBlue: true)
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
                    .stroke(accent.tint.opacity(0.22), lineWidth: 0.7)
            )
        )
    }

    public func makeCheckbox(isChecked: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let accent = LiquidGlassPalette.appleBlue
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
                            .fill(Color.white)
                            .frame(width: 20, height: 20)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(Color.black.opacity(0.20), lineWidth: 1)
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
                    .fill(isOn ? Color(hex: 0x34C759) : Color.black.opacity(0.14))
                    .frame(width: 46, height: 25)

                Capsule(style: .continuous)
                    .fill(Color.white)
                    .frame(width: 25, height: 21)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(Color.black.opacity(0.06), lineWidth: 0.5)
                    )
                    .padding(2)
            }
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: isOn)
        )
    }

    public func makeProgressBar(value: Double, fill: Color, height: CGFloat) -> AnyView {
        let accent = LiquidGlassPalette.accent(for: fill, primaryAsSystemBlue: true)
        return AnyView(
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.black.opacity(0.07))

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
        let accent = LiquidGlassPalette.accent(for: fill, primaryAsSystemBlue: false)
        return AnyView(
            HStack(spacing: 8) {
                Circle()
                    .fill(accent.tint)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.secondaryInk)
                Text("\(count)")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(LiquidGlassPalette.ink)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 7.5)
            .background {
                Capsule(style: .continuous)
                    .fill(Color.white)
                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 1.5)
            }
            .overlay(
                Capsule(style: .continuous)
                    .stroke(Color.black.opacity(0.07), lineWidth: 0.6)
            )
        )
    }

    public func makeSectionHeaderTitle(_ title: String) -> AnyView {
        AnyView(
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .tracking(0.2)
                .foregroundStyle(LiquidGlassPalette.ink)
        )
    }

    public func makeRecessedSurface(content: AnyView, cornerRadius: CGFloat) -> AnyView {
        let r = max(cornerRadius, 10)
        return AnyView(
            content
                .background(Color.white.opacity(0.72))
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .stroke(Color.black.opacity(0.11), lineWidth: 0.9)
                )
        )
    }

    public func makeSubCardSurface(content: AnyView, isDimmed: Bool, tintColor: Color?) -> AnyView {
        AnyView(
            content
                .background(tintColor ?? Color.white.opacity(0.48))
                .opacity(isDimmed ? 0.60 : 1.0)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(Color.white.opacity(0.75), lineWidth: 0.9)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(Color.black.opacity(0.06), lineWidth: 0.5)
                )
        )
    }

    private static func formattedNavTitle(_ raw: String) -> String {
        raw.split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }
            .joined(separator: " ")
    }

    public func drawAppIcon(in cg: CGContext, size s: CGFloat) {
        // Modern macOS 26 Liquid Glass layered translucent squircle icon (Icon Composer composition)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let margin = s * 0.09
        let bodySize = s - margin * 2
        let bodyRect = CGRect(x: margin, y: margin - s * 0.008, width: bodySize, height: bodySize)
        let corner = bodySize * 0.23
        let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

        // 1. Soft modern macOS ambient elevation shadow
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.024), blur: s * 0.065, color: ThemeIconGeometry.rgba(0.0, 0.24, 0.62, 0.30))
        cg.setFillColor(ThemeIconGeometry.rgba(0.15, 0.56, 1.0))
        cg.addPath(bodyPath)
        cg.fillPath()
        cg.restoreGState()

        // 2. Luminous sky-to-cobalt-to-periwinkle optical gradient backdrop
        cg.saveGState()
        cg.addPath(bodyPath)
        cg.clip()

        let bgColors = [
            ThemeIconGeometry.rgba(0.46, 0.84, 1.00),
            ThemeIconGeometry.rgba(0.06, 0.52, 1.00),
            ThemeIconGeometry.rgba(0.32, 0.36, 0.94)
        ] as CFArray
        if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.54, 1.0]) {
            cg.drawLinearGradient(
                bgGrad,
                start: CGPoint(x: bodyRect.minX, y: bodyRect.minY),
                end: CGPoint(x: bodyRect.maxX, y: bodyRect.maxY),
                options: []
            )
        }

        // Ambient caustic glass bloom inside icon
        let bloomColors = [
            ThemeIconGeometry.rgba(1.0, 1.0, 1.0, 0.52),
            ThemeIconGeometry.rgba(0.62, 0.92, 1.0, 0.14),
            ThemeIconGeometry.rgba(1.0, 1.0, 1.0, 0.0)
        ] as CFArray
        if let bloomGrad = CGGradient(colorsSpace: colorSpace, colors: bloomColors, locations: [0.0, 0.45, 1.0]) {
            cg.drawRadialGradient(
                bloomGrad,
                startCenter: CGPoint(x: bodyRect.minX + bodySize * 0.28, y: bodyRect.minY + bodySize * 0.22),
                startRadius: 0,
                endCenter: CGPoint(x: bodyRect.minX + bodySize * 0.28, y: bodyRect.minY + bodySize * 0.22),
                endRadius: bodySize * 0.68,
                options: []
            )
        }
        cg.restoreGState()

        // Outer glass specular rim on squircle
        cg.saveGState()
        cg.setStrokeColor(ThemeIconGeometry.rgba(1, 1, 1, 0.72))
        cg.setLineWidth(max(2.0, s * 0.011))
        cg.addPath(bodyPath)
        cg.strokePath()
        cg.restoreGState()

        // 3. Concentric floating frosted Liquid Glass inner plate
        let plateInset = bodySize * 0.14
        let plateRect = bodyRect.insetBy(dx: plateInset, dy: plateInset)
        let plateCorner = corner * 0.68
        let platePath = CGPath(roundedRect: plateRect, cornerWidth: plateCorner, cornerHeight: plateCorner, transform: nil)

        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.014), blur: s * 0.036, color: ThemeIconGeometry.rgba(0.02, 0.14, 0.44, 0.24))
        cg.addPath(platePath)
        cg.clip()

        let glassLayerColors = [
            ThemeIconGeometry.rgba(1.0, 1.0, 1.0, 0.52),
            ThemeIconGeometry.rgba(0.88, 0.96, 1.0, 0.24),
            ThemeIconGeometry.rgba(1.0, 1.0, 1.0, 0.34)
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

        cg.setStrokeColor(ThemeIconGeometry.rgba(1, 1, 1, 0.88))
        cg.setLineWidth(max(1.8, s * 0.008))
        cg.addPath(platePath)
        cg.strokePath()

        // 4. Floating luminous translucent-white glass download arrow
        let arrowBounds = plateRect.insetBy(dx: plateRect.width * 0.09, dy: plateRect.height * 0.09)
        let arrowPath = ThemeIconGeometry.makeDownloadArrowPath(in: arrowBounds)

        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.028, color: ThemeIconGeometry.rgba(0.03, 0.16, 0.48, 0.34))
        cg.setFillColor(ThemeIconGeometry.rgba(1, 1, 1, 0.96))
        cg.addPath(arrowPath)
        cg.fillPath()
        cg.restoreGState()

        cg.setStrokeColor(ThemeIconGeometry.rgba(1, 1, 1, 0.98))
        cg.setLineWidth(max(1.0, s * 0.004))
        cg.setLineJoin(.round)
        cg.addPath(arrowPath)
        cg.strokePath()
    }
}
