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
