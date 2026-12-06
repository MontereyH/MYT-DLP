import AppKit
import SwiftUI
import MYTDLPCore

// MARK: - Hardware Behind-Window Glass & NSWindow Configurator

public struct BehindWindowGlassView: NSViewRepresentable {
    private let material: NSVisualEffectView.Material
    private let isDark: Bool

    public init(material: NSVisualEffectView.Material = .hudWindow, isDark: Bool = false) {
        self.material = material
        self.isDark = isDark
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .active
        view.material = material
        view.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        if nsView.material != material {
            nsView.material = material
        }
        nsView.blendingMode = .behindWindow
        nsView.state = .active
        nsView.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    }
}

public struct WindowAppearanceConfigurator: NSViewRepresentable {
    private let theme: AppTheme

    public init(theme: AppTheme) {
        self.theme = theme
    }

    public func makeNSView(context: Context) -> WindowObserverNSView {
        let view = WindowObserverNSView()
        view.applyTheme(theme)
        return view
    }

    public func updateNSView(_ nsView: WindowObserverNSView, context: Context) {
        nsView.applyTheme(theme)
    }
}

public final class WindowObserverNSView: NSView {
    private var pendingTheme: AppTheme = .neoBrutalist

    public func applyTheme(_ theme: AppTheme) {
        pendingTheme = theme
        configureWindow()
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        configureWindow()
    }

    private func configureWindow() {
        guard let window else { return }
        let style = AppThemeRegistry.style(for: pendingTheme)
        let translucent = style.usesTranslucentWindow
        let isDark = style.preferredColorScheme == .dark

        window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.isOpaque = !translucent
        window.backgroundColor = translucent ? .clear : .windowBackgroundColor
        window.titlebarAppearsTransparent = translucent
    }
}

// MARK: - Window Canvas & Chrome Primitives

public struct NeoGridBackground: View {
    @Environment(\.appTheme) private var appTheme

    public init() {}

    public var body: some View {
        AppThemeRegistry.style(for: appTheme).makeCanvasBackground()
    }
}

public struct ThemeTopBarBackground: View {
    @Environment(\.appTheme) private var appTheme

    public init() {}

    public var body: some View {
        AppThemeRegistry.style(for: appTheme).makeTopBarBackground()
    }
}

public struct ThemeHeaderDivider: View {
    @Environment(\.appTheme) private var appTheme

    public init() {}

    public var body: some View {
        AppThemeRegistry.style(for: appTheme).makeHeaderDivider()
    }
}

public struct ThemeBrandMark: View {
    @Environment(\.appTheme) private var appTheme

    public init() {}

    public var body: some View {
        AppThemeRegistry.style(for: appTheme).makeBrandMark()
    }
}

public struct ThemeTabBadge: View {
    @Environment(\.appTheme) private var appTheme

    private let count: Int
    private let fill: Color

    public init(count: Int, fill: Color) {
        self.count = count
        self.fill = fill
    }

    public var body: some View {
        AppThemeRegistry.style(for: appTheme).makeTabBadge(count: count, fill: fill)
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
        AppThemeRegistry.style(for: appTheme).makeCard(
            content: AnyView(content),
            background: background,
            borderWidth: borderWidth,
            shadowOffset: shadowOffset,
            padding: padding
        )
    }
}

// MARK: - Push Button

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

    public func makeBody(configuration: Configuration) -> some View {
        AppThemeRegistry.style(for: appTheme).makeButton(
            label: AnyView(configuration.label),
            isPressed: configuration.isPressed,
            fill: fill,
            foreground: foreground,
            borderWidth: borderWidth,
            shadowOffset: shadowOffset,
            horizontalPadding: horizontalPadding,
            verticalPadding: verticalPadding
        )
    }
}

// MARK: - Badges & Pills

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
        AppThemeRegistry.style(for: appTheme).makeBadge(text: text, fill: fill, foreground: foreground)
    }
}

public struct ThemeFolderBadge: View {
    @Environment(\.appTheme) private var appTheme

    private let folderName: String

    public init(_ folderName: String) {
        self.folderName = folderName
    }

    public var body: some View {
        AppThemeRegistry.style(for: appTheme).makeFolderBadge(folderName: folderName)
    }
}

public struct ThemeMenuPill: View {
    @Environment(\.appTheme) private var appTheme

    private let title: String
    private let fill: Color

    public init(title: String, fill: Color) {
        self.title = title
        self.fill = fill
    }

    public var body: some View {
        AppThemeRegistry.style(for: appTheme).makeMenuPill(title: title, fill: fill)
    }
}

// MARK: - Selector Chips & Compact Toggles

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
        AppThemeRegistry.style(for: appTheme).makeChip(
            label: label,
            isSelected: isSelected,
            activeColor: activeColor,
            action: action
        )
    }
}

public struct ThemeCompactTogglePill: View {
    @Environment(\.appTheme) private var appTheme

    private let label: String
    private let isSelected: Bool
    private let activeColor: Color
    private let action: () -> Void

    public init(
        _ label: String,
        isSelected: Bool,
        activeColor: Color,
        action: @escaping () -> Void
    ) {
        self.label = label
        self.isSelected = isSelected
        self.activeColor = activeColor
        self.action = action
    }

    public var body: some View {
        AppThemeRegistry.style(for: appTheme).makeCompactTogglePill(
            label: label,
            isSelected: isSelected,
            activeColor: activeColor,
            action: action
        )
    }
}

// MARK: - Checkbox & Toggle Row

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
        AppThemeRegistry.style(for: appTheme).makeCheckbox(
            isChecked: isChecked,
            activeColor: activeColor,
            action: action
        )
    }
}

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
        let style = AppThemeRegistry.style(for: appTheme)
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(style.primaryTextColor)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(style.secondaryTextColor)
                    }
                }
                Spacer()
                style.makeToggleSwitch(isOn: isOn, activeColor: activeColor)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Progress Bar, Stat Block & Section Header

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
        AppThemeRegistry.style(for: appTheme).makeProgressBar(value: value, fill: fill, height: height)
    }
}

public struct ThemeStatBlock: View {
    @Environment(\.appTheme) private var appTheme

    private let title: String
    private let count: Int
    private let fill: Color

    public init(title: String, count: Int, fill: Color) {
        self.title = title
        self.count = count
        self.fill = fill
    }

    public var body: some View {
        AppThemeRegistry.style(for: appTheme).makeStatBlock(title: title, count: count, fill: fill)
    }
}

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
            AppThemeRegistry.style(for: appTheme).makeSectionHeaderTitle(title)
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

    func body(content: Content) -> some View {
        AppThemeRegistry.style(for: appTheme).makeRecessedSurface(
            content: AnyView(content),
            cornerRadius: cornerRadius
        )
    }
}

private struct NeoSubCardSurfaceModifier: ViewModifier {
    @Environment(\.appTheme) private var appTheme
    let isDimmed: Bool
    let tintColor: Color?

    func body(content: Content) -> some View {
        AppThemeRegistry.style(for: appTheme).makeSubCardSurface(
            content: AnyView(content),
            isDimmed: isDimmed,
            tintColor: tintColor
        )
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
