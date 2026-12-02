import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: red, green: green, blue: blue, alpha: alpha)
}

func roundedPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func renderBrandMark(to url: URL) throws {
    let size = 1024
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let context = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        throw NSError(domain: "VANTABrandAsset", code: 1)
    }

    context.translateBy(x: 0, y: CGFloat(size))
    context.scaleBy(x: 1, y: -1)

    let bounds = CGRect(x: 0, y: 0, width: size, height: size)
    context.setFillColor(color(0.027, 0.047, 0.078))
    context.fill(bounds)

    let backgroundColors = [
        color(0.027, 0.047, 0.078),
        color(0.047, 0.071, 0.106)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: backgroundColors, locations: [0, 1]) {
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: 0),
            end: CGPoint(x: size, y: size),
            options: []
        )
    }

    let glowColors = [
        color(0.0, 0.53, 0.80, 0.34),
        color(0.0, 0.30, 0.55, 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0, 1]) {
        context.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: 512, y: 470),
            startRadius: 0,
            endCenter: CGPoint(x: 512, y: 470),
            endRadius: 430,
            options: []
        )
    }

    context.addPath(roundedPath(CGRect(x: 76, y: 76, width: 872, height: 872), radius: 230))
    context.setStrokeColor(color(0.53, 0.86, 1.0, 0.13))
    context.setLineWidth(4)
    context.strokePath()

    let mark = CGMutablePath()
    mark.move(to: CGPoint(x: 245, y: 270))
    mark.addLine(to: CGPoint(x: 390, y: 270))
    mark.addLine(to: CGPoint(x: 512, y: 585))
    mark.addLine(to: CGPoint(x: 634, y: 270))
    mark.addLine(to: CGPoint(x: 779, y: 270))
    mark.addLine(to: CGPoint(x: 577, y: 755))
    mark.addLine(to: CGPoint(x: 447, y: 755))
    mark.closeSubpath()

    context.saveGState()
    context.addPath(mark)
    context.clip()
    let markColors = [
        color(0.31, 0.88, 1.0),
        color(0.13, 0.57, 1.0)
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: markColors, locations: [0, 1]) {
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 280, y: 250),
            end: CGPoint(x: 760, y: 760),
            options: []
        )
    }
    context.restoreGState()

    let cutout = CGMutablePath()
    cutout.move(to: CGPoint(x: 440, y: 635))
    cutout.addLine(to: CGPoint(x: 584, y: 635))
    cutout.addLine(to: CGPoint(x: 512, y: 755))
    cutout.closeSubpath()
    context.addPath(cutout)
    context.setFillColor(color(0.047, 0.071, 0.106))
    context.fillPath()

    context.addPath(roundedPath(CGRect(x: 260, y: 210, width: 504, height: 14), radius: 7))
    context.setFillColor(color(0.44, 0.90, 1.0, 0.86))
    context.fillPath()

    context.fillEllipse(in: CGRect(x: 492, y: 570, width: 40, height: 40))
    context.setFillColor(color(0.88, 0.98, 1.0, 0.94))
    context.fillPath()

    guard let image = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "VANTABrandAsset", code: 2)
    }
    CGImageDestinationAddImage(destination, image, nil)
    guard CGImageDestinationFinalize(destination) else {
        throw NSError(domain: "VANTABrandAsset", code: 3)
    }
}

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    fputs("Usage: generate-brand-assets.swift <app-icon.png> <brand-mark.png>\n", stderr)
    exit(2)
}
for argument in arguments.dropFirst() {
    let destination = URL(fileURLWithPath: argument)
    try FileManager.default.createDirectory(
        at: destination.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )
    try renderBrandMark(to: destination)
}
