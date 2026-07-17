import SwiftUI

// MARK: - Face detection
//
// When a lone NxN square of blocks sits isolated on the board (no filled
// orthogonal neighbours), it comes alive with a kawaii face. Detection runs
// after every board change; the variety is a stable hash of the spot so a
// face never flickers between moves, but a fresh salt each game keeps the
// cast rotating.

struct FaceSpot: Identifiable, Equatable {
    let origin: GridPoint
    let size: Int
    let variety: Int

    var id: String { "\(origin.r):\(origin.c):\(size)" }
}

enum FaceFinder {
    static let varietyCount = 20

    static func spots(in board: Board, excluding: Set<GridPoint>, salt: Int) -> [FaceSpot] {
        var claimed = Set<GridPoint>()
        var result: [FaceSpot] = []

        for n in [4, 3, 2] {
            for r in 0...(Board.size - n) {
                colLoop: for c in 0...(Board.size - n) {
                    var region: [GridPoint] = []
                    region.reserveCapacity(n * n)
                    for rr in r..<(r + n) {
                        for cc in c..<(c + n) {
                            let p = GridPoint(r: rr, c: cc)
                            guard board[p] != nil, !claimed.contains(p), !excluding.contains(p) else {
                                continue colLoop
                            }
                            region.append(p)
                        }
                    }
                    guard isRingEmpty(board, r: r, c: c, n: n) else { continue }
                    claimed.formUnion(region)
                    let hash = abs(r &* 31 &+ c &* 7 &+ n &* 13 &+ salt)
                    result.append(FaceSpot(
                        origin: GridPoint(r: r, c: c),
                        size: n,
                        variety: hash % varietyCount
                    ))
                }
            }
        }
        return result
    }

    /// True when every orthogonal neighbour of the NxN region is empty or off-board.
    private static func isRingEmpty(_ board: Board, r: Int, c: Int, n: Int) -> Bool {
        for cc in c..<(c + n) {
            for p in [GridPoint(r: r - 1, c: cc), GridPoint(r: r + n, c: cc)] {
                if Board.contains(p), board[p] != nil { return false }
            }
        }
        for rr in r..<(r + n) {
            for p in [GridPoint(r: rr, c: c - 1), GridPoint(r: rr, c: c + n)] {
                if Board.contains(p), board[p] != nil { return false }
            }
        }
        return true
    }
}

// MARK: - Face rendering
//
// All twenty varieties are drawn in one Canvas from shared parts (eyes,
// mouths, blush, accessories) in unit coordinates scaled by the face size.
// The face blinks every few seconds and bobs gently.

struct KawaiiFaceView: View {
    let variety: Int
    let size: CGFloat

