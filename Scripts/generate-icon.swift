#!/usr/bin/env swift
import CoreGraphics
import Foundation
import ImageIO

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputIcnsURL = URL(fileURLWithPath: CommandLine.arguments[1])

func makeColor(r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat = 1.0) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

func renderIconPNGData(size: Int) -> Data {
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
        fatalError("Failed to create CGContext")
    }

    cg.translateBy(x: 0, y: s)
    cg.scaleBy(x: 1, y: -1)

    let margin = s * 0.09
    let shadowOffset = s * 0.055
    let cardSize = s - margin * 2 - shadowOffset
    let corner = s * 0.14
    let border = max(2.0, s * 0.04)

    // Hard offset black shadow
    let shadowRect = CGRect(x: margin + shadowOffset, y: margin + shadowOffset, width: cardSize, height: cardSize)
    let shadowPath = CGPath(roundedRect: shadowRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
    cg.setFillColor(makeColor(r: 0, g: 0, b: 0))
    cg.addPath(shadowPath)
    cg.fillPath()

    // Yellow background card
    let cardRect = CGRect(x: margin, y: margin, width: cardSize, height: cardSize)
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: corner, cornerHeight: corner, transform: nil)
    cg.setFillColor(makeColor(r: 1.0, g: 0.898, b: 0.0))
    cg.addPath(cardPath)
    cg.fillPath()

    cg.setStrokeColor(makeColor(r: 0, g: 0, b: 0))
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
    cg.setFillColor(makeColor(r: 0, g: 0, b: 0))
    cg.addPath(innerShadowPath)
    cg.fillPath()

    let innerRect = CGRect(x: innerX, y: innerY, width: innerSize, height: innerSize)
    let innerPath = CGPath(roundedRect: innerRect, cornerWidth: corner * 0.45, cornerHeight: corner * 0.45, transform: nil)
    cg.setFillColor(makeColor(r: 1.0, g: 0.322, b: 0.322))
    cg.addPath(innerPath)
    cg.fillPath()

    cg.setLineWidth(max(1.5, border * 0.8))
    cg.addPath(innerPath)
    cg.strokePath()

    // Bold download arrow inside coral square
    let arrowPath = CGMutablePath()
    let cx = innerRect.midX
    let cy = innerRect.midY
    let shaftW = innerSize * 0.22
    let shaftTop = innerRect.minY + innerSize * 0.18
    let shaftBottom = cy + innerSize * 0.04
    let headHalfW = innerSize * 0.28
    let headTipY = innerRect.maxY - innerSize * 0.18

    arrowPath.move(to: CGPoint(x: cx - shaftW / 2, y: shaftTop))
    arrowPath.addLine(to: CGPoint(x: cx + shaftW / 2, y: shaftTop))
    arrowPath.addLine(to: CGPoint(x: cx + shaftW / 2, y: shaftBottom))
    arrowPath.addLine(to: CGPoint(x: cx + headHalfW, y: shaftBottom))
    arrowPath.addLine(to: CGPoint(x: cx, y: headTipY))
    arrowPath.addLine(to: CGPoint(x: cx - headHalfW, y: shaftBottom))
    arrowPath.addLine(to: CGPoint(x: cx - shaftW / 2, y: shaftBottom))
    arrowPath.closeSubpath()

    cg.setFillColor(makeColor(r: 1, g: 1, b: 1))
    cg.addPath(arrowPath)
    cg.fillPath()

    cg.setStrokeColor(makeColor(r: 0, g: 0, b: 0))
    cg.setLineWidth(max(1.0, border * 0.65))
    cg.setLineJoin(.miter)
    cg.addPath(arrowPath)
    cg.strokePath()

    let outData = NSMutableData()
    guard let image = cg.makeImage(),
          let dest = CGImageDestinationCreateWithData(outData as CFMutableData, "public.png" as CFString, 1, nil) else {
        fatalError("Failed to encode PNG")
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else {
        fatalError("Failed to finalize PNG data")
    }
    return outData as Data
}

func appendUInt32BE(_ value: UInt32, to data: inout Data) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

// Standard PNG-backed ICNS icon types supported by macOS
let iconTypes: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("ic11", 32),
    ("icp6", 64),
    ("ic12", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

var chunksData = Data()
for (osType, px) in iconTypes {
    let pngData = renderIconPNGData(size: px)
    let chunkLength = UInt32(8 + pngData.count)
    chunksData.append(contentsOf: osType.utf8)
    appendUInt32BE(chunkLength, to: &chunksData)
    chunksData.append(pngData)
}

var icnsData = Data()
icnsData.append(contentsOf: "icns".utf8)
appendUInt32BE(UInt32(8 + chunksData.count), to: &icnsData)
icnsData.append(chunksData)

try FileManager.default.createDirectory(at: outputIcnsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try icnsData.write(to: outputIcnsURL)
