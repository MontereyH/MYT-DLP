import AppKit
import CoreGraphics
import SwiftUI
import MYTDLPCore

// MARK: - Classic macOS (Pre-Yosemite OS X 10.6–10.9 Aqua) Palette

public struct ClassicMacOSTone: Sendable {
    public let top: Color
    public let mid: Color
    public let bottom: Color
    public let bottomGlow: Color
    public let border: Color
    public let textColor: Color
    public let textIsLight: Bool
    public let isGlossyGel: Bool

    public var gradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: top, location: 0.0),
                .init(color: mid, location: 0.48),
                .init(color: bottom, location: 0.88),
                .init(color: bottomGlow, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    public var pressedGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: bottom, location: 0.0),
                .init(color: mid, location: 0.55),
                .init(color: top.opacity(0.92), location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

public enum ClassicMacOSPalette {
    // Classic Mac OS X Snow Leopard / Mavericks neutral chrome tokens
    public static let ink = Color(hex: 0x222222)
    public static let mutedInk = Color(hex: 0x555555)
    public static let subtleInk = Color(hex: 0x6E6E6E)
    public static let border = Color(hex: 0xB3B3B3)
    public static let controlBorder = Color(hex: 0x8F8F8F)
    public static let darkBorder = Color(hex: 0x7A7A7A)
    public static let aquaFocusBlue = Color(hex: 0x4A90E2)

    // Classic OS X unified window metallic toolbar gradient
    public static let toolbarGradient = LinearGradient(
        stops: [
            .init(color: Color(hex: 0xEAEAEA), location: 0.0),
            .init(color: Color(hex: 0xD6D6D6), location: 0.50),
            .init(color: Color(hex: 0xC2C2C2), location: 1.0)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    // Classic OS X NSBox group box panel
    public static let panelGradient = LinearGradient(
        colors: [Color(hex: 0xFAFAFA), Color(hex: 0xF1F1F1)],
        startPoint: .top,
        endPoint: .bottom
    )

    // Classic OS X row/sub-card inset plate
    public static let subCardGradient = LinearGradient(
        colors: [Color(hex: 0xFFFFFF), Color(hex: 0xF5F5F5)],
        startPoint: .top,
        endPoint: .bottom
    )

    // Classic Aqua blue gel (iconic OS X primary button & active control)
    public static let aquaBlue = ClassicMacOSTone(
        top: Color(hex: 0x78C0FF),
        mid: Color(hex: 0x2B84F4),
        bottom: Color(hex: 0x1766D6),
        bottomGlow: Color(hex: 0x56ADFF),
        border: Color(hex: 0x1B54A6),
        textColor: .white,
        textIsLight: true,
        isGlossyGel: true
    )

    // Classic OS X standard white/silver push button
    public static let silverButton = ClassicMacOSTone(
        top: Color(hex: 0xFFFFFF),
        mid: Color(hex: 0xF1F1F1),
        bottom: Color(hex: 0xDDDDDD),
        bottomGlow: Color(hex: 0xE7E7E7),
        border: Color(hex: 0x919191),
        textColor: Color(hex: 0x222222),
        textIsLight: false,
        isGlossyGel: false
    )

    // Classic OS X recessed graphite / muted silver button
    public static let graphiteSilver = ClassicMacOSTone(
        top: Color(hex: 0xECECEC),
        mid: Color(hex: 0xDCDCDC),
        bottom: Color(hex: 0xC9C9C9),
        bottomGlow: Color(hex: 0xD5D5D5),
        border: Color(hex: 0x8A8A8A),
        textColor: Color(hex: 0x242424),
        textIsLight: false,
        isGlossyGel: false
    )

    public static func tone(for semanticColor: Color, preferAquaPrimary: Bool = true) -> ClassicMacOSTone {
        switch semanticColor {
        case NeoPalette.yellow:
            if preferAquaPrimary {
                return aquaBlue
            }
            return ClassicMacOSTone(
                top: Color(hex: 0xFFE685),
                mid: Color(hex: 0xF0BC34),
                bottom: Color(hex: 0xCE9312),
                bottomGlow: Color(hex: 0xF5CE5C),
                border: Color(hex: 0x996B08),
                textColor: Color(hex: 0x2B1E02),
                textIsLight: false,
                isGlossyGel: true
            )

        case NeoPalette.cyan:
            return aquaBlue

        case NeoPalette.coral:
            return ClassicMacOSTone(
                top: Color(hex: 0xF87A7A),
                mid: Color(hex: 0xD93838),
                bottom: Color(hex: 0xB31F22),
                bottomGlow: Color(hex: 0xE75858),
                border: Color(hex: 0x801518),
                textColor: .white,
                textIsLight: true,
                isGlossyGel: true
            )

        case NeoPalette.magenta:
            return ClassicMacOSTone(
                top: Color(hex: 0xF47EB8),
                mid: Color(hex: 0xCF3C86),
                bottom: Color(hex: 0xA62063),
                bottomGlow: Color(hex: 0xE25B9E),
                border: Color(hex: 0x781546),
                textColor: .white,
                textIsLight: true,
                isGlossyGel: true
            )

        case NeoPalette.mint:
            return ClassicMacOSTone(
                top: Color(hex: 0x77DF8F),
                mid: Color(hex: 0x35AE56),
                bottom: Color(hex: 0x1F8A3E),
                bottomGlow: Color(hex: 0x5CC978),
                border: Color(hex: 0x16682D),
                textColor: .white,
                textIsLight: true,
                isGlossyGel: true
            )

        case NeoPalette.lavender:
            return ClassicMacOSTone(
                top: Color(hex: 0xB79BF4),
                mid: Color(hex: 0x7F5CD6),
                bottom: Color(hex: 0x5B39B0),
                bottomGlow: Color(hex: 0x9E7EE6),
                border: Color(hex: 0x45288C),
                textColor: .white,
                textIsLight: true,
                isGlossyGel: true
            )

        case NeoPalette.orange:
            return ClassicMacOSTone(
                top: Color(hex: 0xFFBC6E),
                mid: Color(hex: 0xEB8024),
                bottom: Color(hex: 0xC65D0B),
                bottomGlow: Color(hex: 0xF59F4D),
                border: Color(hex: 0x914205),
                textColor: .white,
                textIsLight: true,
                isGlossyGel: true
            )

        case NeoPalette.mutedSurface, NeoPalette.canvas:
            return graphiteSilver

        default:
            return silverButton
        }
    }
}

/// Backward-compatible alias if any caller still references `SkeuoPalette`.
public typealias SkeuoPalette = ClassicMacOSPalette

// MARK: - Classic macOS (Pre-Yosemite) Theme Implementation

@MainActor
public struct ClassicMacOSThemeStyle: AppThemeStyle {
    public let id: AppTheme = .classicMacOS

    public var primaryTextColor: Color { ClassicMacOSPalette.ink }
    public var secondaryTextColor: Color { ClassicMacOSPalette.mutedInk }
    public var subtleTextColor: Color { ClassicMacOSPalette.subtleInk }
    public var dividerColor: Color { ClassicMacOSPalette.border }
    public var dividerWidth: CGFloat { 1 }
    public var titleFontWeight: Font.Weight { .semibold }
    public var titleEmbossColor: Color { Color.white.opacity(0.85) }
    public var thumbnailCornerRadius: CGFloat { 4 }
    public var thumbnailBorderColor: Color { ClassicMacOSPalette.controlBorder }
    public var thumbnailBorderWidth: CGFloat { 1 }
    public var selectedChoiceTint: Color { Color(hex: 0xDCEBFF) }

    // Pre-rendered 1-time GPU tile textures (replaces expensive per-frame Canvas loops)
    private static let pinstripeTile: NSImage = {
        let size = NSSize(width: 4, height: 4)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.28).setFill()
        NSRect(x: 0, y: 0, width: 4, height: 1).fill()
        image.unlockFocus()
        return image
    }()

    private static let aquaProgressStripeTile: NSImage = {
        let size = NSSize(width: 16, height: 16)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.20).setFill()
        for offset in [-16.0, 0.0, 16.0] {
            let path = NSBezierPath()
            path.move(to: NSPoint(x: offset, y: 0))
            path.line(to: NSPoint(x: offset + 6, y: 0))
            path.line(to: NSPoint(x: offset + 16, y: 16))
            path.line(to: NSPoint(x: offset + 10, y: 16))
            path.close()
            path.fill()
        }
        image.unlockFocus()
        return image
    }()

    public init() {}

    public func makeCanvasBackground() -> AnyView {
        AnyView(
            ZStack {
                LinearGradient(
                    colors: [Color(hex: 0xEAEAEA), Color(hex: 0xE2E2E2)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                Image(nsImage: Self.pinstripeTile)
                    .resizable(resizingMode: .tile)
            }
            .ignoresSafeArea()
        )
    }

    public func makeTopBarBackground() -> AnyView {
        AnyView(
            ZStack(alignment: .top) {
                ClassicMacOSPalette.toolbarGradient
                Color.white.opacity(0.82).frame(height: 1)
            }
        )
    }

    public func makeHeaderDivider() -> AnyView {
        AnyView(
            VStack(spacing: 0) {
                Rectangle()
                    .fill(Color(hex: 0x7E7E7E))
                    .frame(height: 1)
                Rectangle()
                    .fill(Color.white.opacity(0.8))
                    .frame(height: 1)
            }
        )
    }

    public func makeBrandMark() -> AnyView {
        AnyView(
            Image(nsImage: AppIconManager.iconImage(for: .classicMacOS))
                .resizable()
                .interpolation(.high)
                .frame(width: 40, height: 40)
        )
    }

    public func makeTabBadge(count: Int, fill: Color) -> AnyView {
        let tone = ClassicMacOSPalette.tone(for: fill, preferAquaPrimary: false)
        return AnyView(
            Text("\(count)")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(tone.textColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(
                    Capsule(style: .continuous)
                        .fill(tone.gradient)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(tone.border, lineWidth: 0.8)
                )
        )
    }

    public func makeCard(
        content: AnyView,
        background: Color,
        borderWidth: CGFloat,
        shadowOffset: CGFloat,
        padding: CGFloat
    ) -> AnyView {
        let isNeutral = (background == NeoPalette.surface || background == NeoPalette.canvas)
        let tone = ClassicMacOSPalette.tone(for: background)
        let backingSolid: Color = {
            if isNeutral { return Color(hex: 0xF5F5F5) }
            if background == NeoPalette.coral { return Color(hex: 0xFCE5E5) }
            if background == NeoPalette.cyan.opacity(0.28) { return Color(hex: 0xE5F1FD) }
            return tone.mid
        }()

        return AnyView(
            content
                .padding(padding)
                .background {
                    // Analytic shadow placed strictly on opaque backing shape (no offscreen subtree pass)
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(backingSolid)
                        .shadow(color: Color.black.opacity(0.09), radius: 2.5, x: 0, y: 1.2)
                }
                .background {
                    Group {
                        if isNeutral {
                            ClassicMacOSPalette.panelGradient
                        } else if background == NeoPalette.coral {
                            LinearGradient(
                                colors: [Color(hex: 0xFFF0F0), Color(hex: 0xFBDADA)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        } else if background == NeoPalette.cyan.opacity(0.28) {
                            LinearGradient(
                                colors: [Color(hex: 0xEEF6FF), Color(hex: 0xDCEBFC)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        } else {
                            tone.gradient
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(Color.white.opacity(0.85), lineWidth: 1)
                        .padding(0.75)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(isNeutral ? ClassicMacOSPalette.border : tone.border.opacity(0.55), lineWidth: 1)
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
        let tone = ClassicMacOSPalette.tone(for: fill, preferAquaPrimary: true)
        return AnyView(
            label
                .font(.system(size: 12.5, weight: .semibold, design: .default))
                .foregroundStyle(tone.textColor)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, max(verticalPadding - 1, 5))
                .background {
                    ZStack {
                        if isPressed {
                            if tone.isGlossyGel {
                                tone.pressedGradient
                            } else {
                                LinearGradient(
                                    colors: [Color(hex: 0xC6DFFA), Color(hex: 0xE2EFFC)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            }
                        } else {
                            tone.gradient
                        }

                        // Signature Pre-Yosemite Aqua upper-half glass specular reflection
                        VStack(spacing: 0) {
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isPressed ? 0.16 : (tone.isGlossyGel ? 0.62 : 0.70)),
                                    Color.white.opacity(isPressed ? 0.03 : (tone.isGlossyGel ? 0.14 : 0.16))
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(maxHeight: .infinity)
                            Color.clear.frame(maxHeight: .infinity)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(
                            isPressed ? Color.black.opacity(0.22) : Color.white.opacity(tone.isGlossyGel ? 0.45 : 0.85),
                            lineWidth: 0.9
                        )
                        .padding(0.75)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(tone.border, lineWidth: 1)
                )
                .animation(.easeOut(duration: 0.08), value: isPressed)
        )
    }

    public func makeBadge(text: String, fill: Color, foreground: Color) -> AnyView {
        let tone = ClassicMacOSPalette.tone(for: fill, preferAquaPrimary: false)
        return AnyView(
            Text(text)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(tone.textColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 2.5)
                .background {
                    ZStack {
                        tone.gradient
                        VStack(spacing: 0) {
                            Color.white.opacity(tone.isGlossyGel ? 0.40 : 0.52)
                            Color.clear
                        }
                    }
                    .clipShape(Capsule(style: .continuous))
                }
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(tone.border.opacity(0.85), lineWidth: 0.9)
                )
        )
    }

    public func makeFolderBadge(folderName: String) -> AnyView {
        let tone = ClassicMacOSPalette.tone(for: NeoPalette.lavender, preferAquaPrimary: false)
        return AnyView(
            HStack(spacing: 4) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 9.5, weight: .semibold))
                Text(folderName)
                    .font(.system(size: 10, weight: .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(tone.textColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 2.5)
            .background {
                ZStack {
                    tone.gradient
                    VStack(spacing: 0) {
                        Color.white.opacity(0.40)
                        Color.clear
                    }
                }
                .clipShape(Capsule(style: .continuous))
            }
            .overlay(
                Capsule(style: .continuous)
                    .stroke(tone.border.opacity(0.85), lineWidth: 0.9)
            )
        )
    }

    public func makeChip(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let tone = isSelected
            ? ClassicMacOSPalette.tone(for: activeColor, preferAquaPrimary: true)
            : ClassicMacOSPalette.silverButton

        return AnyView(
            Button(action: action) {
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tone.textColor)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .background {
                        ZStack {
                            tone.gradient
                            VStack(spacing: 0) {
                                Color.white.opacity(isSelected ? 0.42 : 0.62)
                                Color.clear
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .stroke(Color.white.opacity(isSelected ? 0.40 : 0.80), lineWidth: 0.8)
                            .padding(0.75)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .stroke(tone.border, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeCompactTogglePill(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let tone = isSelected
            ? ClassicMacOSPalette.tone(for: activeColor, preferAquaPrimary: true)
            : ClassicMacOSPalette.silverButton

        return AnyView(
            Button(action: action) {
                Text(label)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(tone.textColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(tone.gradient)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(tone.border, lineWidth: 0.9)
                    )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeMenuPill(title: String, fill: Color) -> AnyView {
        let tone = ClassicMacOSPalette.tone(for: fill, preferAquaPrimary: true)
        return AnyView(
            HStack(spacing: 0) {
                Text(title)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(ClassicMacOSPalette.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(ClassicMacOSPalette.silverButton.gradient)

                // Classic OS X Aqua pop-up chevron cap
                ZStack {
                    tone.gradient
                    VStack(spacing: 0) {
                        Color.white.opacity(0.46)
                        Color.clear
                    }
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundStyle(tone.textColor)
                }
                .frame(width: 18, height: 22)
            }
            .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .stroke(ClassicMacOSPalette.controlBorder, lineWidth: 1)
            )
        )
    }

    public func makeCheckbox(isChecked: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        let tone = ClassicMacOSPalette.aquaBlue
        return AnyView(
            Button(action: action) {
                ZStack {
                    if isChecked {
                        ZStack {
                            tone.gradient
                            VStack(spacing: 0) {
                                Color.white.opacity(0.52)
                                Color.clear
                            }
                        }
                        .frame(width: 19, height: 19)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(tone.border, lineWidth: 1)
                        )

                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                    } else {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0xECECEC), Color(hex: 0xFFFFFF)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 19, height: 19)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(ClassicMacOSPalette.controlBorder, lineWidth: 1)
                            )
                    }
                }
            }
            .buttonStyle(.plain)
        )
    }

    public func makeToggleSwitch(isOn: Bool, activeColor: Color) -> AnyView {
        let tone = ClassicMacOSPalette.aquaBlue
        return AnyView(
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule(style: .continuous)
                    .fill(
                        isOn
                            ? tone.gradient
                            : LinearGradient(
                                colors: [Color(hex: 0xB8B8B8), Color(hex: 0xD8D8D8), Color(hex: 0xE6E6E6)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                    )
                    .frame(width: 50, height: 24)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(isOn ? tone.border : ClassicMacOSPalette.controlBorder, lineWidth: 1)
                    )

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xFFFFFF), Color(hex: 0xEAEAEA), Color(hex: 0xD0D0D0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 21, height: 21)
                    .overlay(
                        Circle()
                            .stroke(Color(hex: 0x7A7A7A), lineWidth: 0.9)
                    )
                    .padding(1.5)
            }
            .animation(.easeOut(duration: 0.14), value: isOn)
        )
    }

    public func makeProgressBar(value: Double, fill: Color, height: CGFloat) -> AnyView {
        let tone = ClassicMacOSPalette.tone(for: fill, preferAquaPrimary: true)
        return AnyView(
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xC4C4C4), Color(hex: 0xE4E4E4), Color(hex: 0xF5F5F5)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(Color(hex: 0x939393), lineWidth: 1)
                        )

                    let fillWidth = max(0, geo.size.width * value)
                    if fillWidth > 0 {
                        ZStack {
                            tone.gradient
                            Image(nsImage: Self.aquaProgressStripeTile)
                                .resizable(resizingMode: .tile)
                            VStack(spacing: 0) {
                                LinearGradient(
                                    colors: [Color.white.opacity(0.70), Color.white.opacity(0.18)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                Color.clear
                            }
                        }
                        .frame(width: fillWidth)
                        .clipShape(Capsule(style: .continuous))
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(tone.border.opacity(0.85), lineWidth: 0.9)
                        )
                        .animation(.linear(duration: 0.12), value: value)
                    }
                }
            }
            .frame(height: max(height - 2, 11))
        )
    }

    public func makeStatBlock(title: String, count: Int, fill: Color) -> AnyView {
        let tone = ClassicMacOSPalette.tone(for: fill, preferAquaPrimary: false)
        return AnyView(
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 10.5, weight: .bold))
                Text("\(count)")
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(tone.textColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 6.5)
            .background {
                ZStack {
                    tone.gradient
                    VStack(spacing: 0) {
                        Color.white.opacity(0.42)
                        Color.clear
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.white.opacity(0.48), lineWidth: 0.8)
                    .padding(0.75)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(tone.border, lineWidth: 1)
            )
        )
    }

    public func makeSectionHeaderTitle(_ title: String) -> AnyView {
        AnyView(
            Text(title)
                .font(.system(size: 12.5, weight: .bold))
                .tracking(0.35)
                .foregroundStyle(ClassicMacOSPalette.ink)
                .shadow(color: Color.white.opacity(0.9), radius: 0, x: 0, y: 1)
        )
    }

    public func makeRecessedSurface(content: AnyView, cornerRadius: CGFloat) -> AnyView {
        let r = max(cornerRadius, 4)
        return AnyView(
            content
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(alignment: .top) {
                    LinearGradient(
                        colors: [Color.black.opacity(0.14), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 3)
                    .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                    .allowsHitTesting(false)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .stroke(ClassicMacOSPalette.controlBorder, lineWidth: 1)
                )
        )
    }

    public func makeSubCardSurface(content: AnyView, isDimmed: Bool, tintColor: Color?) -> AnyView {
        AnyView(
            content
                .background {
                    Group {
                        if let tintColor {
                            tintColor
                        } else if isDimmed {
                            Color(hex: 0xE6E6E6)
                        } else {
                            ClassicMacOSPalette.subCardGradient
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                }
                .opacity(isDimmed ? 0.72 : 1.0)
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Color.white.opacity(0.75), lineWidth: 0.8)
                        .padding(0.75)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(ClassicMacOSPalette.border, lineWidth: 1)
                )
        )
    }

    public func drawAppIcon(in cg: CGContext, size s: CGFloat) {
        // Authentic Pre-Yosemite OS X Snow Leopard / Mavericks Aqua glossy jewel icon
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let margin = s * 0.09
        let bodySize = s - margin * 2
        let bodyRect = CGRect(x: margin, y: margin - s * 0.01, width: bodySize, height: bodySize)
        let corner = bodySize * 0.21
        let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

        // 1. Classic soft OS X Dock drop shadow
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.028), blur: s * 0.055, color: ThemeIconGeometry.rgba(0, 0, 0, 0.42))
        cg.setFillColor(ThemeIconGeometry.rgba(0.84, 0.85, 0.87))
        cg.addPath(bodyPath)
        cg.fillPath()
        cg.restoreGState()

        // 2. Brushed Mac OS X silver aluminum housing
        cg.saveGState()
        cg.addPath(bodyPath)
        cg.clip()

        let silverColors = [
            ThemeIconGeometry.rgba(0.985, 0.988, 0.992),
            ThemeIconGeometry.rgba(0.882, 0.894, 0.910),
            ThemeIconGeometry.rgba(0.735, 0.753, 0.780),
            ThemeIconGeometry.rgba(0.865, 0.878, 0.896)
        ] as CFArray
        if let silverGrad = CGGradient(colorsSpace: colorSpace, colors: silverColors, locations: [0.0, 0.42, 0.82, 1.0]) {
            cg.drawLinearGradient(
                silverGrad,
                start: CGPoint(x: bodyRect.midX, y: bodyRect.minY),
                end: CGPoint(x: bodyRect.midX, y: bodyRect.maxY),
                options: []
            )
        }

        let innerHighlightRect = bodyRect.insetBy(dx: 2.5, dy: 2.5)
        let innerHighlightPath = CGPath(roundedRect: innerHighlightRect, cornerWidth: corner - 2, cornerHeight: corner - 2, transform: nil)
        cg.setStrokeColor(ThemeIconGeometry.rgba(1, 1, 1, 0.85))
        cg.setLineWidth(3.0)
        cg.addPath(innerHighlightPath)
        cg.strokePath()
        cg.restoreGState()

        cg.setStrokeColor(ThemeIconGeometry.rgba(0.42, 0.45, 0.49, 0.92))
        cg.setLineWidth(max(2.0, s * 0.007))
        cg.addPath(bodyPath)
        cg.strokePath()

        // 3. Recessed Aqua Royal-Blue Glossy Glass Lens
        let inset = bodySize * 0.115
        let lensRect = bodyRect.insetBy(dx: inset, dy: inset)
        let lensCorner = corner * 0.72
        let lensPath = CGPath(roundedRect: lensRect, cornerWidth: lensCorner, cornerHeight: lensCorner, transform: nil)

        cg.saveGState()
        let bevelLipRect = lensRect.offsetBy(dx: 0, dy: 2.5)
        let bevelLipPath = CGPath(roundedRect: bevelLipRect, cornerWidth: lensCorner, cornerHeight: lensCorner, transform: nil)
        cg.setStrokeColor(ThemeIconGeometry.rgba(1, 1, 1, 0.82))
        cg.setLineWidth(3.0)
        cg.addPath(bevelLipPath)
        cg.strokePath()
        cg.restoreGState()

        cg.saveGState()
        cg.addPath(lensPath)
        cg.clip()

        let aquaColors = [
            ThemeIconGeometry.rgba(0.42, 0.74, 1.00),
            ThemeIconGeometry.rgba(0.14, 0.49, 0.95),
            ThemeIconGeometry.rgba(0.06, 0.30, 0.75),
            ThemeIconGeometry.rgba(0.28, 0.67, 0.99)
        ] as CFArray
        if let aquaGrad = CGGradient(colorsSpace: colorSpace, colors: aquaColors, locations: [0.0, 0.45, 0.78, 1.0]) {
            cg.drawLinearGradient(
                aquaGrad,
                start: CGPoint(x: lensRect.midX, y: lensRect.minY),
                end: CGPoint(x: lensRect.midX, y: lensRect.maxY),
                options: []
            )
        }

        // Curved Aqua white-glass reflection dome across top half
        let domePath = CGMutablePath()
        domePath.move(to: CGPoint(x: lensRect.minX, y: lensRect.minY))
        domePath.addLine(to: CGPoint(x: lensRect.maxX, y: lensRect.minY))
        domePath.addLine(to: CGPoint(x: lensRect.maxX, y: lensRect.minY + lensRect.height * 0.42))
        domePath.addQuadCurve(
            to: CGPoint(x: lensRect.minX, y: lensRect.minY + lensRect.height * 0.42),
            control: CGPoint(x: lensRect.midX, y: lensRect.minY + lensRect.height * 0.56)
        )
        domePath.closeSubpath()

        cg.saveGState()
        cg.addPath(domePath)
        cg.clip()
        let glossColors = [ThemeIconGeometry.rgba(1, 1, 1, 0.62), ThemeIconGeometry.rgba(1, 1, 1, 0.10)] as CFArray
        if let glossGrad = CGGradient(colorsSpace: colorSpace, colors: glossColors, locations: [0.0, 1.0]) {
            cg.drawLinearGradient(
                glossGrad,
                start: CGPoint(x: lensRect.midX, y: lensRect.minY),
                end: CGPoint(x: lensRect.midX, y: lensRect.minY + lensRect.height * 0.56),
                options: []
            )
        }
        cg.restoreGState()

        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -4.0), blur: 8.0, color: ThemeIconGeometry.rgba(0.03, 0.15, 0.42, 0.75))
        cg.setStrokeColor(ThemeIconGeometry.rgba(0.04, 0.19, 0.50, 0.9))
        cg.setLineWidth(5.0)
        cg.addPath(lensPath)
        cg.strokePath()
        cg.restoreGState()
        cg.restoreGState()

        cg.setStrokeColor(ThemeIconGeometry.rgba(0.08, 0.25, 0.56, 0.92))
        cg.setLineWidth(max(1.5, s * 0.007))
        cg.addPath(lensPath)
        cg.strokePath()

        // 4. Crisp sculpted white-chrome Aqua download arrow
        let arrowBounds = lensRect.insetBy(dx: lensRect.width * 0.09, dy: lensRect.height * 0.09)
        let arrowPath = ThemeIconGeometry.makeDownloadArrowPath(in: arrowBounds)

        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.016), blur: s * 0.024, color: ThemeIconGeometry.rgba(0.02, 0.14, 0.42, 0.58))
        cg.setFillColor(ThemeIconGeometry.rgba(1, 1, 1))
        cg.addPath(arrowPath)
        cg.fillPath()
        cg.restoreGState()

        cg.saveGState()
        cg.addPath(arrowPath)
        cg.clip()
        let chromeColors = [
            ThemeIconGeometry.rgba(1.0, 1.0, 1.0),
            ThemeIconGeometry.rgba(0.92, 0.95, 0.99),
            ThemeIconGeometry.rgba(0.80, 0.87, 0.96)
        ] as CFArray
        if let chromeGrad = CGGradient(colorsSpace: colorSpace, colors: chromeColors, locations: [0.0, 0.65, 1.0]) {
            cg.drawLinearGradient(
                chromeGrad,
                start: CGPoint(x: arrowBounds.midX, y: arrowBounds.minY),
                end: CGPoint(x: arrowBounds.midX, y: arrowBounds.maxY),
                options: []
            )
        }
        cg.restoreGState()

        cg.setStrokeColor(ThemeIconGeometry.rgba(0.06, 0.22, 0.54, 0.55))
        cg.setLineWidth(max(1.2, s * 0.005))
        cg.setLineJoin(.round)
        cg.addPath(arrowPath)
        cg.strokePath()
    }
}
