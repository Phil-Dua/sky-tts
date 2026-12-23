#!/usr/bin/env swift
import AppKit
import Foundation

/// Renders the original Sky TTS macOS icon.
/// Visual spirit: pale rounded tile, cyan sky glow, dark navy center mark.
/// Distinguishing mark: a microphone, so it is not the Skydive icon.

let outputPath = CommandLine.arguments.dropFirst().first
    ?? FileManager.default.currentDirectoryPath + "/Resources/AppIcon/SkyTTS-1024.png"

let canvas = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let context = CGContext(
    data: nil,
    width: canvas,
    height: canvas,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Unable to create graphics context\n", stderr)
    exit(1)
}

context.setAllowsAntialiasing(true)
context.setShouldAntialias(true)
context.interpolationQuality = .high
context.clear(CGRect(x: 0, y: 0, width: canvas, height: canvas))

let tileInset: CGFloat = 64
let tileRect = CGRect(x: tileInset, y: tileInset, width: CGFloat(canvas) - tileInset * 2, height: CGFloat(canvas) - tileInset * 2)
let tilePath = squirclePath(in: tileRect)

context.saveGState()
context.addPath(tilePath)
context.clip()

drawTileBackground(in: context, rect: tileRect)

// Scale the central circle and artwork together so the pale margin is smaller
// while the mark stays centered.
let artworkScale: CGFloat = 1.16
let canvasCenter = CGPoint(x: CGFloat(canvas) / 2, y: CGFloat(canvas) / 2)
context.saveGState()
context.translateBy(x: canvasCenter.x, y: canvasCenter.y)
context.scaleBy(x: artworkScale, y: artworkScale)
context.translateBy(x: -canvasCenter.x, y: -canvasCenter.y)
drawSkyGlow(in: context, center: CGPoint(x: canvasCenter.x, y: canvasCenter.y + 8))
drawMicrophone(in: context, center: CGPoint(x: canvasCenter.x, y: canvasCenter.y - 6))
context.restoreGState()

context.restoreGState()

// Soft outer edge so the tile reads as a macOS icon on light and dark backgrounds.
context.saveGState()
context.addPath(tilePath)
context.setStrokeColor(NSColor(calibratedWhite: 1, alpha: 0.55).cgColor)
context.setLineWidth(6)
context.strokePath()
context.restoreGState()

guard
    let cgImage = context.makeImage(),
    let png = NSBitmapImageRep(cgImage: cgImage).representation(using: .png, properties: [:])
else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}

let outputURL = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try png.write(to: outputURL)
print("Wrote \(outputURL.path)")

func squirclePath(in rect: CGRect) -> CGPath {
    let path = CGMutablePath()
    let n: CGFloat = 5.0
    let steps = 256
    let rx = rect.width / 2
    let ry = rect.height / 2
    let cx = rect.midX
    let cy = rect.midY

    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * .pi * 2
        let cosT = cos(t)
        let sinT = sin(t)
        let x = cx + rx * copysign(pow(abs(cosT), 2 / n), cosT)
        let y = cy + ry * copysign(pow(abs(sinT), 2 / n), sinT)
        if i == 0 {
            path.move(to: CGPoint(x: x, y: y))
        } else {
            path.addLine(to: CGPoint(x: x, y: y))
        }
    }
    path.closeSubpath()
    return path
}

func drawTileBackground(in context: CGContext, rect: CGRect) {
    let colors = [
        NSColor(calibratedRed: 0.97, green: 0.98, blue: 0.99, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.90, green: 0.93, blue: 0.96, alpha: 1).cgColor
    ] as CFArray
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
    context.drawLinearGradient(
        gradient,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.minY),
        options: []
    )

    // Inner highlight near the top edge.
    context.saveGState()
    context.setFillColor(NSColor(calibratedWhite: 1, alpha: 0.35).cgColor)
    context.fillEllipse(in: CGRect(x: rect.minX + 80, y: rect.maxY - 280, width: rect.width - 160, height: 220))
    context.restoreGState()
}

