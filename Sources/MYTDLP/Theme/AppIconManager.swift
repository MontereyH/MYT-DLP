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

        switch theme {
        case .neoBrutalist:
            drawNeoBrutalistIcon(in: cg, size: s)
        case .skeuomorphic:
            drawSkeuomorphicIcon(in: cg, size: s)
        }

        guard let cgImage = cg.makeImage() else {
            return NSImage(size: NSSize(width: s, height: s))
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: s, height: s))
    }

    private static func drawNeoBrutalistIcon(in cg: CGContext, size s: CGFloat) {
        let margin = s * 0.09
        let shadowOffset = s * 0.055
        let cardSize = s - margin * 2 - shadowOffset
        let corner = s * 0.14
        let border = max(2.0, s * 0.04)

        // Hard offset black shadow
        let shadowRect = CGRect(x: margin + shadowOffset, y: margin + shadowOffset, width: cardSize, height: cardSize)
        let shadowPath = CGPath(roundedRect: shadowRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        cg.setFillColor(rgba(0, 0, 0))
        cg.addPath(shadowPath)
        cg.fillPath()

        // Yellow background card
        let cardRect = CGRect(x: margin, y: margin, width: cardSize, height: cardSize)
        let cardPath = CGPath(roundedRect: cardRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        cg.setFillColor(rgba(1.0, 0.898, 0.0))
        cg.addPath(cardPath)
        cg.fillPath()

        cg.setStrokeColor(rgba(0, 0, 0))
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
        cg.setFillColor(rgba(0, 0, 0))
        cg.addPath(innerShadowPath)
        cg.fillPath()

        let innerRect = CGRect(x: innerX, y: innerY, width: innerSize, height: innerSize)
        let innerPath = CGPath(roundedRect: innerRect, cornerWidth: corner * 0.45, cornerHeight: corner * 0.45, transform: nil)
        cg.setFillColor(rgba(1.0, 0.322, 0.322))
        cg.addPath(innerPath)
        cg.fillPath()

        cg.setLineWidth(max(1.5, border * 0.8))
        cg.addPath(innerPath)
        cg.strokePath()

        // Bold download arrow
        let arrowPath = makeDownloadArrowPath(in: innerRect)
        cg.setFillColor(rgba(1, 1, 1))
        cg.addPath(arrowPath)
        cg.fillPath()

        cg.setStrokeColor(rgba(0, 0, 0))
        cg.setLineWidth(max(1.0, border * 0.65))
        cg.setLineJoin(.miter)
        cg.addPath(arrowPath)
        cg.strokePath()
    }

    private static func drawSkeuomorphicIcon(in cg: CGContext, size s: CGFloat) {
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let margin = s * 0.09
        let bodySize = s - margin * 2
        let bodyRect = CGRect(x: margin, y: margin - s * 0.01, width: bodySize, height: bodySize)
        let corner = bodySize * 0.22
        let bodyPath = CGPath(roundedRect: bodyRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

        // 1. Soft ambient drop shadow
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.03), blur: s * 0.06, color: rgba(0, 0, 0, 0.45))
        cg.setFillColor(rgba(0.75, 0.78, 0.82))
        cg.addPath(bodyPath)
        cg.fillPath()
        cg.restoreGState()

        // 2. Brushed aluminum metallic bezel
        cg.saveGState()
        cg.addPath(bodyPath)
        cg.clip()

        let metalColors = [
            rgba(0.957, 0.965, 0.973), // #F4F6F8
            rgba(0.776, 0.800, 0.831), // #C6CCD4
            rgba(0.600, 0.635, 0.682), // #99A2AE
            rgba(0.824, 0.843, 0.875)  // #D2D7DF
        ] as CFArray
        let metalLocations: [CGFloat] = [0.0, 0.38, 0.78, 1.0]
        if let metalGrad = CGGradient(colorsSpace: colorSpace, colors: metalColors, locations: metalLocations) {
            cg.drawLinearGradient(
                metalGrad,
                start: CGPoint(x: bodyRect.midX, y: bodyRect.minY),
                end: CGPoint(x: bodyRect.midX, y: bodyRect.maxY),
                options: []
            )
        }

        // Fine horizontal brushed-metal texture lines
        var y = bodyRect.minY
        var lineIndex = 0
        while y < bodyRect.maxY {
            let alpha: CGFloat = (lineIndex % 3 == 0) ? 0.08 : 0.035
            let isBright = (lineIndex % 2 == 0)
            cg.setStrokeColor(isBright ? rgba(1, 1, 1, alpha) : rgba(0, 0, 0, alpha * 0.75))
            cg.setLineWidth(1.0)
            cg.move(to: CGPoint(x: bodyRect.minX, y: y))
            cg.addLine(to: CGPoint(x: bodyRect.maxX, y: y))
            cg.strokePath()
            y += 3.0
            lineIndex += 1
        }

        // Top inner specular highlight on aluminum bezel
        let innerHighlightRect = bodyRect.insetBy(dx: 2.0, dy: 2.0)
        let innerHighlightPath = CGPath(roundedRect: innerHighlightRect, cornerWidth: corner - 2, cornerHeight: corner - 2, transform: nil)
        cg.setStrokeColor(rgba(1, 1, 1, 0.72))
        cg.setLineWidth(3.0)
        cg.addPath(innerHighlightPath)
        cg.strokePath()
        cg.restoreGState()

        // Outer metallic rim stroke
        cg.setStrokeColor(rgba(0.27, 0.30, 0.35, 0.9))
        cg.setLineWidth(max(2.0, s * 0.008))
        cg.addPath(bodyPath)
        cg.strokePath()

        // 3. Recessed deep ruby curved glass lens well
        let inset = bodySize * 0.125
        let lensRect = bodyRect.insetBy(dx: inset, dy: inset)
        let lensCorner = corner * 0.68
        let lensPath = CGPath(roundedRect: lensRect, cornerWidth: lensCorner, cornerHeight: lensCorner, transform: nil)

        // Bright bottom bevel lip under recessed well
        cg.saveGState()
        let bevelLipRect = lensRect.offsetBy(dx: 0, dy: 2.5)
        let bevelLipPath = CGPath(roundedRect: bevelLipRect, cornerWidth: lensCorner, cornerHeight: lensCorner, transform: nil)
        cg.setStrokeColor(rgba(1, 1, 1, 0.75))
        cg.setLineWidth(3.0)
        cg.addPath(bevelLipPath)
        cg.strokePath()
        cg.restoreGState()

        // Ruby lens gradient fill
        cg.saveGState()
        cg.addPath(lensPath)
        cg.clip()

        let rubyColors = [
            rgba(0.910, 0.282, 0.282), // #E84848
            rgba(0.710, 0.106, 0.133), // #B51B22
            rgba(0.431, 0.051, 0.078)  // #6E0D14
        ] as CFArray
        let rubyLocations: [CGFloat] = [0.0, 0.55, 1.0]
        if let rubyGrad = CGGradient(colorsSpace: colorSpace, colors: rubyColors, locations: rubyLocations) {
            cg.drawLinearGradient(
                rubyGrad,
                start: CGPoint(x: lensRect.midX, y: lensRect.minY),
                end: CGPoint(x: lensRect.midX, y: lensRect.maxY),
                options: []
            )
        }

        // Curved white-translucent specular glass reflection dome across top half
        let domePath = CGMutablePath()
        domePath.move(to: CGPoint(x: lensRect.minX, y: lensRect.minY))
        domePath.addLine(to: CGPoint(x: lensRect.maxX, y: lensRect.minY))
        domePath.addLine(to: CGPoint(x: lensRect.maxX, y: lensRect.minY + lensRect.height * 0.40))
        domePath.addQuadCurve(
            to: CGPoint(x: lensRect.minX, y: lensRect.minY + lensRect.height * 0.40),
            control: CGPoint(x: lensRect.midX, y: lensRect.minY + lensRect.height * 0.54)
        )
        domePath.closeSubpath()

        cg.saveGState()
        cg.addPath(domePath)
        cg.clip()
        let glossColors = [rgba(1, 1, 1, 0.46), rgba(1, 1, 1, 0.06)] as CFArray
        if let glossGrad = CGGradient(colorsSpace: colorSpace, colors: glossColors, locations: [0.0, 1.0]) {
            cg.drawLinearGradient(
                glossGrad,
                start: CGPoint(x: lensRect.midX, y: lensRect.minY),
                end: CGPoint(x: lensRect.midX, y: lensRect.minY + lensRect.height * 0.54),
                options: []
            )
        }
        cg.restoreGState()

        // Inner top shadow for recessed bezel depth
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -4.0), blur: 8.0, color: rgba(0, 0, 0, 0.72))
        cg.setStrokeColor(rgba(0.18, 0.02, 0.03, 0.9))
        cg.setLineWidth(5.0)
        cg.addPath(lensPath)
        cg.strokePath()
        cg.restoreGState()
        cg.restoreGState()

        // Crisp dark border around lens
        cg.setStrokeColor(rgba(0.24, 0.04, 0.05, 0.9))
        cg.setLineWidth(max(1.5, s * 0.007))
        cg.addPath(lensPath)
        cg.strokePath()

        // 4. Sculpted 3D white-chrome metallic download arrow
        let arrowBounds = lensRect.insetBy(dx: lensRect.width * 0.08, dy: lensRect.height * 0.08)
        let arrowPath = makeDownloadArrowPath(in: arrowBounds)

        // Arrow drop shadow
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -s * 0.018), blur: s * 0.025, color: rgba(0, 0, 0, 0.55))
        cg.setFillColor(rgba(1, 1, 1))
        cg.addPath(arrowPath)
        cg.fillPath()
        cg.restoreGState()

        // Vertical chrome sheen inside arrow
        cg.saveGState()
        cg.addPath(arrowPath)
        cg.clip()
        let chromeColors = [
            rgba(1.0, 1.0, 1.0),
            rgba(0.882, 0.898, 0.925), // #E1E5EC
            rgba(0.737, 0.765, 0.808)  // #BCC3CE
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

        // Subtle dark etched outline on arrow
        cg.setStrokeColor(rgba(0.15, 0.03, 0.04, 0.65))
        cg.setLineWidth(max(1.2, s * 0.005))
        cg.setLineJoin(.round)
        cg.addPath(arrowPath)
        cg.strokePath()
    }

    private static func makeDownloadArrowPath(in rect: CGRect) -> CGMutablePath {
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

    private static func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
        CGColor(srgbRed: r, green: g, blue: b, alpha: a)
    }
}
