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

// MARK: - Palettes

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

public struct SkeuoTone {
    public let top: Color
    public let mid: Color
    public let bottom: Color
    public let border: Color
    public let textColor: Color
    public let textIsLight: Bool

    public var gradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: top, location: 0.0),
                .init(color: mid, location: 0.52),
                .init(color: bottom, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

public enum SkeuoPalette {
    public static let ink = Color(hex: 0x1E242D)
    public static let mutedInk = Color(hex: 0x4E5866)
    public static let border = Color(hex: 0x98A2B0)
    public static let darkBorder = Color(hex: 0x5B6574)

    public static let panelGradient = LinearGradient(
        colors: [Color(hex: 0xFCFDFF), Color(hex: 0xECEFF5)],
        startPoint: .top,
        endPoint: .bottom
    )

    public static let toolbarGradient = LinearGradient(
        colors: [Color(hex: 0xECEFF4), Color(hex: 0xCFD5DE), Color(hex: 0xB8C0CC)],
        startPoint: .top,
        endPoint: .bottom
    )

    public static let subCardGradient = LinearGradient(
        colors: [Color(hex: 0xFFFFFF), Color(hex: 0xF1F4F8)],
        startPoint: .top,
        endPoint: .bottom
    )

    public static func tone(for semanticColor: Color) -> SkeuoTone {
        switch semanticColor {
        case NeoPalette.yellow:
            // Classic brushed Amber / Gold primary action
            return SkeuoTone(
                top: Color(hex: 0xFFE97D),
                mid: Color(hex: 0xF5BE2E),
                bottom: Color(hex: 0xD3920A),
                border: Color(hex: 0x8F6003),
                textColor: Color(hex: 0x261B02),
                textIsLight: false
            )
        case NeoPalette.coral:
            // Glossy Ruby Red
            return SkeuoTone(
                top: Color(hex: 0xFF7B7B),
                mid: Color(hex: 0xD83434),
                bottom: Color(hex: 0x9F181E),
                border: Color(hex: 0x690D12),
                textColor: .white,
                textIsLight: true
            )
        case NeoPalette.magenta:
            // Deep Berry Gel
            return SkeuoTone(
                top: Color(hex: 0xF579B1),
                mid: Color(hex: 0xC93479),
                bottom: Color(hex: 0x8F1850),
                border: Color(hex: 0x5C0C31),
                textColor: .white,
                textIsLight: true
            )
        case NeoPalette.mint:
            // Classic Emerald Gel
            return SkeuoTone(
                top: Color(hex: 0x7CEBA9),
                mid: Color(hex: 0x35B86D),
                bottom: Color(hex: 0x198348),
                border: Color(hex: 0x0F5A30),
                textColor: Color(hex: 0x092917),
                textIsLight: false
            )
        case NeoPalette.cyan:
            // Classic Mac Aqua Blue
            return SkeuoTone(
                top: Color(hex: 0x79C8FF),
                mid: Color(hex: 0x2784EB),
                bottom: Color(hex: 0x1055B5),
                border: Color(hex: 0x0A397F),
                textColor: .white,
                textIsLight: true
            )
        case NeoPalette.lavender:
            // Soft Plum Gel
            return SkeuoTone(
                top: Color(hex: 0xCEAEFA),
                mid: Color(hex: 0x905AE2),
                bottom: Color(hex: 0x6231B0),
                border: Color(hex: 0x411C7D),
                textColor: .white,
                textIsLight: true
            )
        case NeoPalette.orange:
            // Warm Tangerine Gel
            return SkeuoTone(
                top: Color(hex: 0xFFC074),
                mid: Color(hex: 0xEB7C1D),
                bottom: Color(hex: 0xBA5204),
                border: Color(hex: 0x7E3400),
                textColor: .white,
                textIsLight: true
            )
        case NeoPalette.mutedSurface, NeoPalette.canvas:
            // Brushed Silver Inset
            return SkeuoTone(
                top: Color(hex: 0xECEFF3),
                mid: Color(hex: 0xD7DCE4),
                bottom: Color(hex: 0xBEC6D1),
                border: Color(hex: 0x7C8594),
                textColor: SkeuoPalette.ink,
                textIsLight: false
            )
        default:
            // Polished Pearl / Aluminum
            return SkeuoTone(
                top: Color(hex: 0xFFFFFF),
                mid: Color(hex: 0xEAEFF5),
                bottom: Color(hex: 0xD0D6DF),
                border: Color(hex: 0x818B9A),
                textColor: SkeuoPalette.ink,
                textIsLight: false
            )
        }
    }
}

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

// MARK: - Window Canvas Background

public struct NeoGridBackground: View {
    @Environment(\.appTheme) private var appTheme

    public init() {}

    public var body: some View {
        switch appTheme {
        case .neoBrutalist:
            ZStack {
                NeoPalette.canvas
                Canvas { context, size in
                    let step: CGFloat = 24
                    let dotColor = Color.black.opacity(0.08)
                    var y: CGFloat = 12
                    while y < size.height {
                        var x: CGFloat = 12
                        while x < size.width {
                            context.fill(
                                Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)),
                                with: .color(dotColor)
                            )
                            x += step
                        }
                        y += step
                    }
                }
            }
            .ignoresSafeArea()

        case .skeuomorphic:
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: Color(hex: 0xDFE3E9), location: 0.0),
                        .init(color: Color(hex: 0xC8CFD8), location: 0.55),
                        .init(color: Color(hex: 0xD6DBE3), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                // Brushed anodized aluminum horizontal hairline grain
                Canvas { context, size in
                    var y: CGFloat = 0
                    var idx = 0
                    while y < size.height {
                        let color = (idx % 2 == 0)
                            ? Color.white.opacity(0.07)
                            : Color.black.opacity(0.035)
                        context.fill(
                            Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                            with: .color(color)
                        )
                        y += 2.5
                        idx += 1
                    }
                }

                // Overhead soft studio spotlight vignette
                RadialGradient(
                    colors: [Color.white.opacity(0.28), Color.clear, Color.black.opacity(0.10)],
                    center: .top,
                    startRadius: 40,
                    endRadius: 900
                )
            }
            .ignoresSafeArea()
        }
    }
}