    private static let ink = Color(red: 0.16, green: 0.11, blue: 0.08)
    private static let blushPink = Color(red: 1.0, green: 0.62, blue: 0.77)

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20)) { context in
            let t = context.date.timeIntervalSinceReferenceDate + Double(variety) * 0.73
            let blink = t.truncatingRemainder(dividingBy: 3.4) < 0.14
            let bob = CGFloat(sin(t * 2.1)) * size * 0.015

            Canvas { g, _ in
                draw(in: g, blink: blink)
            }
            .frame(width: size, height: size)
            .offset(y: bob)
        }
        .allowsHitTesting(false)
    }

    // MARK: Drawing

    private func draw(in g: GraphicsContext, blink: Bool) {
        switch variety {
        case 0: // Classic Sparkle
            sparkleEyes(g, blink: blink); blush(g); smile(g)
        case 1: // Party Time
            partyHat(g); sparkleEyes(g, blink: blink); blush(g); laugh(g)
        case 2: // Winky
            sparkleEye(g, x: 0.32, blink: blink); arcEye(g, x: 0.68); blush(g); tongue(g)
        case 3: // Sleepy
            arcEye(g, x: 0.32, down: true); arcEye(g, x: 0.68, down: true); zz(g); oMouth(g, scale: 0.7)
        case 4: // Giggles
            arcEye(g, x: 0.32); arcEye(g, x: 0.68); blush(g); laugh(g)
        case 5: // Heart Eyes
            glyphEye(g, "♥", x: 0.32, color: Color(red: 1, green: 0.31, blue: 0.55))
            glyphEye(g, "♥", x: 0.68, color: Color(red: 1, green: 0.31, blue: 0.55))
            laugh(g, scale: 0.85)
        case 6: // Starstruck
            glyphEye(g, "★", x: 0.32, color: Color(red: 0.94, green: 0.71, blue: 0.16))
            glyphEye(g, "★", x: 0.68, color: Color(red: 0.94, green: 0.71, blue: 0.16))
            oMouth(g)
        case 7: // Shy Guy
            sparkleEyes(g, blink: blink, look: CGPoint(x: -0.35, y: 0.2))
            blush(g, big: true); smile(g, scale: 0.6)
        case 8: // Cheeky
            sparkleEyes(g, blink: blink); tongue(g, scale: 1.3)
        case 9: // Gasp!
            sparkleEyes(g, blink: blink, scale: 1.2); oMouth(g, scale: 1.3)
        case 10: // Too Cool
            sunnies(g); smile(g, offsetX: -0.06)
        case 11: // Kitty
            catEars(g); sparkleEyes(g, blink: blink); whiskers(g); catMouth(g)
        case 12: // Grumpy Cute
            brows(g); sparkleEyes(g, blink: blink, scale: 0.72); pout(g)
        case 13: // Dizzy
            glyphEye(g, "✕", x: 0.32, color: Self.ink); glyphEye(g, "✕", x: 0.68, color: Self.ink)
            oMouth(g, scale: 0.9)
        case 14: // Little Angel
            halo(g); arcEye(g, x: 0.32); arcEye(g, x: 0.68); smile(g)
        case 15: // Happy Tears
            arcEye(g, x: 0.32); arcEye(g, x: 0.68); tears(g); laugh(g)
        case 16: // Blowing a Kiss
            sparkleEye(g, x: 0.32, blink: blink); arcEye(g, x: 0.68)
            blush(g, onlyLeft: true); kissMouth(g); floatHeart(g)
        case 17: // Nerdy
            specs(g); sparkleEyes(g, blink: blink, scale: 0.62); teeth(g)
        case 18: // Singalong
            arcEye(g, x: 0.32); arcEye(g, x: 0.68); blush(g); singMouth(g); notes(g)
        case 19: // Royalty
            crown(g); sparkleEyes(g, blink: blink); blush(g); smile(g)
        default:
            sparkleEyes(g, blink: blink); blush(g); smile(g)
        }
    }

    // MARK: Shared parts (unit coordinates × size)

    private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * size, y: y * size) }
    private func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: (x - w / 2) * size, y: (y - h / 2) * size, width: w * size, height: h * size)
    }

    private func sparkleEyes(_ g: GraphicsContext, blink: Bool, scale: CGFloat = 1, look: CGPoint = .zero) {
        sparkleEye(g, x: 0.32, blink: blink, scale: scale, look: look)
        sparkleEye(g, x: 0.68, blink: blink, scale: scale, look: look)
    }

    private func sparkleEye(_ g: GraphicsContext, x: CGFloat, blink: Bool,
                            scale: CGFloat = 1, look: CGPoint = .zero) {
        let y: CGFloat = 0.42
        let w = 0.20 * scale, h = 0.25 * scale
        if blink {
            var p = Path()
            p.move(to: pt(x - w / 2, y))
            p.addQuadCurve(to: pt(x + w / 2, y), control: pt(x, y + 0.05))
            g.stroke(p, with: .color(Self.ink), style: .init(lineWidth: size * 0.035, lineCap: .round))
            return
        }
        g.fill(Path(ellipseIn: rect(x, y, w, h)), with: .color(.white))
        g.stroke(Path(ellipseIn: rect(x, y, w, h)), with: .color(Self.ink), lineWidth: size * 0.03)
        let px = x + look.x * w * 0.25
        let py = y + look.y * h * 0.25
        g.fill(Path(ellipseIn: rect(px, py, w * 0.5, h * 0.5)), with: .color(Self.ink))
        g.fill(Path(ellipseIn: rect(px - w * 0.1, py - h * 0.12, w * 0.16, h * 0.16)), with: .color(.white))
    }

    private func arcEye(_ g: GraphicsContext, x: CGFloat, down: Bool = false) {
        let y: CGFloat = 0.42
        var p = Path()
        p.move(to: pt(x - 0.09, y))
        p.addQuadCurve(to: pt(x + 0.09, y), control: pt(x, y + (down ? 0.09 : -0.09)))
        g.stroke(p, with: .color(Self.ink), style: .init(lineWidth: size * 0.038, lineCap: .round))
    }

    private func glyphEye(_ g: GraphicsContext, _ glyph: String, x: CGFloat, color: Color) {
        g.draw(
            Text(glyph).font(.system(size: size * 0.24, weight: .black)).foregroundStyle(color),
            at: pt(x, 0.42)
        )
    }

    private func brows(_ g: GraphicsContext) {
        for (x, angle) in [(CGFloat(0.32), CGFloat(0.06)), (0.68, -0.06)] {
            var p = Path()
            p.move(to: pt(x - 0.08, 0.28 - angle))
            p.addLine(to: pt(x + 0.08, 0.28 + angle))
            g.stroke(p, with: .color(Self.ink), style: .init(lineWidth: size * 0.035, lineCap: .round))
        }
    }

    private func blush(_ g: GraphicsContext, big: Bool = false, onlyLeft: Bool = false) {
        let w: CGFloat = big ? 0.17 : 0.13
        let h: CGFloat = big ? 0.09 : 0.07
        g.fill(Path(ellipseIn: rect(0.16, 0.58, w, h)), with: .color(Self.blushPink.opacity(0.9)))
        if !onlyLeft {
            g.fill(Path(ellipseIn: rect(0.84, 0.58, w, h)), with: .color(Self.blushPink.opacity(0.9)))
        }
    }

    // Mouths

    private func smile(_ g: GraphicsContext, scale: CGFloat = 1, offsetX: CGFloat = 0) {
        var p = Path()
        let w = 0.07 * scale
        p.move(to: pt(0.5 - w + offsetX, 0.64))
        p.addQuadCurve(to: pt(0.5 + w + offsetX, 0.64), control: pt(0.5 + offsetX, 0.64 + 0.08 * scale))
        g.stroke(p, with: .color(Self.ink), style: .init(lineWidth: size * 0.035, lineCap: .round))
    }

    private func laugh(_ g: GraphicsContext, scale: CGFloat = 1) {
        let w = 0.22 * scale, h = 0.15 * scale
        var p = Path()
        p.move(to: pt(0.5 - w / 2, 0.63))
        p.addLine(to: pt(0.5 + w / 2, 0.63))
        p.addQuadCurve(to: pt(0.5 - w / 2, 0.63), control: pt(0.5, 0.63 + h * 2))
        g.fill(p, with: .color(Color(red: 0.48, green: 0.16, blue: 0.16)))
        g.fill(Path(ellipseIn: rect(0.5, 0.63 + h * 0.75, w * 0.6, h * 0.55)),
               with: .color(Color(red: 1, green: 0.56, blue: 0.66)))
    }

    private func oMouth(_ g: GraphicsContext, scale: CGFloat = 1) {
        g.stroke(Path(ellipseIn: rect(0.5, 0.66, 0.09 * scale, 0.11 * scale)),
                 with: .color(Self.ink), lineWidth: size * 0.032)
    }

    private func pout(_ g: GraphicsContext) {
        var p = Path()
        p.move(to: pt(0.43, 0.68))
        p.addQuadCurve(to: pt(0.57, 0.68), control: pt(0.5, 0.61))
        g.stroke(p, with: .color(Self.ink), style: .init(lineWidth: size * 0.035, lineCap: .round))
    }

    private func tongue(_ g: GraphicsContext, scale: CGFloat = 1) {
        smile(g, scale: 1.1 * scale)
        let w = 0.09 * scale, h = 0.1 * scale
        var p = Path(roundedRect: rect(0.52, 0.7 + h / 2, w, h), cornerRadius: w * size / 2)
        g.fill(p, with: .color(Color(red: 1, green: 0.48, blue: 0.62)))
        p = Path()
        g.stroke(Path(roundedRect: rect(0.52, 0.7 + h / 2, w, h), cornerRadius: w * size / 2),
                 with: .color(Self.ink), lineWidth: size * 0.02)
    }

    private func kissMouth(_ g: GraphicsContext) {
        g.draw(
            Text("✕").font(.system(size: size * 0.11, weight: .black)).foregroundStyle(Self.ink),
            at: pt(0.5, 0.67)
        )
    }

    private func catMouth(_ g: GraphicsContext) {
        for x in [CGFloat(0.44), 0.56] {
            var p = Path()
            p.move(to: pt(x - 0.06, 0.64))
            p.addQuadCurve(to: pt(x + 0.06, 0.64), control: pt(x, 0.7))
            g.stroke(p, with: .color(Self.ink), style: .init(lineWidth: size * 0.028, lineCap: .round))
        }
    }

    private func teeth(_ g: GraphicsContext) {
        let r = rect(0.5, 0.67, 0.18, 0.1)
        g.fill(Path(roundedRect: r, cornerRadius: size * 0.02), with: .color(.white))
        g.stroke(Path(roundedRect: r, cornerRadius: size * 0.02), with: .color(Self.ink), lineWidth: size * 0.025)
        var mid = Path()
        mid.move(to: pt(0.5, 0.62))
        mid.addLine(to: pt(0.5, 0.72))
        g.stroke(mid, with: .color(Self.ink), lineWidth: size * 0.02)
    }

    private func singMouth(_ g: GraphicsContext) {
        g.fill(Path(ellipseIn: rect(0.5, 0.67, 0.13, 0.16)), with: .color(Color(red: 0.48, green: 0.16, blue: 0.16)))
        g.stroke(Path(ellipseIn: rect(0.5, 0.67, 0.13, 0.16)), with: .color(Self.ink), lineWidth: size * 0.025)
    }

    // Accessories

    private func partyHat(_ g: GraphicsContext) {
        var hat = Path()
        hat.move(to: pt(0.68, 0.02))
        hat.addLine(to: pt(0.82, 0.24))
        hat.addLine(to: pt(0.56, 0.24))
        hat.closeSubpath()
        g.fill(hat, with: .linearGradient(
            Gradient(colors: [Color(red: 1, green: 0.71, blue: 0.28), Color(red: 0.95, green: 0.51, blue: 0.18)]),
            startPoint: pt(0.68, 0.02), endPoint: pt(0.68, 0.24)
        ))
        g.fill(Path(ellipseIn: rect(0.68, 0.03, 0.08, 0.08)), with: .color(Color(red: 1, green: 0.37, blue: 0.55)))
    }

    private func halo(_ g: GraphicsContext) {
        g.stroke(Path(ellipseIn: rect(0.5, 0.12, 0.36, 0.1)),
                 with: .color(Color(red: 1, green: 0.84, blue: 0.37)), lineWidth: size * 0.045)
    }

    private func crown(_ g: GraphicsContext) {
        var p = Path()
        p.move(to: pt(0.36, 0.2))
        p.addLine(to: pt(0.36, 0.08))
        p.addLine(to: pt(0.43, 0.14))
        p.addLine(to: pt(0.5, 0.04))
        p.addLine(to: pt(0.57, 0.14))
        p.addLine(to: pt(0.64, 0.08))
        p.addLine(to: pt(0.64, 0.2))
        p.closeSubpath()
        g.fill(p, with: .linearGradient(
            Gradient(colors: [Color(red: 1, green: 0.88, blue: 0.42), Color(red: 0.94, green: 0.71, blue: 0.16)]),
            startPoint: pt(0.5, 0.04), endPoint: pt(0.5, 0.2)
        ))
    }

    private func catEars(_ g: GraphicsContext) {
        for x in [CGFloat(0.28), 0.72] {
            var ear = Path()
            ear.move(to: pt(x - 0.1, 0.2))
            ear.addLine(to: pt(x, 0.04))
            ear.addLine(to: pt(x + 0.1, 0.2))
            ear.closeSubpath()
            g.fill(ear, with: .color(Self.ink.opacity(0.75)))
            var inner = Path()
            inner.move(to: pt(x - 0.05, 0.18))
            inner.addLine(to: pt(x, 0.09))
            inner.addLine(to: pt(x + 0.05, 0.18))
            inner.closeSubpath()
            g.fill(inner, with: .color(Self.blushPink))
        }
    }

    private func whiskers(_ g: GraphicsContext) {
        for (x, dir) in [(CGFloat(0.06), CGFloat(1)), (0.94, -1)] {
            for (i, dy) in [CGFloat(-0.02), 0.04].enumerated() {
                var p = Path()
                p.move(to: pt(x, 0.58 + dy))
                p.addLine(to: pt(x + dir * 0.14, 0.55 + dy + CGFloat(i) * 0.03))
                g.stroke(p, with: .color(Self.ink.opacity(0.8)),
                         style: .init(lineWidth: size * 0.022, lineCap: .round))
            }
        }
    }

    private func tears(_ g: GraphicsContext) {
        for x in [CGFloat(0.17), 0.83] {
            g.fill(Path(ellipseIn: rect(x, 0.52, 0.07, 0.11)),
                   with: .color(Color(red: 0.48, green: 0.78, blue: 0.96)))
        }
    }

    private func sunnies(_ g: GraphicsContext) {
        for x in [CGFloat(0.32), 0.68] {
            g.fill(Path(roundedRect: rect(x, 0.42, 0.26, 0.2), cornerRadius: size * 0.06),
                   with: .color(Color(red: 0.1, green: 0.1, blue: 0.14)))
        }
        var bridge = Path()
        bridge.move(to: pt(0.42, 0.4))
        bridge.addLine(to: pt(0.58, 0.4))
        g.stroke(bridge, with: .color(Color(red: 0.1, green: 0.1, blue: 0.14)), lineWidth: size * 0.035)
        for x in [CGFloat(0.26), 0.62] {
            g.fill(Path(ellipseIn: rect(x, 0.38, 0.06, 0.04)), with: .color(.white.opacity(0.45)))
        }
    }

    private func specs(_ g: GraphicsContext) {
        let frame = Color(red: 0.35, green: 0.27, blue: 0.2)
        for x in [CGFloat(0.32), 0.68] {
            g.fill(Path(ellipseIn: rect(x, 0.42, 0.26, 0.28)), with: .color(.white.opacity(0.35)))
            g.stroke(Path(ellipseIn: rect(x, 0.42, 0.26, 0.28)), with: .color(frame), lineWidth: size * 0.03)
        }
        var bridge = Path()
        bridge.move(to: pt(0.45, 0.4))
        bridge.addLine(to: pt(0.55, 0.4))
        g.stroke(bridge, with: .color(frame), lineWidth: size * 0.03)
    }

    private func zz(_ g: GraphicsContext) {
        g.draw(Text("z").font(.system(size: size * 0.16, weight: .black)).foregroundStyle(Color(red: 0.54, green: 0.7, blue: 0.91)),
               at: pt(0.86, 0.14))
        g.draw(Text("z").font(.system(size: size * 0.1, weight: .black)).foregroundStyle(Color(red: 0.54, green: 0.7, blue: 0.91)),
               at: pt(0.95, 0.05))
    }

    private func floatHeart(_ g: GraphicsContext) {
        g.draw(Text("♥").font(.system(size: size * 0.16, weight: .black)).foregroundStyle(Color(red: 1, green: 0.31, blue: 0.55)),
               at: pt(0.88, 0.1))
    }

    private func notes(_ g: GraphicsContext) {
        g.draw(Text("♪").font(.system(size: size * 0.17, weight: .black)).foregroundStyle(Color(red: 0.37, green: 0.48, blue: 0.91)),
               at: pt(0.88, 0.1))
        g.draw(Text("♪").font(.system(size: size * 0.11, weight: .black)).foregroundStyle(Color(red: 0.37, green: 0.48, blue: 0.91)),
               at: pt(0.76, 0.03))
    }
}
