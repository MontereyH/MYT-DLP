#!/usr/bin/env swift
import CoreGraphics
import CoreText
import Foundation
import ImageIO

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-dmg-bg.swift <output-tiff-path> [preview-png-path]\n", stderr)
    exit(1)
}

let outputTIFFURL = URL(fileURLWithPath: CommandLine.arguments[1])
let previewPNGURL: URL? = CommandLine.arguments.count >= 3 ? URL(fileURLWithPath: CommandLine.arguments[2]) : nil

let logicalWidth: CGFloat = 660
let logicalHeight: CGFloat = 440

func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

func hexColor(_ hex: UInt32, alpha: CGFloat = 1.0) -> CGColor {
    let r = CGFloat((hex >> 16) & 0xFF) / 255.0
    let g = CGFloat((hex >> 8) & 0xFF) / 255.0
    let b = CGFloat(hex & 0xFF) / 255.0
    return rgba(r, g, b, alpha)
}

func drawNeoBox(
    in cg: CGContext,
    rect: CGRect,
    corner: CGFloat = 4,
    fill: CGColor,
    border: CGFloat = 3,
    shadowOffset: CGFloat = 5
) {
    if shadowOffset > 0 {
        let shadowRect = rect.offsetBy(dx: shadowOffset, dy: shadowOffset)
        let shadowPath = CGPath(roundedRect: shadowRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
        cg.setFillColor(rgba(0, 0, 0))
        cg.addPath(shadowPath)
        cg.fillPath()
    }

    let boxPath = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)
    cg.setFillColor(fill)
    cg.addPath(boxPath)
    cg.fillPath()

    if border > 0 {
        cg.setStrokeColor(rgba(0, 0, 0))
        cg.setLineWidth(border)
        cg.addPath(boxPath)
        cg.strokePath()
    }
}

func drawText(
    in cg: CGContext,
    _ string: String,
    fontName: String,
    size: CGFloat,
    color: CGColor,
    origin: CGPoint,
    centeredInWidth width: CGFloat? = nil
) {
    let font = CTFontCreateWithName(fontName as CFString, size, nil)
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color
    ]
    let attrStr = NSAttributedString(string: string, attributes: attrs)
    let line = CTLineCreateWithAttributedString(attrStr)

    var drawX = origin.x
    if let width {
        let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
        drawX = origin.x + (width - bounds.width) / 2.0 - bounds.origin.x
    }

    cg.saveGState()
    cg.translateBy(x: drawX, y: origin.y)
    // Flip back to upright text orientation inside our top-left flipped context
    cg.scaleBy(x: 1, y: -1)
    cg.textMatrix = .identity
    cg.textPosition = .zero
    CTLineDraw(line, cg)
    cg.restoreGState()
}

func measureTextWidth(_ string: String, fontName: String, size: CGFloat) -> CGFloat {
    let font = CTFontCreateWithName(fontName as CFString, size, nil)
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attrs))
    return CTLineGetBoundsWithOptions(line, .useOpticalBounds).width
}

