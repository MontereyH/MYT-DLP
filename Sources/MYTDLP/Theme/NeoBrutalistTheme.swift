import AppKit
import CoreGraphics
import SwiftUI
import MYTDLPCore

// MARK: - Neo-Brutalist Semantic Palette

public enum NeoPalette {
    public static let canvas = Color(hex: 0xFFFDF5)
    public static let surface = Color.white
    public static let mutedSurface = Color(hex: 0xF3EFE4)
    public static let ink = Color.black

    public static let yellow = Color(hex: 0xFFE500)
    public static let coral = Color(hex: 0xFF5252)
    public static let magenta = Color(hex: 0xFF4D8D)
    public static let mint = Color(hex: 0x69F0AE)
    public static let cyan = Color(hex: 0x40C4FF)
    public static let lavender = Color(hex: 0xD8B4FE)
    public static let orange = Color(hex: 0xFF9E40)
}

// MARK: - Neo-Brutalist Theme Implementation

@MainActor
public struct NeoBrutalistThemeStyle: AppThemeStyle {
    public let id: AppTheme = .neoBrutalist

    public var primaryTextColor: Color { NeoPalette.ink }
    public var secondaryTextColor: Color { Color.black.opacity(0.68) }
    public var subtleTextColor: Color { Color.black.opacity(0.6) }
    public var dividerColor: Color { NeoPalette.ink }
    public var dividerWidth: CGFloat { 2 }
    public var titleFontWeight: Font.Weight { .black }
    public var titleEmbossColor: Color { .clear }
    public var thumbnailCornerRadius: CGFloat { 2 }
    public var thumbnailBorderColor: Color { NeoPalette.ink }
    public var thumbnailBorderWidth: CGFloat { 2 }
    public var selectedChoiceTint: Color { NeoPalette.yellow.opacity(0.32) }

    public init() {}

