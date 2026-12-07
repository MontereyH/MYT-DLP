import AppKit
import CoreGraphics
import Foundation
import MYTDLPCore

@MainActor
public enum AppIconManager {
    private static var cache: [AppTheme: NSImage] = [:]

    public static func iconImage(for theme: AppTheme) -> NSImage {
        if let cached = cache[theme] {
            return cached
        }
        let image = renderIcon(for: theme, size: 512)
        cache[theme] = image
        return image
    }

    public static func applyAppIcon(for theme: AppTheme) {
        NSApplication.shared.applicationIconImage = iconImage(for: theme)
    }

    public static func invalidateCache(for theme: AppTheme? = nil) {
        if let theme {
            cache.removeValue(forKey: theme)
        } else {
            cache.removeAll()
        }
    }

    private static func renderIcon(for theme: AppTheme, size: Int) -> NSImage {
        let s = CGFloat(size)
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let cg = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return NSImage(size: NSSize(width: s, height: s))
        }

        // Flip to top-left origin so drawing matches UI coordinates
        cg.translateBy(x: 0, y: s)
        cg.scaleBy(x: 1, y: -1)

        AppThemeRegistry.style(for: theme).drawAppIcon(in: cg, size: s)

        guard let cgImage = cg.makeImage() else {
            return NSImage(size: NSSize(width: s, height: s))
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: s, height: s))
    }
}
