import SwiftUI

// MARK: - Tile theme model
//
// A theme restyles everything the player sees: the tiles, the table they sit
// on, the empty grid, the score charm, and the colors of the clear-burst
// particles. Every theme is a pure-code recipe — gradients, shapes and Canvas
// drawing — so the whole catalogue costs no image assets at all.

struct TileTheme: Identifiable {
    let id: Int
    let name: String
    /// Emoji drawn behind the hero score.
    let charm: String
    let bgTop: Color
    let bgBottom: Color
    /// Light backgrounds flip the HUD ink to dark.
    let light: Bool
    /// Clear-burst / confetti colors.
    let particles: [Color]
    /// Draws one block at the given size.
    let tile: (BlockColor, CGFloat) -> AnyView

    var ink: Color { light ? Color(red: 0.20, green: 0.13, blue: 0.10) : .white }
    var inkSecondary: Color { ink.opacity(0.55) }
    var boardWell: Color { light ? .black.opacity(0.10) : .white.opacity(0.07) }
    var boardSurface: Color { light ? .black.opacity(0.06) : .white.opacity(0.03) }
    var background: LinearGradient {
        LinearGradient(colors: [bgTop, bgBottom], startPoint: .top, endPoint: .bottom)
    }
}

// MARK: - Environment plumbing

private struct TileThemeKey: EnvironmentKey {
    static let defaultValue: TileTheme = ThemeCatalog.all[0]
}

extension EnvironmentValues {
    var tileTheme: TileTheme {
        get { self[TileThemeKey.self] }
        set { self[TileThemeKey.self] = newValue }
    }
}

// MARK: - Small helpers

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

private func av(_ v: some View) -> AnyView { AnyView(v) }

private func shape(_ size: CGFloat, _ rf: CGFloat = 0.24) -> RoundedRectangle {
    RoundedRectangle(cornerRadius: size * rf, style: .continuous)
}

/// Hard-stop horizontal bands, top to bottom. Fractions should sum to 1.
private func bands(_ list: [(Color, CGFloat)]) -> LinearGradient {
    var stops: [Gradient.Stop] = []
    var acc: CGFloat = 0
    for (color, fraction) in list {
        stops.append(.init(color: color, location: acc))
        acc += fraction
        stops.append(.init(color: color, location: acc))
    }
    return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
}

/// Diagonal light-to-dark gradient stroke that reads as a chiselled bevel.
private func bevelStroke(_ size: CGFloat, rf: CGFloat, light: Color, dark: Color, width: CGFloat) -> some View {
    shape(size, rf).strokeBorder(
        LinearGradient(colors: [light, .clear, dark], startPoint: .topLeading, endPoint: .bottomTrailing),
        lineWidth: max(1, size * width)
    )
}

// MARK: - Shared tile builders

/// The classic glossy block (launch look).
private func glossTile(_ base: Color, _ size: CGFloat, rf: CGFloat = 0.24) -> AnyView {
    av(
        shape(size, rf)
            .fill(LinearGradient(colors: [base, base.opacity(0.72)], startPoint: .top, endPoint: .bottom))
            .overlay(
                shape(size, rf)
                    .strokeBorder(.white.opacity(0.28), lineWidth: max(1, size * 0.05))
                    .blendMode(.plusLighter)
            )
            .frame(width: size, height: size)
    )
}

private func bevelTile(_ top: Color, _ bottom: Color, _ size: CGFloat,
                       rf: CGFloat = 0.13, lightEdge: CGFloat = 0.5, darkEdge: CGFloat = 0.4) -> AnyView {
    av(
        shape(size, rf)
            .fill(LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(bevelStroke(size, rf: rf, light: .white.opacity(lightEdge), dark: .black.opacity(darkEdge), width: 0.11))
            .frame(width: size, height: size)
    )
}

/// Base fill plus a centered text glyph (hearts, snowflakes, crowns…).
private func emblemTile(_ fill: LinearGradient, _ size: CGFloat, rf: CGFloat,
                        glyph: String, glyphColor: Color, glyphScale: CGFloat = 0.5,
                        border: Color? = nil) -> AnyView {
    av(
        shape(size, rf)
            .fill(fill)
            .overlay(
                Text(glyph)
                    .font(.system(size: size * glyphScale, weight: .black, design: .rounded))
                    .foregroundStyle(glyphColor)
            )
            .overlay {
                if let border {
                    shape(size, rf).strokeBorder(border, lineWidth: max(1, size * 0.06))
                }
            }
            .overlay(bevelStroke(size, rf: rf, light: .white.opacity(0.3), dark: .black.opacity(0.25), width: 0.07))
            .frame(width: size, height: size)
    )
}

/// Deterministic scatter of dots/sprinkles (fractional coordinates).
private struct DotSpec {
    let x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, rot: CGFloat
    let colorIndex: Int
}

private let sprinkleSpec: [DotSpec] = [
    .init(x: 0.22, y: 0.20, w: 0.16, h: 0.06, rot: -25, colorIndex: 0),
    .init(x: 0.62, y: 0.14, w: 0.16, h: 0.06, rot: 40, colorIndex: 1),
    .init(x: 0.80, y: 0.42, w: 0.16, h: 0.06, rot: -60, colorIndex: 2),
    .init(x: 0.30, y: 0.52, w: 0.16, h: 0.06, rot: 15, colorIndex: 3),
    .init(x: 0.55, y: 0.72, w: 0.16, h: 0.06, rot: -35, colorIndex: 4),
    .init(x: 0.18, y: 0.80, w: 0.16, h: 0.06, rot: 55, colorIndex: 5),
    .init(x: 0.78, y: 0.82, w: 0.16, h: 0.06, rot: 5, colorIndex: 0),
]

private func dotCanvas(_ size: CGFloat, spec: [DotSpec], colors: [Color]) -> some View {
    Canvas { g, _ in
        for d in spec {
            let rect = CGRect(x: -d.w * size / 2, y: -d.h * size / 2, width: d.w * size, height: d.h * size)
            var ctx = g
            ctx.translateBy(x: d.x * size, y: d.y * size)
            ctx.rotate(by: .degrees(d.rot))
            ctx.fill(Path(roundedRect: rect, cornerRadius: rect.height / 2),
                     with: .color(colors[d.colorIndex % colors.count]))
        }
    }
    .frame(width: size, height: size)
}

// MARK: - Custom shapes

private struct Hexagon: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.5, y: 0))
        p.addLine(to: CGPoint(x: w * 0.96, y: h * 0.25))
        p.addLine(to: CGPoint(x: w * 0.96, y: h * 0.75))
        p.addLine(to: CGPoint(x: w * 0.5, y: h))
        p.addLine(to: CGPoint(x: w * 0.04, y: h * 0.75))
        p.addLine(to: CGPoint(x: w * 0.04, y: h * 0.25))
        p.closeSubpath()
        return p
    }
}

private struct GemShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        var p = Path()
        p.move(to: CGPoint(x: w * 0.5, y: 0))
        p.addLine(to: CGPoint(x: w, y: h * 0.35))
        p.addLine(to: CGPoint(x: w * 0.8, y: h))
        p.addLine(to: CGPoint(x: w * 0.2, y: h))
        p.addLine(to: CGPoint(x: 0, y: h * 0.35))
        p.closeSubpath()
        return p
    }
}

