import SwiftUI

enum Theme {
    static let background = Color(red: 0.07, green: 0.08, blue: 0.14)
    static let boardWell = Color.white.opacity(0.07)
    static let boardSurface = Color.white.opacity(0.03)

    static func color(for block: BlockColor) -> Color {
        switch block {
        case .coral: return Color(red: 1.00, green: 0.42, blue: 0.42)
        case .amber: return Color(red: 1.00, green: 0.70, blue: 0.25)
        case .mint: return Color(red: 0.24, green: 0.86, blue: 0.59)
        case .sky: return Color(red: 0.31, green: 0.76, blue: 0.97)
        case .violet: return Color(red: 0.61, green: 0.48, blue: 1.00)
        case .rose: return Color(red: 1.00, green: 0.48, blue: 0.67)
        }
    }
}

/// A single glossy block. Used on the board, in the tray, and in the drag preview.
struct BlockCell: View {
    let color: BlockColor
    let size: CGFloat

    var body: some View {
        let base = Theme.color(for: color)
        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [base.opacity(1.0), base.opacity(0.72)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .strokeBorder(.white.opacity(0.28), lineWidth: max(1, size * 0.05))
                    .blendMode(.plusLighter)
            )
            .frame(width: size, height: size)
    }
}

/// A bomb on the board: a dark cell showing its move countdown. The closer the
/// fuse gets to zero, the harder it pulses and the brighter its red halo burns —
/// ramping from a calm dark tile to a frantic throb. Clear its row or column to
/// defuse it.
struct BombCell: View {
    let countdown: Int
    let size: CGFloat

    /// 0 while safe, ramping to 1 over the last seven moves of the fuse.
    private var urgency: CGFloat {
        max(0, min(1, CGFloat(7 - countdown) / 7))
    }

    var body: some View {
        TimelineView(.animation(paused: urgency == 0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            // Pulse faster as the fuse burns down.
            let speed = 2.5 + 11 * Double(urgency)
            let pulse = urgency == 0 ? 0 : (0.5 + 0.5 * sin(t * speed))
            cell(pulse: CGFloat(pulse))
        }
    }

    private func cell(pulse: CGFloat) -> some View {
        let coral = Theme.color(for: .coral)
        let glow = urgency * pulse
        // Red glaze that brightens with the pulse once the fuse is short.
        let tint = urgency * (0.18 + 0.55 * pulse)
        // The number flips coral for the final three moves.
        let critical = countdown <= 3

        return RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(red: 0.20, green: 0.06, blue: 0.09),
                             Color(red: 0.10, green: 0.03, blue: 0.05)],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(coral)
                    .opacity(Double(tint))
            )
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .strokeBorder(
                        coral.opacity(Double(0.35 + 0.65 * urgency)),
                        lineWidth: max(1, size * (0.06 + 0.05 * glow))
                    )
            )
            .overlay(
                Text("\(max(countdown, 0))")
                    .font(.system(size: size * 0.5, weight: .black, design: .rounded))
                    .foregroundStyle(critical ? coral : .white)
            )
            .overlay(alignment: .topTrailing) {
                Image(systemName: "flame.fill")
                    .font(.system(size: size * (0.26 + 0.06 * glow)))
                    .foregroundStyle(Theme.color(for: .amber))
                    .padding(size * 0.08)
            }
            .frame(width: size, height: size)
            .scaleEffect(1 + 0.07 * glow)
            .shadow(color: coral.opacity(Double(0.9 * glow)), radius: size * (0.1 + 0.6 * glow))
    }
}

/// A one-shot explosion: a white-hot core, an expanding shockwave ring, and a
/// ring of sparks flung outward. Self-animates on appear and is meant to be
/// dropped over the cell a bomb just cleared.
struct BombBlast: View {
    let size: CGFloat
    @State private var t: CGFloat = 0

    var body: some View {
        let amber = Theme.color(for: .amber)
        let coral = Theme.color(for: .coral)
        let core = size * (0.3 + 2.1 * t)
        let ring = size * (0.4 + 3.0 * t)

        ZStack {
            // Expanding shockwave.
            Circle()
                .strokeBorder(Color.white.opacity(Double(0.9 * (1 - t))),
                              lineWidth: max(1.5, size * 0.16 * (1 - t)))
                .frame(width: ring, height: ring)

            // White-hot core fading through amber to coral.
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.white, amber, coral.opacity(0)],
                        center: .center, startRadius: 0, endRadius: max(1, core / 2)
                    )
                )
                .frame(width: core, height: core)
                .opacity(Double(1 - t * t))

            // Sparks thrown outward.
            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) / 8 * 2 * .pi
                let reach = size * (0.2 + 2.0 * t)
                Circle()
                    .fill(i.isMultiple(of: 2) ? amber : coral)
                    .frame(width: size * 0.2, height: size * 0.2)
                    .offset(x: CGFloat(cos(angle)) * reach,
                            y: CGFloat(sin(angle)) * reach)
                    .opacity(Double(1 - t))
            }
        }
        .compositingGroup()
        .blendMode(.screen)
        .onAppear {
            withAnimation(.easeOut(duration: 0.55)) { t = 1 }
        }
    }
}

/// Renders a whole piece at a given cell size, with a small gap between blocks.
struct PieceView: View {
    let piece: Piece
    let cellSize: CGFloat
    var gapOverride: CGFloat? = nil

    private var gap: CGFloat { gapOverride ?? max(1, cellSize * 0.08) }
    private var pitch: CGFloat { cellSize + gap }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(piece.cells.enumerated()), id: \.offset) { _, cell in
                BlockCell(color: piece.color, size: cellSize)
                    .offset(
                        x: CGFloat(cell.c) * pitch,
                        y: CGFloat(cell.r) * pitch
                    )
            }
        }
        .frame(
            width: CGFloat(piece.cols) * pitch - gap,
            height: CGFloat(piece.rows) * pitch - gap,
            alignment: .topLeading
        )
    }
}