func drawSkyGlow(in context: CGContext, center: CGPoint) {
    // Soft outer bloom.
    let bloom = [
        NSColor(calibratedRed: 0.45, green: 0.82, blue: 0.98, alpha: 0.55).cgColor,
        NSColor(calibratedRed: 0.45, green: 0.82, blue: 0.98, alpha: 0.0).cgColor
    ] as CFArray
    let bloomGradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bloom, locations: [0, 1])!
    context.drawRadialGradient(
        bloomGradient,
        startCenter: center,
        startRadius: 40,
        endCenter: center,
        endRadius: 340,
        options: []
    )

    let lobes: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (0, 86, 268, 220),
        (-142, 22, 236, 206),
        (142, 22, 236, 206),
        (-88, -112, 228, 196),
        (88, -112, 228, 196),
        (0, -20, 300, 250)
    ]

    // Union the lobes into one cloud, then light it as a single shape.
    let cloud = CGMutablePath()
    for lobe in lobes {
        cloud.addEllipse(in: CGRect(
            x: center.x + lobe.0 - lobe.2 / 2,
            y: center.y + lobe.1 - lobe.3 / 2,
            width: lobe.2,
            height: lobe.3
        ))
    }

    context.saveGState()
    context.setShadow(offset: .zero, blur: 36, color: NSColor(calibratedRed: 0.20, green: 0.68, blue: 0.94, alpha: 0.45).cgColor)
    context.addPath(cloud)
    context.setFillColor(NSColor(calibratedRed: 0.40, green: 0.78, blue: 0.95, alpha: 0.95).cgColor)
    context.fillPath()
    context.restoreGState()

    context.saveGState()
    context.addPath(cloud)
    context.clip()
    let cloudColors = [
        NSColor(calibratedRed: 0.86, green: 0.97, blue: 1.0, alpha: 1).cgColor,
        NSColor(calibratedRed: 0.33, green: 0.74, blue: 0.95, alpha: 1).cgColor
    ] as CFArray
    let cloudGradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cloudColors, locations: [0, 1])!
    context.drawRadialGradient(
        cloudGradient,
        startCenter: CGPoint(x: center.x - 30, y: center.y + 70),
        startRadius: 10,
        endCenter: center,
        endRadius: 280,
        options: [.drawsAfterEndLocation]
    )
    context.restoreGState()

    context.saveGState()
    context.setStrokeColor(NSColor(calibratedRed: 0.55, green: 0.84, blue: 0.97, alpha: 0.7).cgColor)
    context.setLineWidth(8)
    context.strokeEllipse(in: CGRect(x: center.x - 262, y: center.y - 242, width: 524, height: 492))
    context.restoreGState()
}

func drawMicrophone(in context: CGContext, center: CGPoint) {
    let navy = NSColor(calibratedRed: 0.07, green: 0.16, blue: 0.38, alpha: 1)
    let navyDeep = NSColor(calibratedRed: 0.04, green: 0.10, blue: 0.26, alpha: 1)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: NSColor(calibratedWhite: 0, alpha: 0.28).cgColor)

    // Capsule head.
    let head = CGRect(x: center.x - 78, y: center.y - 18, width: 156, height: 230)
    let headPath = CGPath(roundedRect: head, cornerWidth: 78, cornerHeight: 78, transform: nil)
    context.addPath(headPath)
    context.setFillColor(navy.cgColor)
    context.fillPath()

    // Inner capsule highlight.
    context.saveGState()
    context.addPath(headPath)
    context.clip()
    context.setFillColor(NSColor(calibratedRed: 0.18, green: 0.34, blue: 0.62, alpha: 0.55).cgColor)
    context.fillEllipse(in: CGRect(x: center.x - 48, y: center.y + 78, width: 70, height: 96))
    context.restoreGState()

    // Cradle.
    context.setStrokeColor(navyDeep.cgColor)
    context.setLineWidth(28)
    context.setLineCap(.round)
    context.addArc(
        center: CGPoint(x: center.x, y: center.y + 28),
        radius: 118,
        startAngle: .pi * 1.08,
        endAngle: .pi * 1.92,
        clockwise: false
    )
    context.strokePath()

    // Stem and base.
    context.setFillColor(navyDeep.cgColor)
    context.fill(CGRect(x: center.x - 14, y: center.y - 168, width: 28, height: 92))
    let base = CGRect(x: center.x - 78, y: center.y - 196, width: 156, height: 36)
    context.addPath(CGPath(roundedRect: base, cornerWidth: 18, cornerHeight: 18, transform: nil))
    context.fillPath()

    context.restoreGState()

    // Small sound ticks so the mark reads as speech even at Dock size.
    context.saveGState()
    context.setStrokeColor(NSColor(calibratedRed: 0.10, green: 0.28, blue: 0.55, alpha: 0.9).cgColor)
    context.setLineWidth(14)
    context.setLineCap(.round)
    context.addArc(center: CGPoint(x: center.x + 8, y: center.y + 70), radius: 168, startAngle: -.pi * 0.18, endAngle: .pi * 0.18, clockwise: false)
    context.strokePath()
    context.addArc(center: CGPoint(x: center.x + 8, y: center.y + 70), radius: 206, startAngle: -.pi * 0.14, endAngle: .pi * 0.14, clockwise: false)
    context.strokePath()
    context.restoreGState()
}