/// Rounded rectangle with per-corner radii (petals, leaves, sea glass…).
private func unevenTile(_ size: CGFloat, tl: CGFloat, tr: CGFloat, bl: CGFloat, br: CGFloat) -> UnevenRoundedRectangle {
    UnevenRoundedRectangle(
        topLeadingRadius: size * tl,
        bottomLeadingRadius: size * bl,
        bottomTrailingRadius: size * br,
        topTrailingRadius: size * tr,
        style: .continuous
    )
}

// MARK: - Palettes

private func neonColor(_ c: BlockColor) -> Color {
    switch c {
    case .coral: return Color(hex: 0xFF2D96)
    case .amber: return Color(hex: 0xFFB32D)
    case .mint: return Color(hex: 0x2DFFA8)
    case .sky: return Color(hex: 0x2DE9FF)
    case .violet: return Color(hex: 0xA82DFF)
    case .rose: return Color(hex: 0xFF2D55)
    }
}

private func pastelColor(_ c: BlockColor) -> Color {
    switch c {
    case .coral: return Color(hex: 0xFFB3A8)
    case .amber: return Color(hex: 0xFFD48A)
    case .mint: return Color(hex: 0xA8E6C8)
    case .sky: return Color(hex: 0xA8D4F7)
    case .violet: return Color(hex: 0xC8B3F0)
    case .rose: return Color(hex: 0xF1A7D8)
    }
}

private func brightColor(_ c: BlockColor) -> Color {
    switch c {
    case .coral: return Color(hex: 0xFF5F6D)
    case .amber: return Color(hex: 0xFFB648)
    case .mint: return Color(hex: 0x6EE77A)
    case .sky: return Color(hex: 0x5BC9FF)
    case .violet: return Color(hex: 0xB18CFF)
    case .rose: return Color(hex: 0xFF7AD9)
    }
}

private func warmColor(_ c: BlockColor) -> Color {
    switch c {
    case .coral: return Color(hex: 0xE85A3A)
    case .amber: return Color(hex: 0xFFB02D)
    case .mint: return Color(hex: 0xD8C24A)
    case .sky: return Color(hex: 0xE0701A)
    case .violet: return Color(hex: 0xC03318)
    case .rose: return Color(hex: 0xFFD75E)
    }
}

// MARK: - Critter tiles (bunny / kitty / puppy faces drawn in Canvas)

private enum Critter { case bunny, kitty, puppy }

private func critterTile(_ kind: Critter, _ size: CGFloat) -> AnyView {
    let body: (Color, Color, CGFloat) // top, bottom, corner fraction
    switch kind {
    case .bunny: body = (Color(hex: 0xFFFDFB), Color(hex: 0xF5E8E0), 0.28)
    case .kitty: body = (Color(hex: 0xFFB35E), Color(hex: 0xEF8F33), 0.24)
    case .puppy: body = (Color(hex: 0xE8B877), Color(hex: 0xCF9750), 0.26)
    }
    return av(
        ZStack {
            shape(size, body.2)
                .fill(LinearGradient(colors: [body.0, body.1], startPoint: .top, endPoint: .bottom))
                .overlay(bevelStroke(size, rf: body.2, light: .white.opacity(0.5), dark: .black.opacity(0.2), width: 0.07))
            Canvas { g, _ in
                let s = size
                let ink = Color(red: 0.23, green: 0.16, blue: 0.14)
                switch kind {
                case .bunny:
                    // ears folded down onto the tile
                    for x in [0.30, 0.70] {
                        let ear = CGRect(x: s * (x - 0.09), y: s * 0.03, width: s * 0.18, height: s * 0.30)
                        g.fill(Path(roundedRect: ear, cornerRadius: s * 0.09), with: .color(Color(hex: 0xFFFDFB)))
                        let inner = ear.insetBy(dx: s * 0.045, dy: s * 0.055)
                        g.fill(Path(roundedRect: inner, cornerRadius: s * 0.05), with: .color(Color(hex: 0xFFC2D6)))
                    }
                case .kitty:
                    // pointy ears
                    for x in [0.28, 0.72] {
                        var p = Path()
                        p.move(to: CGPoint(x: s * (x - 0.13), y: s * 0.16))
                        p.addLine(to: CGPoint(x: s * x, y: s * 0.01))
                        p.addLine(to: CGPoint(x: s * (x + 0.13), y: s * 0.16))
                        p.closeSubpath()
                        g.fill(p, with: .color(Color(hex: 0xE07F22)))
                    }
                    // tabby stripes
                    for x in [0.36, 0.5, 0.64] {
                        let bar = CGRect(x: s * (x - 0.025), y: s * 0.10, width: s * 0.05, height: s * 0.16)
                        g.fill(Path(roundedRect: bar, cornerRadius: s * 0.02),
                               with: .color(Color(hex: 0xC86A14).opacity(0.55)))
                    }
                case .puppy:
                    // floppy ears hanging down the sides
                    for x in [0.10, 0.90] {
                        let ear = CGRect(x: s * (x - 0.10), y: s * 0.08, width: s * 0.20, height: s * 0.42)
                        g.fill(Path(roundedRect: ear, cornerRadius: s * 0.10),
                               with: .color(Color(hex: 0x96602A)))
                    }
                }
                // shared face: eyes + nose
                for x in [0.36, 0.64] {
                    g.fill(Path(ellipseIn: CGRect(x: s * (x - 0.05), y: s * 0.40, width: s * 0.10, height: s * 0.11)),
                           with: .color(ink))
                    g.fill(Path(ellipseIn: CGRect(x: s * (x - 0.02), y: s * 0.42, width: s * 0.035, height: s * 0.035)),
                           with: .color(.white))
                }
                switch kind {
                case .bunny:
                    g.fill(Path(ellipseIn: CGRect(x: s * 0.455, y: s * 0.57, width: s * 0.09, height: s * 0.07)),
                           with: .color(Color(hex: 0xFF8FB0)))
                    for x in [0.20, 0.80] {
                        g.fill(Path(ellipseIn: CGRect(x: s * (x - 0.06), y: s * 0.58, width: s * 0.12, height: s * 0.06)),
                               with: .color(Color(hex: 0xFFC2D6)))
                    }
                case .kitty:
                    var nose = Path()
                    nose.move(to: CGPoint(x: s * 0.46, y: s * 0.58))
                    nose.addLine(to: CGPoint(x: s * 0.54, y: s * 0.58))
                    nose.addLine(to: CGPoint(x: s * 0.50, y: s * 0.64))
                    nose.closeSubpath()
                    g.fill(nose, with: .color(Color(hex: 0xE05A7A)))
                    for x: CGFloat in [0.08, 0.92] {
                        let dir: CGFloat = x < 0.5 ? 1 : -1
                        for (i, dy) in [-0.02, 0.03].enumerated() {
                            var w = Path()
                            w.move(to: CGPoint(x: s * x, y: s * (0.58 + dy)))
                            w.addLine(to: CGPoint(x: s * (x + dir * 0.16), y: s * (0.56 + dy + Double(i) * 0.02)))
                            g.stroke(w, with: .color(ink.opacity(0.7)), lineWidth: max(1, s * 0.02))
                        }
                    }
                case .puppy:
                    g.fill(Path(ellipseIn: CGRect(x: s * 0.44, y: s * 0.56, width: s * 0.12, height: s * 0.09)),
                           with: .color(ink))
                    g.fill(Path(roundedRect: CGRect(x: s * 0.46, y: s * 0.66, width: s * 0.08, height: s * 0.13),
                                cornerRadius: s * 0.04),
                           with: .color(Color(hex: 0xFF8FA8)))
                }
            }
        }
        .frame(width: size, height: size)
    )
}