    private static let dotGridTile: NSImage = {
        let size = NSSize(width: 24, height: 24)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.08).setFill()
        NSBezierPath(ovalIn: NSRect(x: 11, y: 11, width: 2, height: 2)).fill()
        image.unlockFocus()
        return image
    }()

    public func makeCanvasBackground() -> AnyView {
        AnyView(
            ZStack {
                NeoPalette.canvas
                Image(nsImage: Self.dotGridTile)
                    .resizable(resizingMode: .tile)
            }
            .ignoresSafeArea()
        )
    }

    public func makeTopBarBackground() -> AnyView {
        AnyView(Color.clear)
    }

    public func makeHeaderDivider() -> AnyView {
        AnyView(
            Rectangle()
                .fill(NeoPalette.ink)
                .frame(height: 3)
        )
    }

    public func makeBrandMark() -> AnyView {
        AnyView(
            ZStack {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(NeoPalette.yellow)
                    .frame(width: 36, height: 36)
                    .overlay(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .stroke(NeoPalette.ink, lineWidth: 2.5)
                    )
                    .background(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(NeoPalette.ink)
                            .offset(x: 3, y: 3)
                    )
                Image(systemName: "arrow.down.square.fill")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(NeoPalette.ink)
            }
        )
    }

    public func makeTabBadge(count: Int, fill: Color) -> AnyView {
        AnyView(
            Text("\(count)")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(fill)
                .foregroundStyle(NeoPalette.ink)
                .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .stroke(NeoPalette.ink, lineWidth: 1.5)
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
        AnyView(
            content
                .padding(padding)
                .background(background)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(NeoPalette.ink, lineWidth: borderWidth)
                )
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(NeoPalette.ink)
                        .offset(x: shadowOffset, y: shadowOffset)
                )
                .padding(.trailing, shadowOffset)
                .padding(.bottom, shadowOffset)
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
        let shift: CGFloat = isPressed ? max(shadowOffset - 1, 1) : 0
        return AnyView(
            label
                .font(.system(size: 13, weight: .black, design: .default))
                .foregroundStyle(foreground)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .background(fill)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(NeoPalette.ink, lineWidth: borderWidth)
                )
                .background(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(NeoPalette.ink)
                        .offset(x: shadowOffset, y: shadowOffset)
                )
                .offset(x: shift, y: shift)
                .animation(.easeOut(duration: 0.08), value: isPressed)
                .padding(.trailing, shadowOffset)
                .padding(.bottom, shadowOffset)
        )
    }

    public func makeBadge(text: String, fill: Color, foreground: Color) -> AnyView {
        AnyView(
            Text(text)
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundStyle(foreground)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(fill)
                .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .stroke(NeoPalette.ink, lineWidth: 2)
                )
        )
    }

    public func makeFolderBadge(folderName: String) -> AnyView {
        AnyView(
            HStack(spacing: 4) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 9.5, weight: .black))
                Text(folderName)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .lineLimit(1)
            }
            .foregroundStyle(NeoPalette.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(NeoPalette.lavender)
            .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .stroke(NeoPalette.ink, lineWidth: 2)
            )
        )
    }

    public func makeChip(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        AnyView(
            Button(action: action) {
                Text(label)
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundStyle(NeoPalette.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(isSelected ? activeColor : NeoPalette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .stroke(NeoPalette.ink, lineWidth: isSelected ? 2.5 : 2)
                    )
                    .background(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(NeoPalette.ink)
                            .offset(x: isSelected ? 3 : 1.5, y: isSelected ? 3 : 1.5)
                    )
                    .padding(.trailing, 3)
                    .padding(.bottom, 3)
            }
            .buttonStyle(.plain)
        )
    }

    public func makeCompactTogglePill(label: String, isSelected: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        AnyView(
            Button(action: action) {
                Text(label)
                    .font(.system(size: 9.5, weight: .black, design: .monospaced))
                    .foregroundStyle(NeoPalette.ink)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(isSelected ? activeColor : NeoPalette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .stroke(NeoPalette.ink, lineWidth: 1.5)
                    )
            }
            .buttonStyle(.plain)
        )
    }

    public func makeMenuPill(title: String, fill: Color) -> AnyView {
        AnyView(
            HStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .black))
            }
            .foregroundStyle(NeoPalette.ink)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .stroke(NeoPalette.ink, lineWidth: 2)
            )
        )
    }

    public func makeCheckbox(isChecked: Bool, activeColor: Color, action: @escaping () -> Void) -> AnyView {
        AnyView(
            Button(action: action) {
                ZStack {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(isChecked ? activeColor : NeoPalette.surface)
                        .frame(width: 22, height: 22)
                        .overlay(
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .stroke(NeoPalette.ink, lineWidth: 2.5)
                        )
                    if isChecked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .black))
                            .foregroundStyle(NeoPalette.ink)
                    }
                }
            }
            .buttonStyle(.plain)
        )
    }

    public func makeToggleSwitch(isOn: Bool, activeColor: Color) -> AnyView {
        AnyView(
            ZStack(alignment: isOn ? .trailing : .leading) {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(isOn ? activeColor : NeoPalette.mutedSurface)
                    .frame(width: 48, height: 26)
                    .overlay(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .stroke(NeoPalette.ink, lineWidth: 2.5)
                    )
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(NeoPalette.ink)
                    .frame(width: 18, height: 18)
                    .padding(4)
            }
            .animation(.easeOut(duration: 0.12), value: isOn)
        )
    }

    public func makeProgressBar(value: Double, fill: Color, height: CGFloat) -> AnyView {
        AnyView(
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(NeoPalette.mutedSurface)

                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(fill)
                        .frame(width: max(0, geo.size.width * value))
                        .animation(.linear(duration: 0.12), value: value)

                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(NeoPalette.ink, lineWidth: 2.5)
                }
            }
            .frame(height: height)
        )
    }

    public func makeStatBlock(title: String, count: Int, fill: Color) -> AnyView {
        AnyView(
            HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                Text("\(count)")
                    .font(.system(size: 15, weight: .black, design: .monospaced))
            }
            .foregroundStyle(NeoPalette.ink)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .stroke(NeoPalette.ink, lineWidth: 2.5)
            )
            .background(
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(NeoPalette.ink)
                    .offset(x: 3, y: 3)
            )
            .padding(.trailing, 3)
            .padding(.bottom, 3)
        )
    }

    public func makeSectionHeaderTitle(_ title: String) -> AnyView {
        AnyView(
            Text(title)
                .font(.system(size: 13, weight: .black))
                .tracking(0.8)
                .foregroundStyle(NeoPalette.ink)
        )
    }

    public func makeRecessedSurface(content: AnyView, cornerRadius: CGFloat) -> AnyView {
        AnyView(
            content
                .background(NeoPalette.canvas)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(NeoPalette.ink, lineWidth: 2.5)
                )
        )
    }

    public func makeSubCardSurface(content: AnyView, isDimmed: Bool, tintColor: Color?) -> AnyView {
        let bg: Color = {
            if let tintColor { return tintColor }
            return isDimmed ? NeoPalette.mutedSurface.opacity(0.65) : NeoPalette.canvas
        }()
        return AnyView(
            content
                .background(bg)
                .opacity(isDimmed ? 0.6 : 1.0)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(NeoPalette.ink, lineWidth: 2)
                )
        )
    }

    public func drawAppIcon(in cg: CGContext, size s: CGFloat) {
        let margin = s * 0.09
        let shadowOffset = s * 0.055
        let cardSize = s - margin * 2 - shadowOffset
        let corner = s * 0.14
        let border = max(2.0, s * 0.04)

        // Hard offset black shadow
        let shadowRect = CGRect(x: margin + shadowOffset, y: margin + shadowOffset, width: cardSize, height: cardSize)
        let shadowPath = CGPath(roundedRect: shadowRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        cg.setFillColor(ThemeIconGeometry.rgba(0, 0, 0))
        cg.addPath(shadowPath)
        cg.fillPath()

        // Yellow background card
        let cardRect = CGRect(x: margin, y: margin, width: cardSize, height: cardSize)
        let cardPath = CGPath(roundedRect: cardRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        cg.setFillColor(ThemeIconGeometry.rgba(1.0, 0.898, 0.0))
        cg.addPath(cardPath)
        cg.fillPath()

        cg.setStrokeColor(ThemeIconGeometry.rgba(0, 0, 0))
        cg.setLineWidth(border)
        cg.addPath(cardPath)
        cg.strokePath()

        // Coral inner square badge with hard shadow
        let innerSize = cardSize * 0.56
        let innerX = cardRect.midX - innerSize / 2 - s * 0.015
        let innerY = cardRect.midY - innerSize / 2 - s * 0.02
        let innerShadowOffset = s * 0.032

        let innerShadowRect = CGRect(x: innerX + innerShadowOffset, y: innerY + innerShadowOffset, width: innerSize, height: innerSize)
        let innerShadowPath = CGPath(roundedRect: innerShadowRect, cornerWidth: corner * 0.45, cornerHeight: corner * 0.45, transform: nil)
        cg.setFillColor(ThemeIconGeometry.rgba(0, 0, 0))
        cg.addPath(innerShadowPath)
        cg.fillPath()

        let innerRect = CGRect(x: innerX, y: innerY, width: innerSize, height: innerSize)
        let innerPath = CGPath(roundedRect: innerRect, cornerWidth: corner * 0.45, cornerHeight: corner * 0.45, transform: nil)
        cg.setFillColor(ThemeIconGeometry.rgba(1.0, 0.322, 0.322))
        cg.addPath(innerPath)
        cg.fillPath()

        cg.setLineWidth(max(1.5, border * 0.8))
        cg.addPath(innerPath)
        cg.strokePath()

        // Bold download arrow
        let arrowPath = ThemeIconGeometry.makeDownloadArrowPath(in: innerRect)
        cg.setFillColor(ThemeIconGeometry.rgba(1, 1, 1))
        cg.addPath(arrowPath)
        cg.fillPath()

        cg.setStrokeColor(ThemeIconGeometry.rgba(0, 0, 0))
        cg.setLineWidth(max(1.0, border * 0.65))
        cg.setLineJoin(.miter)
        cg.addPath(arrowPath)
        cg.strokePath()
    }
}