// MARK: - Card Container

public struct NeoCard<Content: View>: View {
    @Environment(\.appTheme) private var appTheme

    private let background: Color
    private let borderWidth: CGFloat
    private let shadowOffset: CGFloat
    private let padding: CGFloat
    private let content: Content

    public init(
        background: Color = NeoPalette.surface,
        borderWidth: CGFloat = 3,
        shadowOffset: CGFloat = 5,
        padding: CGFloat = 16,
        @ViewBuilder content: () -> Content
    ) {
        self.background = background
        self.borderWidth = borderWidth
        self.shadowOffset = shadowOffset
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        switch appTheme {
        case .neoBrutalist:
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

        case .skeuomorphic:
            let isNeutral = (background == NeoPalette.surface || background == NeoPalette.canvas)
            let tone = SkeuoPalette.tone(for: background)

            content
                .padding(padding)
                .background {
                    if isNeutral {
                        SkeuoPalette.panelGradient
                    } else if background == NeoPalette.coral {
                        LinearGradient(
                            colors: [Color(hex: 0xFFE5E5), Color(hex: 0xF9C6C6)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    } else if background == NeoPalette.cyan.opacity(0.28) {
                        LinearGradient(
                            colors: [Color(hex: 0xE6F4FF), Color(hex: 0xCCE6FB)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    } else {
                        tone.gradient
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                // Inner top specular rim highlight
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(0.95), Color.white.opacity(0.15)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1.5
                        )
                        .padding(1)
                )
                // Metallic outer hairline stroke
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(isNeutral ? SkeuoPalette.border : tone.border.opacity(0.65), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.18), radius: 8, x: 0, y: 4)
                .shadow(color: Color.black.opacity(0.12), radius: 1.5, x: 0, y: 1)
        }
    }
}

// MARK: - Tactile Push Button

public struct NeoButtonStyle: ButtonStyle {
    @Environment(\.appTheme) private var appTheme

    private let fill: Color
    private let foreground: Color
    private let borderWidth: CGFloat
    private let shadowOffset: CGFloat
    private let horizontalPadding: CGFloat
    private let verticalPadding: CGFloat

    public init(
        fill: Color = NeoPalette.yellow,
        foreground: Color = NeoPalette.ink,
        borderWidth: CGFloat = 2.5,
        shadowOffset: CGFloat = 4,
        horizontalPadding: CGFloat = 16,
        verticalPadding: CGFloat = 10
    ) {
        self.fill = fill
        self.foreground = foreground
        self.borderWidth = borderWidth
        self.shadowOffset = shadowOffset
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
    }

    @ViewBuilder
    public func makeBody(configuration: Configuration) -> some View {
        switch appTheme {
        case .neoBrutalist:
            let shift: CGFloat = configuration.isPressed ? max(shadowOffset - 1, 1) : 0
            configuration.label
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
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
                .padding(.trailing, shadowOffset)
                .padding(.bottom, shadowOffset)

        case .skeuomorphic:
            let tone = SkeuoPalette.tone(for: fill)
            let pressed = configuration.isPressed
            configuration.label
                .font(.system(size: 13, weight: .bold, design: .default))
                .foregroundStyle(tone.textColor)
                .shadow(
                    color: tone.textIsLight ? Color.black.opacity(0.45) : Color.white.opacity(0.75),
                    radius: 0,
                    x: 0,
                    y: tone.textIsLight ? -1 : 1
                )
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .background {
                    ZStack {
                        if pressed {
                            LinearGradient(
                                colors: [tone.bottom, tone.mid],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        } else {
                            tone.gradient
                        }

                        // Upper-half glossy specular highlight band
                        VStack(spacing: 0) {
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(pressed ? 0.14 : 0.48),
                                    Color.white.opacity(pressed ? 0.02 : 0.10)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(maxHeight: .infinity)
                            Color.clear.frame(maxHeight: .infinity)
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                // Inner bevel highlight or recessed top shadow when pressed
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(
                            pressed ? Color.black.opacity(0.32) : Color.white.opacity(0.65),
                            lineWidth: 1
                        )
                        .padding(1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(tone.border, lineWidth: 1)
                )
                .shadow(
                    color: Color.black.opacity(pressed ? 0.08 : 0.24),
                    radius: pressed ? 1 : 3.5,
                    x: 0,
                    y: pressed ? 0.5 : 2
                )
                .scaleEffect(pressed ? 0.985 : 1.0)
                .offset(y: pressed ? 0.5 : 0)
                .animation(.easeOut(duration: 0.08), value: pressed)
        }
    }
}

// MARK: - Badge / Lozenge

public struct NeoBadge: View {
    @Environment(\.appTheme) private var appTheme

    private let text: String
    private let fill: Color
    private let foreground: Color

    public init(_ text: String, fill: Color = NeoPalette.yellow, foreground: Color = NeoPalette.ink) {
        self.text = text
        self.fill = fill
        self.foreground = foreground
    }

    public var body: some View {
        switch appTheme {
        case .neoBrutalist:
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

        case .skeuomorphic:
            let tone = SkeuoPalette.tone(for: fill)
            Text(text)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(tone.textColor)
                .shadow(
                    color: tone.textIsLight ? Color.black.opacity(0.4) : Color.white.opacity(0.75),
                    radius: 0,
                    x: 0,
                    y: tone.textIsLight ? -0.5 : 0.5
                )
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background {
                    ZStack {
                        tone.gradient
                        VStack(spacing: 0) {
                            Color.white.opacity(0.32)
                            Color.clear
                        }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(tone.border.opacity(0.85), lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.14), radius: 1.5, x: 0, y: 1)
        }
    }
}

// MARK: - Selector Chip

public struct NeoChip: View {
    @Environment(\.appTheme) private var appTheme

    private let label: String
    private let isSelected: Bool
    private let activeColor: Color
    private let action: () -> Void

    public init(
        _ label: String,
        isSelected: Bool,
        activeColor: Color = NeoPalette.yellow,
        action: @escaping () -> Void
    ) {
        self.label = label
        self.isSelected = isSelected
        self.activeColor = activeColor
        self.action = action
    }

    public var body: some View {
        switch appTheme {
        case .neoBrutalist:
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

        case .skeuomorphic:
            let tone = SkeuoPalette.tone(for: isSelected ? activeColor : NeoPalette.surface)
            Button(action: action) {
                Text(label)
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(isSelected ? tone.textColor : SkeuoPalette.ink)
                    .shadow(
                        color: (isSelected && tone.textIsLight) ? Color.black.opacity(0.4) : Color.white.opacity(0.75),
                        radius: 0,
                        x: 0,
                        y: (isSelected && tone.textIsLight) ? -0.8 : 0.8
                    )
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background {
                        if isSelected {
                            ZStack {
                                tone.gradient
                                VStack(spacing: 0) {
                                    Color.white.opacity(0.35)
                                    Color.clear
                                }
                            }
                        } else {
                            LinearGradient(
                                colors: [Color(hex: 0xECEFF4), Color(hex: 0xFAFBFD)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(
                                isSelected ? Color.white.opacity(0.6) : Color.black.opacity(0.10),
                                lineWidth: 1
                            )
                            .padding(1)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(isSelected ? tone.border : SkeuoPalette.border, lineWidth: 1)
                    )
                    .shadow(
                        color: Color.black.opacity(isSelected ? 0.22 : 0.08),
                        radius: isSelected ? 2.5 : 1,
                        x: 0,
                        y: isSelected ? 1.5 : 0.5
                    )
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Checkbox

public struct NeoCheckbox: View {
    @Environment(\.appTheme) private var appTheme

    private let isChecked: Bool
    private let activeColor: Color
    private let action: () -> Void

    public init(
        isChecked: Bool,
        activeColor: Color = NeoPalette.mint,
        action: @escaping () -> Void
    ) {
        self.isChecked = isChecked
        self.activeColor = activeColor
        self.action = action
    }

    public var body: some View {
        switch appTheme {
        case .neoBrutalist:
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

        case .skeuomorphic:
            let tone = SkeuoPalette.tone(for: NeoPalette.cyan)
            Button(action: action) {
                ZStack {
                    if isChecked {
                        ZStack {
                            tone.gradient
                            VStack(spacing: 0) {
                                Color.white.opacity(0.38)
                                Color.clear
                            }
                        }
                        .frame(width: 22, height: 22)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(tone.border, lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.22), radius: 2, x: 0, y: 1)

                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .black))
                            .foregroundStyle(.white)
                            .shadow(color: Color.black.opacity(0.45), radius: 0, x: 0, y: -1)
                    } else {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0xD8DEE6), Color(hex: 0xF7F9FC)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 22, height: 22)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(SkeuoPalette.border, lineWidth: 1)
                            )
                            .shadow(color: Color.white.opacity(0.8), radius: 0, x: 0, y: 1)
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Toggle Row

public struct NeoToggleRow: View {
    @Environment(\.appTheme) private var appTheme

    private let title: String
    private let subtitle: String?
    @Binding private var isOn: Bool
    private let activeColor: Color

    public init(
        title: String,
        subtitle: String? = nil,
        isOn: Binding<Bool>,
        activeColor: Color = NeoPalette.mint
    ) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
        self.activeColor = activeColor
    }

    public var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(appTheme == .neoBrutalist ? Color.black.opacity(0.68) : SkeuoPalette.mutedInk)
                    }
                }
                Spacer()

                switch appTheme {
                case .neoBrutalist:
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

                case .skeuomorphic:
                    ZStack(alignment: isOn ? .trailing : .leading) {
                        Capsule(style: .continuous)
                            .fill(
                                isOn
                                    ? LinearGradient(
                                        colors: [Color(hex: 0x24914D), Color(hex: 0x4ED87B)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    : LinearGradient(
                                        colors: [Color(hex: 0xB4BCC8), Color(hex: 0xDCE1E8)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                            )
                            .frame(width: 52, height: 28)
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(isOn ? Color(hex: 0x166434) : Color(hex: 0x8791A0), lineWidth: 1)
                            )
                            .shadow(color: Color.white.opacity(0.8), radius: 0, x: 0, y: 1)

                        // Machined chrome circular sliding knob
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: 0xFFFFFF), Color(hex: 0xE2E6EC), Color(hex: 0xC6CDD8)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle()
                                    .stroke(Color(hex: 0x7E8794), lineWidth: 1)
                            )
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.9), lineWidth: 1)
                                    .padding(1)
                            )
                            .shadow(color: Color.black.opacity(0.32), radius: 2, x: 0, y: 1)
                            .padding(2)
                    }
                    .animation(.easeOut(duration: 0.15), value: isOn)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Progress Bar

public struct NeoProgressBar: View {
    @Environment(\.appTheme) private var appTheme

    private let value: Double
    private let fill: Color
    private let height: CGFloat

    public init(value: Double, fill: Color = NeoPalette.cyan, height: CGFloat = 18) {
        self.value = min(max(value, 0), 1)
        self.fill = fill
        self.height = height
    }

    public var body: some View {
        switch appTheme {
        case .neoBrutalist:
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

        case .skeuomorphic:
            let tone = SkeuoPalette.tone(for: fill)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    // Recessed glass track
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xB9C1CD), Color(hex: 0xE6EAEF), Color(hex: 0xF3F6FA)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(Color(hex: 0x8C96A5), lineWidth: 1)
                        )

                    // Glossy Aqua liquid fill
                    let fillWidth = max(0, geo.size.width * value)
                    if fillWidth > 0 {
                        ZStack {
                            tone.gradient
                            VStack(spacing: 0) {
                                LinearGradient(
                                    colors: [Color.white.opacity(0.65), Color.white.opacity(0.18)],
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
                                .stroke(tone.border.opacity(0.75), lineWidth: 0.8)
                        )
                        .animation(.linear(duration: 0.12), value: value)
                    }
                }
            }
            .frame(height: height)
            .shadow(color: Color.white.opacity(0.8), radius: 0, x: 0, y: 1)
        }
    }
}

// MARK: - Section Header

public struct NeoSectionHeader: View {
    @Environment(\.appTheme) private var appTheme

    private let title: String
    private let badgeText: String?
    private let badgeColor: Color

    public init(_ title: String, badge: String? = nil, badgeColor: Color = NeoPalette.yellow) {
        self.title = title
        self.badgeText = badge
        self.badgeColor = badgeColor
    }

    public var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: appTheme == .neoBrutalist ? .black : .heavy))
                .tracking(0.8)
                .foregroundStyle(appTheme == .neoBrutalist ? NeoPalette.ink : SkeuoPalette.ink)
                .shadow(
                    color: appTheme == .skeuomorphic ? Color.white.opacity(0.85) : .clear,
                    radius: 0,
                    x: 0,
                    y: 1
                )
            if let badgeText {
                NeoBadge(badgeText, fill: badgeColor)
            }
            Spacer()
        }
    }
}

// MARK: - Theme-Aware Surface Modifiers

private struct NeoRecessedSurfaceModifier: ViewModifier {
    @Environment(\.appTheme) private var appTheme
    let cornerRadius: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        switch appTheme {
        case .neoBrutalist:
            content
                .background(NeoPalette.canvas)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(NeoPalette.ink, lineWidth: 2.5)
                )

        case .skeuomorphic:
            let r = max(cornerRadius, 8)
            content
                .background(
                    LinearGradient(
                        colors: [Color(hex: 0xECEFF4), Color(hex: 0xFFFFFF)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: r - 1, style: .continuous)
                        .stroke(Color.black.opacity(0.14), lineWidth: 1)
                        .padding(1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .stroke(SkeuoPalette.border, lineWidth: 1)
                )
                .shadow(color: Color.white.opacity(0.9), radius: 0, x: 0, y: 1)
        }
    }
}

private struct NeoSubCardSurfaceModifier: ViewModifier {
    @Environment(\.appTheme) private var appTheme
    let isDimmed: Bool
    let tintColor: Color?

    @ViewBuilder
    func body(content: Content) -> some View {
        switch appTheme {
        case .neoBrutalist:
            let bg: Color = {
                if let tintColor { return tintColor }
                return isDimmed ? NeoPalette.mutedSurface.opacity(0.65) : NeoPalette.canvas
            }()
            content
                .background(bg)
                .opacity(isDimmed ? 0.6 : 1.0)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(NeoPalette.ink, lineWidth: 2)
                )

        case .skeuomorphic:
            content
                .background {
                    if let tintColor {
                        tintColor
                    } else if isDimmed {
                        LinearGradient(
                            colors: [Color(hex: 0xE7EBF1), Color(hex: 0xDCE1E9)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    } else {
                        SkeuoPalette.subCardGradient
                    }
                }
                .opacity(isDimmed ? 0.68 : 1.0)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(Color.white.opacity(0.75), lineWidth: 1)
                        .padding(1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(SkeuoPalette.border, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.08), radius: 2, x: 0, y: 1)
        }
    }
}

public extension View {
    func neoRecessedSurface(cornerRadius: CGFloat = 3) -> some View {
        modifier(NeoRecessedSurfaceModifier(cornerRadius: cornerRadius))
    }

    func neoSubCardSurface(isDimmed: Bool = false, tint: Color? = nil) -> some View {
        modifier(NeoSubCardSurfaceModifier(isDimmed: isDimmed, tintColor: tint))
    }
}