// MARK: - Theme catalogue

enum ThemeCatalog {
    static func theme(at index: Int) -> TileTheme {
        all[((index % all.count) + all.count) % all.count]
    }

    static let all: [TileTheme] = {
        var t: [TileTheme] = []
        let rainbow: [Color] = [
            Color(hex: 0xFF5F6D), Color(hex: 0xFFB648), Color(hex: 0xFFE93B),
            Color(hex: 0x6EE77A), Color(hex: 0x5BC9FF), Color(hex: 0xB18CFF), Color(hex: 0xFF7AD9),
        ]

        // ── Materials & Classics ──────────────────────────────────────────

        t.append(TileTheme(
            id: 0, name: "Candy Gloss", charm: "💛",
            bgTop: Color(hex: 0x121527), bgBottom: Color(hex: 0x0A0C1A), light: false,
            particles: rainbow,
            tile: { c, s in glossTile(Theme.color(for: c), s) }
        ))

        t.append(TileTheme(
            id: 1, name: "Wooden Blocks", charm: "🧡",
            bgTop: Color(hex: 0xB06A2C), bgBottom: Color(hex: 0x96551F), light: false,
            particles: [Color(hex: 0xFFD977), Color(hex: 0xEAB648), Color(hex: 0xC78D2A)],
            tile: { _, s in bevelTile(Color(hex: 0xFFD977), Color(hex: 0xC78D2A), s) }
        ))

        t.append(TileTheme(
            id: 2, name: "Stone Ruins", charm: "🤎",
            bgTop: Color(hex: 0x7A6E62), bgBottom: Color(hex: 0x62574C), light: false,
            particles: [Color(hex: 0xEFE0C8), Color(hex: 0xCDB28C), Color(hex: 0xA88F68)],
            tile: { _, s in
                av(
                    shape(s, 0.16)
                        .fill(LinearGradient(colors: [Color(hex: 0xEFE0C8), Color(hex: 0xCDB28C)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            RadialGradient(colors: [.white.opacity(0.35), .clear],
                                           center: .init(x: 0.3, y: 0.25), startRadius: 0, endRadius: s * 0.5)
                                .clipShape(shape(s, 0.16))
                        )
                        .overlay(bevelStroke(s, rf: 0.16, light: .white.opacity(0.4), dark: Color(hex: 0x5A4228).opacity(0.5), width: 0.09))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 3, name: "Brick Wall", charm: "🌈",
            bgTop: Color(hex: 0xA8CBE8), bgBottom: Color(hex: 0x8FB8DC), light: true,
            particles: [Color(hex: 0xE2673A), Color(hex: 0xCC5327), Color(hex: 0xF4D9C2)],
            tile: { _, s in
                av(
                    shape(s, 0.10)
                        .fill(LinearGradient(colors: [Color(hex: 0xE2673A), Color(hex: 0xCC5327)],
                                             startPoint: .top, endPoint: .bottom))
                        .overlay(
                            Canvas { g, _ in
                                let mortar = Color(hex: 0xF4D9C2)
                                for row in 0..<3 {
                                    let y = s * CGFloat(row + 1) / 3 - s * 0.02
                                    g.fill(Path(CGRect(x: 0, y: y, width: s, height: s * 0.045)), with: .color(mortar))
                                    let xOff = row.isMultiple(of: 2) ? s * 0.33 : s * 0.66
                                    g.fill(Path(CGRect(x: xOff, y: s * CGFloat(row) / 3, width: s * 0.045, height: s / 3)),
                                           with: .color(mortar))
                                }
                            }
                            .clipShape(shape(s, 0.10))
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 4, name: "Leather Stitch", charm: "💜",
            bgTop: Color(hex: 0xD3BDA2), bgBottom: Color(hex: 0xC2AB8E), light: true,
            particles: [Color(hex: 0x9D68D8), Color(hex: 0xFFD977), Color(hex: 0x7A44B8)],
            tile: { c, s in
                let base = Theme.color(for: c).opacity(0.9)
                return av(
                    shape(s, 0.20)
                        .fill(LinearGradient(colors: [base, base.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            shape(s, 0.14)
                                .strokeBorder(style: StrokeStyle(lineWidth: max(1, s * 0.035), dash: [s * 0.09, s * 0.06]))
                                .foregroundStyle(.white.opacity(0.6))
                                .padding(s * 0.09)
                        )
                        .overlay(bevelStroke(s, rf: 0.20, light: .white.opacity(0.3), dark: .black.opacity(0.35), width: 0.08))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 5, name: "Jelly Wobble", charm: "🍬",
            bgTop: Color(hex: 0xFFE9F2), bgBottom: Color(hex: 0xFFD9E8), light: true,
            particles: [Color(hex: 0xFF9EC4), Color(hex: 0xF75F9C), Color(hex: 0xFFFFFF)],
            tile: { c, s in
                let base = brightColor(c)
                return av(
                    shape(s, 0.34)
                        .fill(LinearGradient(colors: [base.opacity(0.8), base.opacity(0.62)], startPoint: .top, endPoint: .bottom))
                        .overlay(
                            Ellipse()
                                .fill(.white.opacity(0.75))
                                .frame(width: s * 0.36, height: s * 0.2)
                                .rotationEffect(.degrees(-18))
                                .offset(x: -s * 0.18, y: -s * 0.26)
                        )
                        .overlay(shape(s, 0.34).strokeBorder(.white.opacity(0.35), lineWidth: max(1, s * 0.04)))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 6, name: "Crystal Glass", charm: "🧊",
            bgTop: Color(hex: 0x0E2740), bgBottom: Color(hex: 0x123A5E), light: false,
            particles: [Color(hex: 0xBEEBFF), Color(hex: 0xFFFFFF), Color(hex: 0x6EB4EB)],
            tile: { c, s in
                let tint = brightColor(c)
                return av(
                    shape(s, 0.17)
                        .fill(LinearGradient(colors: [.white.opacity(0.75), tint.opacity(0.45)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            Capsule()
                                .fill(LinearGradient(colors: [.white.opacity(0.9), .clear], startPoint: .top, endPoint: .bottom))
                                .frame(width: s * 0.2, height: s * 0.5)
                                .rotationEffect(.degrees(20))
                                .offset(x: -s * 0.22, y: -s * 0.12)
                        )
                        .overlay(shape(s, 0.17).strokeBorder(.white.opacity(0.7), lineWidth: max(1, s * 0.05)))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 7, name: "Gold Bullion", charm: "🏆",
            bgTop: Color(hex: 0x2A1F14), bgBottom: Color(hex: 0x1C1408), light: false,
            particles: [Color(hex: 0xFFF3B0), Color(hex: 0xFFD23E), Color(hex: 0xC9920E)],
            tile: { _, s in
                av(
                    shape(s, 0.12)
                        .fill(LinearGradient(colors: [Color(hex: 0xFFF3B0), Color(hex: 0xFFD23E), Color(hex: 0xC9920E), Color(hex: 0xFFDF6B)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(bevelStroke(s, rf: 0.12, light: .white.opacity(0.6), dark: Color(hex: 0x6E4600).opacity(0.6), width: 0.11))
                        .overlay(
                            Text("✦")
                                .font(.system(size: s * 0.2))
                                .foregroundStyle(.white.opacity(0.9))
                                .offset(x: s * 0.24, y: -s * 0.24)
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 8, name: "Marble", charm: "🤍",
            bgTop: Color(hex: 0x434B59), bgBottom: Color(hex: 0x363D49), light: false,
            particles: [Color(hex: 0xF7F5F2), Color(hex: 0xD9D7D4), Color(hex: 0xA0AABE)],
            tile: { _, s in
                av(
                    shape(s, 0.15)
                        .fill(LinearGradient(colors: [Color(hex: 0xF7F5F2), Color(hex: 0xD9D7D4)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            Canvas { g, _ in
                                var vein = Path()
                                vein.move(to: CGPoint(x: s * 0.1, y: s * 0.75))
                                vein.addCurve(to: CGPoint(x: s * 0.9, y: s * 0.2),
                                              control1: CGPoint(x: s * 0.4, y: s * 0.75),
                                              control2: CGPoint(x: s * 0.55, y: s * 0.2))
                                g.stroke(vein, with: .color(Color(hex: 0xA0AABE).opacity(0.5)), lineWidth: s * 0.035)
                                var vein2 = Path()
                                vein2.move(to: CGPoint(x: s * 0.55, y: s * 0.95))
                                vein2.addLine(to: CGPoint(x: s * 0.8, y: s * 0.6))
                                g.stroke(vein2, with: .color(Color(hex: 0xA0AABE).opacity(0.35)), lineWidth: s * 0.025)
                            }
                            .clipShape(shape(s, 0.15))
                        )
                        .overlay(bevelStroke(s, rf: 0.15, light: .white.opacity(0.5), dark: Color(hex: 0x5A5F6E).opacity(0.35), width: 0.07))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 9, name: "Denim Patch", charm: "💙",
            bgTop: Color(hex: 0xCFD8E6), bgBottom: Color(hex: 0xBCC8DA), light: true,
            particles: [Color(hex: 0x3E6396), Color(hex: 0xFFD977), Color(hex: 0x27436B)],
            tile: { _, s in
                av(
                    shape(s, 0.17)
                        .fill(LinearGradient(colors: [Color(hex: 0x3E6396), Color(hex: 0x345584)],
                                             startPoint: .top, endPoint: .bottom))
                        .overlay(
                            Canvas { g, _ in
                                for i in stride(from: -4, through: 12, by: 1) {
                                    var p = Path()
                                    p.move(to: CGPoint(x: CGFloat(i) * s * 0.12, y: 0))
                                    p.addLine(to: CGPoint(x: CGFloat(i) * s * 0.12 + s * 0.5, y: s))
                                    g.stroke(p, with: .color(Color(hex: 0x27436B).opacity(0.5)), lineWidth: s * 0.03)
                                }
                            }
                            .clipShape(shape(s, 0.17))
                        )
                        .overlay(
                            shape(s, 0.12)
                                .strokeBorder(style: StrokeStyle(lineWidth: max(1, s * 0.035), dash: [s * 0.09, s * 0.06]))
                                .foregroundStyle(Color(hex: 0xFFD977).opacity(0.9))
                                .padding(s * 0.08)
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 10, name: "Neon Arcade", charm: "⚡",
            bgTop: Color(hex: 0x0B0614), bgBottom: Color(hex: 0x05020B), light: false,
            particles: [Color(hex: 0xFF2D96), Color(hex: 0x2DE9FF), Color(hex: 0xC3FF2D)],
            tile: { c, s in
                let neon = neonColor(c)
                return av(
                    shape(s, 0.17)
                        .fill(neon.opacity(0.14))
                        .overlay(shape(s, 0.17).strokeBorder(neon, lineWidth: max(1.5, s * 0.06)))
                        .overlay(
                            shape(s, 0.17)
                                .strokeBorder(neon.opacity(0.5), lineWidth: max(1, s * 0.12))
                                .blur(radius: s * 0.08)
                        )
                        .shadow(color: neon.opacity(0.7), radius: s * 0.16)
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 11, name: "Pixel Retro", charm: "👾",
            bgTop: Color(hex: 0x24243E), bgBottom: Color(hex: 0x1A1A30), light: false,
            particles: [Color(hex: 0xFF6B6B), Color(hex: 0x5BC9FF), Color(hex: 0xFFE93B)],
            tile: { c, s in
                let base = brightColor(c)
                let edge = s * 0.14
                return av(
                    Rectangle()
                        .fill(base)
                        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.45)).frame(height: edge) }
                        .overlay(alignment: .leading) { Rectangle().fill(.white.opacity(0.3)).frame(width: edge) }
                        .overlay(alignment: .bottom) { Rectangle().fill(.black.opacity(0.35)).frame(height: edge) }
                        .overlay(alignment: .trailing) { Rectangle().fill(.black.opacity(0.25)).frame(width: edge) }
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 12, name: "Toy Bricks", charm: "🧱",
            bgTop: Color(hex: 0xD94F4F), bgBottom: Color(hex: 0xC23E3E), light: false,
            particles: [Color(hex: 0x4A90E2), Color(hex: 0xFFE93B), Color(hex: 0x6EE77A)],
            tile: { c, s in
                let base = brightColor(c)
                return av(
                    shape(s, 0.08)
                        .fill(LinearGradient(colors: [base, base.opacity(0.75)], startPoint: .top, endPoint: .bottom))
                        .overlay(
                            Circle()
                                .fill(RadialGradient(colors: [.white.opacity(0.5), base],
                                                     center: .init(x: 0.35, y: 0.3), startRadius: 0, endRadius: s * 0.22))
                                .overlay(Circle().strokeBorder(.black.opacity(0.15), lineWidth: max(1, s * 0.02)))
                                .frame(width: s * 0.44, height: s * 0.44)
                                .shadow(color: .black.opacity(0.25), radius: 0, y: s * 0.05)
                                .offset(y: -s * 0.02)
                        )
                        .overlay(alignment: .bottom) {
                            shape(s, 0.08).fill(.black.opacity(0.18)).frame(height: s * 0.12).clipped()
                        }
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 13, name: "Rainbow Pop", charm: "🌈",
            bgTop: Color(hex: 0x2B2440), bgBottom: Color(hex: 0x1E1930), light: false,
            particles: rainbow,
            tile: { c, s in glossTile(brightColor(c), s, rf: 0.22) }
        ))

        // ── Food & Treats ─────────────────────────────────────────────────

        t.append(TileTheme(
            id: 14, name: "Watermelon", charm: "🍉",
            bgTop: Color(hex: 0x559B51), bgBottom: Color(hex: 0x468442), light: false,
            particles: [Color(hex: 0xFF8F8F), Color(hex: 0x7CC46A), Color(hex: 0xFFF6EE)],
            tile: { _, s in
                av(
                    shape(s, 0.17)
                        .fill(bands([
                            (Color(hex: 0xFF8F8F), 0.68),
                            (Color(hex: 0xFFF6EE), 0.14),
                            (Color(hex: 0x7CC46A), 0.18),
                        ]))
                        .overlay(
                            Canvas { g, _ in
                                for (x, y, r) in [(0.28, 0.24, -15.0), (0.62, 0.24, 15.0), (0.45, 0.48, 0.0)] {
                                    var ctx = g
                                    ctx.translateBy(x: s * x, y: s * y)
                                    ctx.rotate(by: .degrees(r))
                                    ctx.fill(Path(ellipseIn: CGRect(x: -s * 0.05, y: -s * 0.085, width: s * 0.1, height: s * 0.17)),
                                             with: .color(Color(hex: 0x5A2314)))
                                }
                            }
                        )
                        .overlay(bevelStroke(s, rf: 0.17, light: .white.opacity(0.4), dark: .black.opacity(0.15), width: 0.06))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 15, name: "Frosted Cake", charm: "🍰",
            bgTop: Color(hex: 0xC29372), bgBottom: Color(hex: 0xB08260), light: false,
            particles: rainbow,
            tile: { c, s in
                let icing = pastelColor(c)
                return av(
                    shape(s, 0.19)
                        .fill(bands([(Color(hex: 0xFDF6F2), 0.5), (icing, 0.5)]))
                        .overlay(
                            Canvas { g, _ in
                                // icing drips rising into the cream half
                                for x in [0.25, 0.55, 0.8] {
                                    g.fill(Path(roundedRect: CGRect(x: s * (x - 0.07), y: s * 0.34,
                                                                    width: s * 0.14, height: s * 0.2),
                                                cornerRadius: s * 0.07),
                                           with: .color(icing))
                                }
                            }
                        )
                        .overlay(dotCanvas(s, spec: Array(sprinkleSpec.prefix(4)), colors: [
                            Color(hex: 0xFF5F6D), Color(hex: 0x5BC9FF), Color(hex: 0xFFB648), Color(hex: 0x6EE77A),
                        ]))
                        .overlay(bevelStroke(s, rf: 0.19, light: .white.opacity(0.6), dark: .black.opacity(0.12), width: 0.06))
                        .clipShape(shape(s, 0.19))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 16, name: "Choc Hearts", charm: "🍫",
            bgTop: Color(hex: 0x54382B), bgBottom: Color(hex: 0x452C20), light: false,
            particles: [Color(hex: 0xF2A7C3), Color(hex: 0xE8C08A), Color(hex: 0xFFFFFF)],
            tile: { c, s in
                let pink = c.rawValue.isMultiple(of: 2)
                let top = pink ? Color(hex: 0xF2A7C3) : Color(hex: 0xE8C08A)
                let bottom = pink ? Color(hex: 0xE37BA4) : Color(hex: 0xCF9D5C)
                let emboss = pink ? Color(hex: 0x8C2850).opacity(0.45) : Color(hex: 0x785014).opacity(0.45)
                return emblemTile(
                    LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing),
                    s, rf: 0.15, glyph: "♥", glyphColor: emboss
                )
            }
        ))

        t.append(TileTheme(
            id: 17, name: "Choc-Chip Cookie", charm: "🍪",
            bgTop: Color(hex: 0xEFE3D0), bgBottom: Color(hex: 0xE2D2B8), light: true,
            particles: [Color(hex: 0xE8B877), Color(hex: 0x6B4A2F), Color(hex: 0xD19A4E)],
            tile: { _, s in
                av(
                    shape(s, 0.21)
                        .fill(LinearGradient(colors: [Color(hex: 0xE8B877), Color(hex: 0xD19A4E)],
                                             startPoint: .top, endPoint: .bottom))
                        .overlay(
                            Canvas { g, _ in
                                for (x, y) in [(0.26, 0.26), (0.65, 0.4), (0.38, 0.68), (0.75, 0.75)] {
                                    g.fill(Path(ellipseIn: CGRect(x: s * (x - 0.07), y: s * (y - 0.07),
                                                                  width: s * 0.14, height: s * 0.14)),
                                           with: .color(Color(hex: 0x6B4A2F)))
                                }
                            }
                        )
                        .overlay(bevelStroke(s, rf: 0.21, light: .white.opacity(0.35), dark: Color(hex: 0x784614).opacity(0.4), width: 0.07))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 18, name: "Honeycomb", charm: "🍯",
            bgTop: Color(hex: 0x86601A), bgBottom: Color(hex: 0x6E4C0C), light: false,
            particles: [Color(hex: 0xFFD75E), Color(hex: 0xF0A92C), Color(hex: 0xE89B1C)],
            tile: { _, s in
                av(
                    ZStack {
                        Hexagon()
                            .fill(LinearGradient(colors: [Color(hex: 0xFFD75E), Color(hex: 0xF0A92C)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                        Hexagon()
                            .fill(LinearGradient(colors: [Color(hex: 0xE89B1C), Color(hex: 0xC97E08)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .padding(s * 0.14)
                    }
                    .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 19, name: "Strawberry Milk", charm: "🍓",
            bgTop: Color(hex: 0xFADFE8), bgBottom: Color(hex: 0xF5CEDC), light: true,
            particles: [Color(hex: 0xFFC2D6), Color(hex: 0xFFFFFF), Color(hex: 0xFF9EBD)],
            tile: { c, s in
                let milk = pastelColor(c)
                return av(
                    shape(s, 0.26)
                        .fill(bands([(.white, 0.3), (milk, 0.7)]))
                        .overlay(shape(s, 0.26).strokeBorder(milk.opacity(0.9), lineWidth: max(1, s * 0.05)))
                        .overlay(bevelStroke(s, rf: 0.26, light: .white.opacity(0.5), dark: .black.opacity(0.1), width: 0.05))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 20, name: "Fairy Bread", charm: "🍞",
            bgTop: Color(hex: 0xA8D8F0), bgBottom: Color(hex: 0x93C9E6), light: true,
            particles: rainbow,
            tile: { _, s in
                av(
                    shape(s, 0.13)
                        .fill(LinearGradient(colors: [Color(hex: 0xFEF2DC), Color(hex: 0xF7E1B8)],
                                             startPoint: .top, endPoint: .bottom))
                        .overlay(shape(s, 0.13).strokeBorder(Color(hex: 0xE0C48E), lineWidth: max(1, s * 0.05)))
                        .overlay(dotCanvas(s, spec: sprinkleSpec, colors: [
                            Color(hex: 0xFF5F6D), Color(hex: 0x5BC9FF), Color(hex: 0x6EE77A),
                            Color(hex: 0xB18CFF), Color(hex: 0xFFB648), Color(hex: 0xFF7AD9),
                        ]))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 21, name: "Ice Cream Scoops", charm: "🍦",
            bgTop: Color(hex: 0xFFD9B8), bgBottom: Color(hex: 0xF7C9A2), light: true,
            particles: [Color(hex: 0xA8E6D8), Color(hex: 0xFFB3C8), Color(hex: 0xFFF0B8)],
            tile: { c, s in
                let scoop = pastelColor(c)
                return av(
                    unevenTile(s, tl: 0.5, tr: 0.5, bl: 0.16, br: 0.16)
                        .fill(bands([(scoop, 0.62), (Color(hex: 0xE8B877), 0.38)]))
                        .overlay(
                            Ellipse()
                                .fill(.white.opacity(0.55))
                                .frame(width: s * 0.3, height: s * 0.14)
                                .rotationEffect(.degrees(-16))
                                .offset(x: -s * 0.16, y: -s * 0.3)
                        )
                        .overlay(
                            unevenTile(s, tl: 0.5, tr: 0.5, bl: 0.16, br: 0.16)
                                .strokeBorder(.black.opacity(0.08), lineWidth: max(1, s * 0.03))
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 22, name: "Lolly Shop", charm: "🍭",
            bgTop: Color(hex: 0xFFEEF7), bgBottom: Color(hex: 0xFCDEEE), light: true,
            particles: [Color(hex: 0xFF5F8D), Color(hex: 0x37B86A), Color(hex: 0x8A5FFF)],
            tile: { c, s in
                let stripe = brightColor(c)
                return av(
                    Circle()
                        .fill(.white)
                        .overlay(
                            Canvas { g, _ in
                                for i in -3...6 {
                                    var ctx = g
                                    ctx.rotate(by: .degrees(45))
                                    ctx.fill(Path(CGRect(x: CGFloat(i) * s * 0.28 - s * 0.07, y: -s, width: s * 0.14, height: s * 3)),
                                             with: .color(stripe))
                                }
                            }
                            .clipShape(Circle())
                        )
                        .overlay(
                            Circle().strokeBorder(.black.opacity(0.06), lineWidth: max(1, s * 0.03))
                        )
                        .overlay(
                            Ellipse()
                                .fill(.white.opacity(0.6))
                                .frame(width: s * 0.34, height: s * 0.16)
                                .rotationEffect(.degrees(-24))
                                .offset(x: -s * 0.18, y: -s * 0.26)
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        // ── Nature & Worlds ───────────────────────────────────────────────

        t.append(TileTheme(
            id: 23, name: "Beach Glass", charm: "🐚",
            bgTop: Color(hex: 0x7EC8E8), bgBottom: Color(hex: 0xF2DDB0), light: true,
            particles: [Color(hex: 0x9FE8DC), Color(hex: 0xA8D4F7), Color(hex: 0xF7D4A8)],
            tile: { c, s in
                let glass: (Color, Color)
                switch c {
                case .mint, .amber: glass = (Color(hex: 0x9FE8DC), Color(hex: 0x5BC4B2))
                case .sky, .violet: glass = (Color(hex: 0xA8D4F7), Color(hex: 0x5F9FDF))
                case .coral, .rose: glass = (Color(hex: 0xF7D4A8), Color(hex: 0xDFA25F))
                }
                return av(
                    unevenTile(s, tl: 0.30, tr: 0.22, bl: 0.20, br: 0.28)
                        .fill(LinearGradient(colors: [glass.0.opacity(0.9), glass.1.opacity(0.9)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            unevenTile(s, tl: 0.30, tr: 0.22, bl: 0.20, br: 0.28)
                                .strokeBorder(.white.opacity(0.5), lineWidth: max(1, s * 0.045))
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 24, name: "Coral Reef", charm: "🪸",
            bgTop: Color(hex: 0x10618A), bgBottom: Color(hex: 0x0B4460), light: false,
            particles: [Color(hex: 0xFF8A5C), Color(hex: 0xFFD25C), Color(hex: 0xFF6B9E)],
            tile: { c, s in
                let coral: (Color, Color)
                switch c {
                case .coral, .amber: coral = (Color(hex: 0xFF8A5C), Color(hex: 0xF25C3A))
                case .mint, .sky: coral = (Color(hex: 0xFFD25C), Color(hex: 0xF2A93A))
                case .violet, .rose: coral = (Color(hex: 0xFF6B9E), Color(hex: 0xE23A78))
                }
                let flip = c.rawValue.isMultiple(of: 2)
                return av(
                    unevenTile(s, tl: flip ? 0.5 : 0.14, tr: flip ? 0.14 : 0.5, bl: flip ? 0.14 : 0.5, br: flip ? 0.5 : 0.14)
                        .fill(LinearGradient(colors: [coral.0, coral.1], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            Ellipse()
                                .fill(.white.opacity(0.4))
                                .frame(width: s * 0.3, height: s * 0.16)
                                .rotationEffect(.degrees(-20))
                                .offset(x: -s * 0.16, y: -s * 0.24)
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 25, name: "Flower Garden", charm: "🌼",
            bgTop: Color(hex: 0x97C773), bgBottom: Color(hex: 0x83B562), light: false,
            particles: [Color(hex: 0xFF9EC4), Color(hex: 0xFFE93B), Color(hex: 0xB18CFF)],
            tile: { c, s in
                let petal = brightColor(c)
                return av(
                    unevenTile(s, tl: 0.5, tr: 0.5, bl: 0.5, br: 0.14)
                        .fill(
                            RadialGradient(colors: [Color(hex: 0xFFE93B), Color(hex: 0xFFE93B), petal, petal],
                                           center: .center, startRadius: 0, endRadius: s * 0.52)
                        )
                        .overlay(
                            unevenTile(s, tl: 0.5, tr: 0.5, bl: 0.5, br: 0.14)
                                .strokeBorder(.white.opacity(0.3), lineWidth: max(1, s * 0.04))
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 26, name: "Rainbow Clouds", charm: "☁️",
            bgTop: Color(hex: 0xB8E0FF), bgBottom: Color(hex: 0xE8D4FF), light: true,
            particles: rainbow,
            tile: { _, s in
                av(
                    shape(s, 0.4)
                        .fill(LinearGradient(colors: [.white, Color(hex: 0xE4ECFF)], startPoint: .top, endPoint: .bottom))
                        .overlay(
                            shape(s, 0.4)
                                .fill(LinearGradient(colors: rainbow.map { $0.opacity(0.22) },
                                                     startPoint: .leading, endPoint: .trailing))
                        )
                        .shadow(color: Color(hex: 0x788CC8).opacity(0.35), radius: s * 0.06, y: s * 0.05)
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 27, name: "Deep Space", charm: "🪐",
            bgTop: Color(hex: 0x2D2560), bgBottom: Color(hex: 0x0D0A24), light: false,
            particles: [Color(hex: 0xFFFFFF), Color(hex: 0xFFE93B), Color(hex: 0x8A7FFF)],
            tile: { _, s in
                av(
                    shape(s, 0.19)
                        .fill(LinearGradient(colors: [Color(hex: 0x5A4FCF), Color(hex: 0x372A8A)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            Canvas { g, _ in
                                let stars: [(CGFloat, CGFloat, CGFloat, Color)] = [
                                    (0.22, 0.22, 0.035, .white),
                                    (0.7, 0.38, 0.022, .white),
                                    (0.42, 0.72, 0.035, Color(hex: 0xFFE93B)),
                                    (0.82, 0.78, 0.02, .white),
                                ]
                                for (x, y, r, color) in stars {
                                    g.fill(Path(ellipseIn: CGRect(x: s * (x - r), y: s * (y - r),
                                                                  width: s * r * 2, height: s * r * 2)),
                                           with: .color(color))
                                }
                            }
                        )
                        .overlay(shape(s, 0.19).strokeBorder(Color(hex: 0x8A7FFF), lineWidth: max(1, s * 0.03)))
                        .shadow(color: Color(hex: 0x6A5FFF).opacity(0.5), radius: s * 0.14)
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 28, name: "Lava Flow", charm: "🌋",
            bgTop: Color(hex: 0x2E1610), bgBottom: Color(hex: 0x1E0D08), light: false,
            particles: [Color(hex: 0xFFE93B), Color(hex: 0xFF7B2D), Color(hex: 0xD43A10)],
            tile: { _, s in
                av(
                    shape(s, 0.14)
                        .fill(LinearGradient(colors: [Color(hex: 0xFF7B2D), Color(hex: 0xD43A10)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            RadialGradient(colors: [Color(hex: 0xFFE93B).opacity(0.9), .clear],
                                           center: .init(x: 0.6, y: 0.7), startRadius: 0, endRadius: s * 0.5)
                                .clipShape(shape(s, 0.14))
                        )
                        .overlay(bevelStroke(s, rf: 0.14, light: .white.opacity(0.2), dark: Color(hex: 0x781400).opacity(0.6), width: 0.08))
                        .shadow(color: Color(hex: 0xFF5F1D).opacity(0.6), radius: s * 0.16)
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 29, name: "Snow & Ice", charm: "❄️",
            bgTop: Color(hex: 0xDFF4FF), bgBottom: Color(hex: 0xB8DCF2), light: true,
            particles: [Color(hex: 0xFFFFFF), Color(hex: 0x8EC8EE), Color(hex: 0xC2E8FF)],
            tile: { _, s in
                emblemTile(
                    LinearGradient(colors: [.white.opacity(0.92), Color(hex: 0xC2E8FF).opacity(0.85)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    s, rf: 0.17, glyph: "❄", glyphColor: Color(hex: 0x8EC8EE), glyphScale: 0.44,
                    border: .white
                )
            }
        ))

        t.append(TileTheme(
            id: 30, name: "Autumn Leaves", charm: "🍁",
            bgTop: Color(hex: 0x7A5430), bgBottom: Color(hex: 0x644226), light: false,
            particles: [Color(hex: 0xFFB02D), Color(hex: 0xE85A3A), Color(hex: 0xFFD75E)],
            tile: { c, s in
                let leaf = warmColor(c)
                return av(
                    unevenTile(s, tl: 0.09, tr: 0.46, bl: 0.46, br: 0.09)
                        .fill(LinearGradient(colors: [leaf, leaf.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            Canvas { g, _ in
                                var vein = Path()
                                vein.move(to: CGPoint(x: s * 0.15, y: s * 0.85))
                                vein.addLine(to: CGPoint(x: s * 0.85, y: s * 0.15))
                                g.stroke(vein, with: .color(.black.opacity(0.2)), lineWidth: max(1, s * 0.035))
                            }
                        )
                        .overlay(
                            unevenTile(s, tl: 0.09, tr: 0.46, bl: 0.46, br: 0.09)
                                .strokeBorder(.white.opacity(0.25), lineWidth: max(1, s * 0.04))
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 31, name: "Cherry Blossom", charm: "🌸",
            bgTop: Color(hex: 0xFFE4EE), bgBottom: Color(hex: 0xFFD0E2), light: true,
            particles: [Color(hex: 0xFFC8DC), Color(hex: 0xFF9DC0), Color(hex: 0xFFFFFF)],
            tile: { _, s in
                av(
                    unevenTile(s, tl: 0.5, tr: 0.5, bl: 0.34, br: 0.34)
                        .fill(LinearGradient(colors: [Color(hex: 0xFFC8DC), Color(hex: 0xFF9DC0)],
                                             startPoint: .top, endPoint: .bottom))
                        .overlay(
                            Circle()
                                .fill(.white)
                                .overlay(Circle().strokeBorder(Color(hex: 0xFFB0CC), lineWidth: max(1, s * 0.035)))
                                .frame(width: s * 0.2, height: s * 0.2)
                        )
                        .overlay(
                            unevenTile(s, tl: 0.5, tr: 0.5, bl: 0.34, br: 0.34)
                                .strokeBorder(.white.opacity(0.55), lineWidth: max(1, s * 0.04))
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 32, name: "Jungle Leaf", charm: "🦜",
            bgTop: Color(hex: 0x235532), bgBottom: Color(hex: 0x183F24), light: false,
            particles: [Color(hex: 0x8ADE5A), Color(hex: 0x4AA832), Color(hex: 0xFFE93B)],
            tile: { _, s in
                av(
                    shape(s, 0.22)
                        .fill(LinearGradient(colors: [Color(hex: 0x8ADE5A), Color(hex: 0x4AA832)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            Canvas { g, _ in
                                var vein = Path()
                                vein.move(to: CGPoint(x: s * 0.5, y: s * 0.12))
                                vein.addLine(to: CGPoint(x: s * 0.5, y: s * 0.88))
                                g.stroke(vein, with: .color(Color(hex: 0x145A0F).opacity(0.45)), lineWidth: max(1, s * 0.04))
                                for (fromY, toX, toY) in [(0.3, 0.24, 0.44), (0.3, 0.76, 0.44), (0.55, 0.28, 0.7), (0.55, 0.72, 0.7)] {
                                    var branch = Path()
                                    branch.move(to: CGPoint(x: s * 0.5, y: s * fromY))
                                    branch.addLine(to: CGPoint(x: s * toX, y: s * toY))
                                    g.stroke(branch, with: .color(Color(hex: 0x145A0F).opacity(0.3)), lineWidth: max(1, s * 0.025))
                                }
                            }
                        )
                        .overlay(bevelStroke(s, rf: 0.22, light: .white.opacity(0.35), dark: Color(hex: 0x14500A).opacity(0.45), width: 0.07))
                        .frame(width: s, height: s)
                )
            }
        ))

        // ── Sparkle & Fantasy ─────────────────────────────────────────────

        t.append(TileTheme(
            id: 33, name: "Unicorn Shimmer", charm: "🦄",
            bgTop: Color(hex: 0xFFD6F2), bgBottom: Color(hex: 0xD9FFF2), light: true,
            particles: rainbow,
            tile: { _, s in
                av(
                    shape(s, 0.26)
                        .fill(LinearGradient(colors: [
                            Color(hex: 0xFF9ECF), Color(hex: 0xFFD48A), Color(hex: 0x8AFFC8),
                            Color(hex: 0x8AC8FF), Color(hex: 0xC89AFF),
                        ], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(shape(s, 0.26).strokeBorder(.white.opacity(0.8), lineWidth: max(1, s * 0.05)))
                        .overlay(
                            Text("✦")
                                .font(.system(size: s * 0.24))
                                .foregroundStyle(.white)
                                .offset(x: s * 0.24, y: -s * 0.26)
                        )
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 34, name: "Princess Gems", charm: "💎",
            bgTop: Color(hex: 0x321952), bgBottom: Color(hex: 0x220F3C), light: false,
            particles: [Color(hex: 0xFF6EC4), Color(hex: 0x6EC4FF), Color(hex: 0x8AFF9E)],
            tile: { c, s in
                let gem: (Color, Color)
                switch c {
                case .coral, .rose: gem = (Color(hex: 0xFF6EC4), Color(hex: 0xD43A9A))
                case .sky, .violet: gem = (Color(hex: 0x6EC4FF), Color(hex: 0x3A7AD4))
                case .mint, .amber: gem = (Color(hex: 0x8AFF9E), Color(hex: 0x2FAE52))
                }
                return av(
                    ZStack {
                        GemShape()
                            .fill(LinearGradient(colors: [gem.0, gem.1], startPoint: .topLeading, endPoint: .bottomTrailing))
                        GemShape()
                            .fill(.white.opacity(0.35))
                            .padding(s * 0.16)
                        GemShape()
                            .stroke(.white.opacity(0.5), lineWidth: max(1, s * 0.03))
                    }
                    .shadow(color: gem.0.opacity(0.5), radius: s * 0.1)
                    .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 35, name: "Dino Scales", charm: "🦕",
            bgTop: Color(hex: 0x86A050), bgBottom: Color(hex: 0x70883E), light: false,
            particles: [Color(hex: 0x8ADE5A), Color(hex: 0x4A7A2E), Color(hex: 0xFFE93B)],
            tile: { _, s in
                av(
                    shape(s, 0.19)
                        .fill(LinearGradient(colors: [Color(hex: 0x6AA040), Color(hex: 0x568430)],
                                             startPoint: .top, endPoint: .bottom))
                        .overlay(
                            Canvas { g, _ in
                                for x in [0.0, 0.5, 1.0] {
                                    g.fill(Path(ellipseIn: CGRect(x: s * (x - 0.28), y: s * 0.72,
                                                                  width: s * 0.56, height: s * 0.56)),
                                           with: .color(Color(hex: 0x4A7A2E)))
                                }
                            }
                            .clipShape(shape(s, 0.19))
                        )
                        .overlay(bevelStroke(s, rf: 0.19, light: .white.opacity(0.25), dark: .black.opacity(0.25), width: 0.06))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 36, name: "Royal Crown", charm: "👑",
            bgTop: Color(hex: 0x452167), bgBottom: Color(hex: 0x331650), light: false,
            particles: [Color(hex: 0xFFD75E), Color(hex: 0xB884E8), Color(hex: 0xFFFFFF)],
            tile: { _, s in
                emblemTile(
                    LinearGradient(colors: [Color(hex: 0xB884E8), Color(hex: 0x8A4FC4)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    s, rf: 0.15, glyph: "♛", glyphColor: Color(hex: 0xFFD75E), glyphScale: 0.42,
                    border: Color(hex: 0xFFD75E)
                )
            }
        ))

        t.append(TileTheme(
            id: 37, name: "Glow Orbs", charm: "🔮",
            bgTop: Color(hex: 0x121C26), bgBottom: Color(hex: 0x0B131B), light: false,
            particles: [Color(hex: 0x3EE8A0), Color(hex: 0xFF9A3E), Color(hex: 0x9A5FFF)],
            tile: { c, s in
                let glow: (Color, Color)
                switch c {
                case .mint, .sky: glow = (Color(hex: 0xB8FFE4), Color(hex: 0x3EE8A0))
                case .coral, .amber: glow = (Color(hex: 0xFFD8B8), Color(hex: 0xFF9A3E))
                case .violet, .rose: glow = (Color(hex: 0xD8C2FF), Color(hex: 0x9A5FFF))
                }
                return av(
                    shape(s, 0.3)
                        .fill(RadialGradient(colors: [glow.0, glow.1],
                                             center: .init(x: 0.5, y: 0.4), startRadius: 0, endRadius: s * 0.62))
                        .shadow(color: glow.1.opacity(0.8), radius: s * 0.2)
                        .frame(width: s, height: s)
                )
            }
        ))

        // ── Cute Critters ─────────────────────────────────────────────────

        t.append(TileTheme(
            id: 38, name: "Mermaid Scales", charm: "🧜‍♀️",
            bgTop: Color(hex: 0x0D5A6E), bgBottom: Color(hex: 0x123A7A), light: false,
            particles: [Color(hex: 0x9FF0E0), Color(hex: 0x7AD8F0), Color(hex: 0xB89AF0)],
            tile: { _, s in
                av(
                    shape(s, 0.19)
                        .fill(LinearGradient(colors: [Color(hex: 0x4AB8C8), Color(hex: 0x7A5FD0)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(
                            Canvas { g, _ in
                                let rows: [(CGFloat, Color, [CGFloat])] = [
                                    (0.12, Color(hex: 0x9FF0E0), [0.25, 0.75]),
                                    (0.46, Color(hex: 0x7AD8F0), [0.0, 0.5, 1.0]),
                                    (0.80, Color(hex: 0xB89AF0), [0.25, 0.75]),
                                ]
                                for (y, color, xs) in rows {
                                    for x in xs {
                                        g.fill(Path(ellipseIn: CGRect(x: s * (x - 0.19), y: s * (y - 0.14),
                                                                      width: s * 0.38, height: s * 0.34)),
                                               with: .color(color))
                                    }
                                }
                            }
                            .clipShape(shape(s, 0.19))
                        )
                        .overlay(shape(s, 0.19).strokeBorder(.white.opacity(0.45), lineWidth: max(1, s * 0.04)))
                        .frame(width: s, height: s)
                )
            }
        ))

        t.append(TileTheme(
            id: 39, name: "Bunny Rabbit", charm: "🐰",
            bgTop: Color(hex: 0xAEDCA6), bgBottom: Color(hex: 0x9CCE93), light: true,
            particles: [Color(hex: 0xFFFDFB), Color(hex: 0xFFC2D6), Color(hex: 0xFF8FB0)],
            tile: { _, s in critterTile(.bunny, s) }
        ))

        t.append(TileTheme(
            id: 40, name: "Kitty Cat", charm: "🐱",
            bgTop: Color(hex: 0xF2D2AC), bgBottom: Color(hex: 0xE8C299), light: true,
            particles: [Color(hex: 0xFFB35E), Color(hex: 0xE07F22), Color(hex: 0xFFFFFF)],
            tile: { _, s in critterTile(.kitty, s) }
        ))

        t.append(TileTheme(
            id: 41, name: "Puppy Dog", charm: "🐶",
            bgTop: Color(hex: 0xBEDCF0), bgBottom: Color(hex: 0xA9CDe6), light: true,
            particles: [Color(hex: 0xE8B877), Color(hex: 0x96602A), Color(hex: 0xFF8FA8)],
            tile: { _, s in critterTile(.puppy, s) }
        ))

        return t
    }()
}