func renderCanvas(scale: CGFloat) -> CGImage {
    let pixelW = Int(logicalWidth * scale)
    let pixelH = Int(logicalHeight * scale)
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let cg = CGContext(
        data: nil,
        width: pixelW,
        height: pixelH,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Failed to create CGContext")
    }

    // Top-left coordinate system scaled to logical points (660 x 440)
    cg.scaleBy(x: scale, y: scale)
    cg.translateBy(x: 0, y: logicalHeight)
    cg.scaleBy(x: 1, y: -1)

    let cream = hexColor(0xFFFDF5)
    let mutedCream = hexColor(0xF3EFE4)
    let yellow = hexColor(0xFFE500)
    let coral = hexColor(0xFF5252)
    let mint = hexColor(0x69F0AE)
    let white = rgba(1, 1, 1)
    let black = rgba(0, 0, 0)

    // 1. Canvas + 24pt architectural dot grid
    cg.setFillColor(cream)
    cg.fill(CGRect(x: 0, y: 0, width: logicalWidth, height: logicalHeight))

    cg.setFillColor(rgba(0, 0, 0, 0.085))
    var dy: CGFloat = 12
    while dy < logicalHeight {
        var dx: CGFloat = 12
        while dx < logicalWidth {
            cg.fillEllipse(in: CGRect(x: dx - 1, y: dy - 1, width: 2, height: 2))
            dx += 24
        }
        dy += 24
    }

    // 2. Top Header Card
    let headerRect = CGRect(x: 24, y: 18, width: 612, height: 78)
    drawNeoBox(in: cg, rect: headerRect, corner: 4, fill: white, border: 3, shadowOffset: 5)

    drawText(
        in: cg,
        "MYT-DLP",
        fontName: "HelveticaNeue-CondensedBlack",
        size: 30,
        color: black,
        origin: CGPoint(x: 42, y: 52)
    )

    // Version 1.0 badge next to title
    let verLabel = "VERSION 1.0"
    let verW = measureTextWidth(verLabel, fontName: "Menlo-Bold", size: 11) + 18
    let verRect = CGRect(x: 170, y: 29, width: verW, height: 24)
    drawNeoBox(in: cg, rect: verRect, corner: 3, fill: yellow, border: 2.5, shadowOffset: 2.5)
    drawText(
        in: cg,
        verLabel,
        fontName: "Menlo-Bold",
        size: 11,
        color: black,
        origin: CGPoint(x: verRect.minX, y: 45),
        centeredInWidth: verRect.width
    )

    // Subtitle
    drawText(
        in: cg,
        "DRAG MYT-DLP INTO APPLICATIONS TO INSTALL",
        fontName: "Menlo-Bold",
        size: 11,
        color: rgba(0, 0, 0, 0.78),
        origin: CGPoint(x: 42, y: 78)
    )

    // Right-aligned macOS 14+ badge
    let macLabel = "MACOS 14+"
    let macW = measureTextWidth(macLabel, fontName: "Menlo-Bold", size: 11) + 18
    let macRect = CGRect(x: headerRect.maxX - 18 - macW, y: 31, width: macW, height: 24)
    drawNeoBox(in: cg, rect: macRect, corner: 3, fill: mint, border: 2, shadowOffset: 2.5)
    drawText(
        in: cg,
        macLabel,
        fontName: "Menlo-Bold",
        size: 11,
        color: black,
        origin: CGPoint(x: macRect.minX, y: 47),
        centeredInWidth: macRect.width
    )

    // 3. Left Drop Zone Card — 01 · APPLICATION (centered at x: 170, y: 228)
    let leftCard = CGRect(x: 68, y: 122, width: 204, height: 218)
    drawNeoBox(in: cg, rect: leftCard, corner: 4, fill: white, border: 3, shadowOffset: 5)

    // Coral top header strip inside left card
    let leftStrip = CGRect(x: leftCard.minX, y: leftCard.minY, width: leftCard.width, height: 28)
    cg.saveGState()
    cg.addPath(CGPath(roundedRect: leftCard, cornerWidth: 4, cornerHeight: 4, transform: nil))
    cg.clip()
    cg.setFillColor(coral)
    cg.fill(leftStrip)
    cg.setStrokeColor(black)
    cg.setLineWidth(2.5)
    cg.move(to: CGPoint(x: leftStrip.minX, y: leftStrip.maxY))
    cg.addLine(to: CGPoint(x: leftStrip.maxX, y: leftStrip.maxY))
    cg.strokePath()
    cg.restoreGState()

    // Re-stroke outer border cleanly on top
    cg.setStrokeColor(black)
    cg.setLineWidth(3)
    cg.addPath(CGPath(roundedRect: leftCard, cornerWidth: 4, cornerHeight: 4, transform: nil))
    cg.strokePath()

    drawText(
        in: cg,
        "01 · APPLICATION",
        fontName: "Menlo-Bold",
        size: 11,
        color: black,
        origin: CGPoint(x: leftStrip.minX, y: leftStrip.minY + 18),
        centeredInWidth: leftStrip.width
    )

    // 4. Center Neo-Brutalist Drag Arrow
    let dragBadge = CGRect(x: 302, y: 174, width: 56, height: 22)
    drawNeoBox(in: cg, rect: dragBadge, corner: 2, fill: coral, border: 2, shadowOffset: 2.5)
    drawText(
        in: cg,
        "DRAG",
        fontName: "Menlo-Bold",
        size: 10.5,
        color: black,
        origin: CGPoint(x: dragBadge.minX, y: dragBadge.minY + 15),
        centeredInWidth: dragBadge.width
    )

    let arrowRect = CGRect(x: 294, y: 208, width: 72, height: 48)
    func makeArrowPath(offsetX: CGFloat, offsetY: CGFloat) -> CGPath {
        let p = CGMutablePath()
        let x0 = arrowRect.minX + offsetX
        let yMid = arrowRect.midY + offsetY
        let shaftHalfH: CGFloat = 10
        let shaftEndX = x0 + 42
        let headHalfH: CGFloat = 22
        let tipX = arrowRect.maxX + offsetX

        p.move(to: CGPoint(x: x0, y: yMid - shaftHalfH))
        p.addLine(to: CGPoint(x: shaftEndX, y: yMid - shaftHalfH))
        p.addLine(to: CGPoint(x: shaftEndX, y: yMid - headHalfH))
        p.addLine(to: CGPoint(x: tipX, y: yMid))
        p.addLine(to: CGPoint(x: shaftEndX, y: yMid + headHalfH))
        p.addLine(to: CGPoint(x: shaftEndX, y: yMid + shaftHalfH))
        p.addLine(to: CGPoint(x: x0, y: yMid + shaftHalfH))
        p.closeSubpath()
        return p
    }

    cg.setFillColor(black)
    cg.addPath(makeArrowPath(offsetX: 4, offsetY: 4))
    cg.fillPath()

    let mainArrow = makeArrowPath(offsetX: 0, offsetY: 0)
    cg.setFillColor(yellow)
    cg.addPath(mainArrow)
    cg.fillPath()

    cg.setStrokeColor(black)
    cg.setLineWidth(3)
    cg.setLineJoin(.miter)
    cg.addPath(mainArrow)
    cg.strokePath()

    // 5. Right Drop Zone Card — 02 · DROP HERE (centered at x: 490, y: 228)
    let rightCard = CGRect(x: 388, y: 122, width: 204, height: 218)
    drawNeoBox(in: cg, rect: rightCard, corner: 4, fill: white, border: 3, shadowOffset: 5)

    let rightStrip = CGRect(x: rightCard.minX, y: rightCard.minY, width: rightCard.width, height: 28)
    cg.saveGState()
    cg.addPath(CGPath(roundedRect: rightCard, cornerWidth: 4, cornerHeight: 4, transform: nil))
    cg.clip()
    cg.setFillColor(mint)
    cg.fill(rightStrip)
    cg.setStrokeColor(black)
    cg.setLineWidth(2.5)
    cg.move(to: CGPoint(x: rightStrip.minX, y: rightStrip.maxY))
    cg.addLine(to: CGPoint(x: rightStrip.maxX, y: rightStrip.maxY))
    cg.strokePath()
    cg.restoreGState()

    cg.setStrokeColor(black)
    cg.setLineWidth(3)
    cg.addPath(CGPath(roundedRect: rightCard, cornerWidth: 4, cornerHeight: 4, transform: nil))
    cg.strokePath()

    drawText(
        in: cg,
        "02 · DROP HERE",
        fontName: "Menlo-Bold",
        size: 11,
        color: black,
        origin: CGPoint(x: rightStrip.minX, y: rightStrip.minY + 18),
        centeredInWidth: rightStrip.width
    )

    // Dashed inner drop target frame inside right card
    let dropZone = CGRect(x: rightCard.minX + 14, y: rightStrip.maxY + 12, width: rightCard.width - 28, height: rightCard.height - 54)
    cg.saveGState()
    cg.setStrokeColor(rgba(0, 0, 0, 0.35))
    cg.setLineWidth(2)
    cg.setLineDash(phase: 0, lengths: [6, 5])
    cg.addPath(CGPath(roundedRect: dropZone, cornerWidth: 4, cornerHeight: 4, transform: nil))
    cg.strokePath()
    cg.restoreGState()

    // 6. Bottom Footer Card
    let footerRect = CGRect(x: 24, y: 368, width: 612, height: 46)
    drawNeoBox(in: cg, rect: footerRect, corner: 4, fill: mutedCream, border: 2.5, shadowOffset: 4)
    drawText(
        in: cg,
        "MYT-DLP VERSION 1.0  ·  NATIVE MACOS YOUTUBE & YT MUSIC DOWNLOADER",
        fontName: "Menlo-Bold",
        size: 10.5,
        color: rgba(0, 0, 0, 0.85),
        origin: CGPoint(x: footerRect.minX, y: footerRect.minY + 27),
        centeredInWidth: footerRect.width
    )

    guard let image = cg.makeImage() else {
        fatalError("Failed to create CGImage")
    }
    return image
}

