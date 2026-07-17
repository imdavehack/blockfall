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

// Grid row 0 = visual top; CG origin is bottom-left.
func cellRect(_ r: Int, _ c: Int) -> CGRect {
    CGRect(
        x: originX + CGFloat(c) * (cell + gap),
        y: originY + CGFloat(3 - r) * (cell + gap),
        width: cell, height: cell
    )
}

func fillGradient(_ path: CGPath, in rect: CGRect, top: CGColor, bottom: CGColor) {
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
}

func strokePath(_ path: CGPath, color: CGColor, width: CGFloat) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(width)
    ctx.strokePath()
    ctx.restoreGState()
}

// Classic glossy candy block.
func candyBlock(_ r: Int, _ c: Int, top: CGColor, bottom: CGColor) {
    let rect = cellRect(r, c)
    let path = roundedRect(rect, radius: cell * 0.22)
    fillGradient(path, in: rect, top: top, bottom: bottom)
    strokePath(path, color: rgb(1, 1, 1, 0.30), width: 10)
}

// Golden bevelled wood block.
func woodBlock(_ r: Int, _ c: Int) {
    let rect = cellRect(r, c)
    let path = roundedRect(rect, radius: cell * 0.13)
    fillGradient(path, in: rect, top: rgb(1.00, 0.85, 0.47), bottom: rgb(0.78, 0.55, 0.16))
    strokePath(path, color: rgb(0.38, 0.22, 0.03, 0.55), width: 12)
    // top light bevel
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.setFillColor(rgb(1, 1, 1, 0.4))
    ctx.fill(CGRect(x: rect.minX, y: rect.maxY - 26, width: rect.width, height: 26))
    ctx.restoreGState()
}

// Watermelon slice block: flesh, rind stripe, and seeds.
func melonBlock(_ r: Int, _ c: Int) {
    let rect = cellRect(r, c)
    let path = roundedRect(rect, radius: cell * 0.17)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    // flesh (top 68%), cream (14%), rind (bottom 18%) — CG y is flipped
    ctx.setFillColor(rgb(1.00, 0.56, 0.56))
    ctx.fill(CGRect(x: rect.minX, y: rect.minY + rect.height * 0.32, width: rect.width, height: rect.height * 0.68))
    ctx.setFillColor(rgb(1.00, 0.96, 0.93))
    ctx.fill(CGRect(x: rect.minX, y: rect.minY + rect.height * 0.18, width: rect.width, height: rect.height * 0.14))
    ctx.setFillColor(rgb(0.49, 0.77, 0.42))
    ctx.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * 0.18))
    // seeds
    ctx.setFillColor(rgb(0.35, 0.14, 0.08))
    for (fx, fy) in [(0.30, 0.72), (0.62, 0.72), (0.46, 0.50)] {
        let seed = CGRect(
            x: rect.minX + rect.width * fx - 11,
            y: rect.minY + rect.height * fy - 18,
            width: 22, height: 36
        )
        ctx.fillEllipse(in: seed)
    }
    ctx.restoreGState()
    strokePath(path, color: rgb(1, 1, 1, 0.35), width: 8)
}

