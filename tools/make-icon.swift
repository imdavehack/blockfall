// Renders the Blockfall app icon (1024x1024, opaque PNG) using CoreGraphics.
// Run: swift tools/make-icon.swift <output.png>
import CoreGraphics
import ImageIO
import Foundation
import UniformTypeIdentifiers

let size = 1024
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
guard let ctx = CGContext(
    data: nil, width: size, height: size,
    bitsPerComponent: 8, bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else { fatalError("no context") }

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: colorSpace, components: [r, g, b, a])!
}

// Background: deep navy vertical gradient.
let bgGradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [rgb(0.10, 0.12, 0.22), rgb(0.05, 0.06, 0.11)] as CFArray,
    locations: [0, 1]
)!
ctx.drawLinearGradient(
    bgGradient,
    start: CGPoint(x: 0, y: CGFloat(size)),
    end: CGPoint(x: 0, y: 0),
    options: []
)

func roundedRect(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

// Faint 4x4 board well behind the blocks.
let cell: CGFloat = 196
let gap: CGFloat = 22
let gridSpan = 4 * cell + 3 * gap
let originX = (CGFloat(size) - gridSpan) / 2
let originY = (CGFloat(size) - gridSpan) / 2
for r in 0..<4 {
    for c in 0..<4 {
        let rect = CGRect(
            x: originX + CGFloat(c) * (cell + gap),
            y: originY + CGFloat(r) * (cell + gap),
            width: cell, height: cell
        )
        ctx.setFillColor(rgb(1, 1, 1, 0.05))
        ctx.addPath(roundedRect(rect, radius: cell * 0.22))
        ctx.fillPath()
    }
}

// Glossy block helper: vertical gradient fill + light top stroke.
func block(_ r: Int, _ c: Int, top: CGColor, bottom: CGColor) {
    // Grid row 0 = visual top; CG origin is bottom-left.
    let rect = CGRect(
        x: originX + CGFloat(c) * (cell + gap),
        y: originY + CGFloat(3 - r) * (cell + gap),
        width: cell, height: cell
    )
    let path = roundedRect(rect, radius: cell * 0.22)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: colorSpace, colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(
        gradient,
        start: CGPoint(x: rect.midX, y: rect.maxY),
        end: CGPoint(x: rect.midX, y: rect.minY),
        options: []
    )
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setStrokeColor(rgb(1, 1, 1, 0.30))
    ctx.setLineWidth(10)
    ctx.strokePath()
    ctx.restoreGState()
}

// An L-piece, a square piece, and a single block mid-drop.
let coralTop = rgb(1.00, 0.52, 0.52), coralBot = rgb(0.85, 0.30, 0.30)
let skyTop = rgb(0.42, 0.80, 0.98), skyBot = rgb(0.16, 0.55, 0.85)
let amberTop = rgb(1.00, 0.76, 0.34), amberBot = rgb(0.92, 0.55, 0.13)
let mintTop = rgb(0.35, 0.90, 0.65), mintBot = rgb(0.13, 0.65, 0.42)

block(2, 0, top: skyTop, bottom: skyBot)
block(3, 0, top: skyTop, bottom: skyBot)
block(3, 1, top: skyTop, bottom: skyBot)

block(2, 2, top: coralTop, bottom: coralBot)
block(2, 3, top: coralTop, bottom: coralBot)
block(3, 2, top: coralTop, bottom: coralBot)
block(3, 3, top: coralTop, bottom: coralBot)

block(0, 1, top: amberTop, bottom: amberBot)

block(1, 3, top: mintTop, bottom: mintBot)

guard let image = ctx.makeImage() else { fatalError("no image") }
let outPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "AppIcon.png"
let url = URL(fileURLWithPath: outPath)
guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fatalError("no destination")
}
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else { fatalError("write failed") }
print("wrote \(outPath)")