let img1x = renderCanvas(scale: 1.0)
let img2x = renderCanvas(scale: 2.0)

try FileManager.default.createDirectory(at: outputTIFFURL.deletingLastPathComponent(), withIntermediateDirectories: true)

guard let dest = CGImageDestinationCreateWithURL(outputTIFFURL as CFURL, "public.tiff" as CFString, 2, nil) else {
    fputs("Failed to create TIFF image destination\n", stderr)
    exit(1)
}

let props1x: CFDictionary = [
    kCGImagePropertyDPIWidth: 72,
    kCGImagePropertyDPIHeight: 72
] as CFDictionary
let props2x: CFDictionary = [
    kCGImagePropertyDPIWidth: 144,
    kCGImagePropertyDPIHeight: 144
] as CFDictionary

CGImageDestinationAddImage(dest, img1x, props1x)
CGImageDestinationAddImage(dest, img2x, props2x)

guard CGImageDestinationFinalize(dest) else {
    fputs("Failed to write multi-resolution TIFF to \(outputTIFFURL.path)\n", stderr)
    exit(1)
}

if let previewPNGURL {
    if let pngDest = CGImageDestinationCreateWithURL(previewPNGURL as CFURL, "public.png" as CFString, 1, nil) {
        CGImageDestinationAddImage(pngDest, img2x, nil)
        _ = CGImageDestinationFinalize(pngDest)
    }
}