// White bunny block with folded ears and a little face.
func bunnyBlock(_ r: Int, _ c: Int) {
    let rect = cellRect(r, c)
    let path = roundedRect(rect, radius: cell * 0.26)
    fillGradient(path, in: rect, top: rgb(1.00, 0.99, 0.98), bottom: rgb(0.94, 0.89, 0.86))
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    // ears (white with pink inner), hanging from the top edge
    for fx in [0.30, 0.70] {
        let ear = CGRect(
            x: rect.minX + rect.width * fx - 18,
            y: rect.maxY - rect.height * 0.34,
            width: 36, height: rect.height * 0.32
        )
        ctx.setFillColor(rgb(1.00, 0.99, 0.98))
        ctx.addPath(roundedRect(ear, radius: 18))
        ctx.fillPath()
        ctx.setFillColor(rgb(1.00, 0.76, 0.84))
        ctx.addPath(roundedRect(ear.insetBy(dx: 9, dy: 11), radius: 9))
        ctx.fillPath()
    }
    // eyes
    ctx.setFillColor(rgb(0.23, 0.16, 0.14))
    for fx in [0.36, 0.64] {
        ctx.fillEllipse(in: CGRect(
            x: rect.minX + rect.width * fx - 10,
            y: rect.minY + rect.height * 0.46 - 11,
            width: 20, height: 22
        ))
    }
    // nose + blush
    ctx.setFillColor(rgb(1.00, 0.56, 0.69))
    ctx.fillEllipse(in: CGRect(x: rect.midX - 9, y: rect.minY + rect.height * 0.36 - 7, width: 18, height: 14))
    ctx.setFillColor(rgb(1.00, 0.76, 0.84, 0.9))
    for fx in [0.18, 0.82] {
        ctx.fillEllipse(in: CGRect(
            x: rect.minX + rect.width * fx - 12,
            y: rect.minY + rect.height * 0.36 - 6,
            width: 24, height: 12
        ))
    }
    ctx.restoreGState()
}

// Faceted pink gem.
func gemBlock(_ r: Int, _ c: Int) {
    let rect = cellRect(r, c)
    func gemPath(_ inset: CGFloat) -> CGPath {
        let rr = rect.insetBy(dx: inset, dy: inset)
        let p = CGMutablePath()
        // CG y flipped: top of gem is maxY
        p.move(to: CGPoint(x: rr.midX, y: rr.maxY))
        p.addLine(to: CGPoint(x: rr.maxX, y: rr.minY + rr.height * 0.65))
        p.addLine(to: CGPoint(x: rr.minX + rr.width * 0.8, y: rr.minY))
        p.addLine(to: CGPoint(x: rr.minX + rr.width * 0.2, y: rr.minY))
        p.addLine(to: CGPoint(x: rr.minX, y: rr.minY + rr.height * 0.65))
        p.closeSubpath()
        return p
    }
    fillGradient(gemPath(0), in: rect, top: rgb(1.00, 0.55, 0.80), bottom: rgb(0.80, 0.20, 0.58))
    ctx.setFillColor(rgb(1, 1, 1, 0.35))
    ctx.addPath(gemPath(cell * 0.16))
    ctx.fillPath()
    strokePath(gemPath(0), color: rgb(1, 1, 1, 0.5), width: 8)
}

// Amber honeycomb cell.
func honeyBlock(_ r: Int, _ c: Int) {
    let rect = cellRect(r, c)
    func hexPath(_ inset: CGFloat) -> CGPath {
        let rr = rect.insetBy(dx: inset, dy: inset)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: rr.midX, y: rr.maxY))
        p.addLine(to: CGPoint(x: rr.minX + rr.width * 0.96, y: rr.minY + rr.height * 0.75))
        p.addLine(to: CGPoint(x: rr.minX + rr.width * 0.96, y: rr.minY + rr.height * 0.25))
        p.addLine(to: CGPoint(x: rr.midX, y: rr.minY))
        p.addLine(to: CGPoint(x: rr.minX + rr.width * 0.04, y: rr.minY + rr.height * 0.25))
        p.addLine(to: CGPoint(x: rr.minX + rr.width * 0.04, y: rr.minY + rr.height * 0.75))
        p.closeSubpath()
        return p
    }
    fillGradient(hexPath(0), in: rect, top: rgb(1.00, 0.84, 0.37), bottom: rgb(0.94, 0.66, 0.17))
    fillGradient(hexPath(cell * 0.14), in: rect, top: rgb(0.91, 0.61, 0.11), bottom: rgb(0.79, 0.49, 0.03))
}

// The assortment: a wood L, a watermelon square, and one-off treats.
woodBlock(2, 0)
woodBlock(3, 0)
woodBlock(3, 1)

melonBlock(2, 2)
melonBlock(2, 3)
melonBlock(3, 2)
melonBlock(3, 3)

bunnyBlock(0, 1)
candyBlock(0, 3, top: rgb(0.42, 0.80, 0.98), bottom: rgb(0.16, 0.55, 0.85))
honeyBlock(1, 0)
gemBlock(1, 3)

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
