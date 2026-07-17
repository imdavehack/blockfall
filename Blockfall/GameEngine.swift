import Foundation

// MARK: - Grid geometry

struct GridPoint: Hashable, Codable {
    var r: Int
    var c: Int
}

// MARK: - Block palette (semantic names; actual colours live in Theme)

enum BlockColor: Int, CaseIterable, Codable {
    case coral
    case amber
    case mint
    case sky
    case violet
    case rose
}

// MARK: - Piece

struct Piece: Identifiable, Equatable, Codable {
    let id: UUID
    let cells: [GridPoint] // normalised offsets from the piece's top-left corner
    let color: BlockColor

    var rows: Int { (cells.map(\.r).max() ?? 0) + 1 }
    var cols: Int { (cells.map(\.c).max() ?? 0) + 1 }
    var blockCount: Int { cells.count }
}

// MARK: - Shape catalogue

enum ShapeCatalog {
    struct Entry {
        let cells: [GridPoint]
        let weight: Int
    }

    private static func p(_ r: Int, _ c: Int) -> GridPoint { GridPoint(r: r, c: c) }

    static let entries: [Entry] = {
        var list: [Entry] = []

        // Single block
        list.append(Entry(cells: [p(0, 0)], weight: 2))

        // Straight bars, horizontal and vertical, lengths 2-5
        let barWeights = [2: 3, 3: 3, 4: 2, 5: 1]
        for (len, weight) in barWeights {
            list.append(Entry(cells: (0..<len).map { p(0, $0) }, weight: weight))
            list.append(Entry(cells: (0..<len).map { p($0, 0) }, weight: weight))
        }

        // Squares
        list.append(Entry(cells: [p(0, 0), p(0, 1), p(1, 0), p(1, 1)], weight: 3))
        list.append(Entry(cells: (0..<3).flatMap { r in (0..<3).map { p(r, $0) } }, weight: 1))

        // 2x3 / 3x2 rectangles
        list.append(Entry(cells: (0..<2).flatMap { r in (0..<3).map { p(r, $0) } }, weight: 2))
        list.append(Entry(cells: (0..<3).flatMap { r in (0..<2).map { p(r, $0) } }, weight: 2))

        // Corner trominoes, all four orientations
        list.append(Entry(cells: [p(0, 0), p(0, 1), p(1, 0)], weight: 2))
        list.append(Entry(cells: [p(0, 0), p(0, 1), p(1, 1)], weight: 2))
        list.append(Entry(cells: [p(0, 0), p(1, 0), p(1, 1)], weight: 2))
        list.append(Entry(cells: [p(0, 1), p(1, 0), p(1, 1)], weight: 2))

        // Large 3x3 corners (5 blocks), all four orientations
        list.append(Entry(cells: [p(0, 0), p(1, 0), p(2, 0), p(2, 1), p(2, 2)], weight: 1))
        list.append(Entry(cells: [p(0, 0), p(0, 1), p(0, 2), p(1, 0), p(2, 0)], weight: 1))
        list.append(Entry(cells: [p(0, 0), p(0, 1), p(0, 2), p(1, 2), p(2, 2)], weight: 1))
        list.append(Entry(cells: [p(0, 2), p(1, 2), p(2, 0), p(2, 1), p(2, 2)], weight: 1))

        // T tetrominoes, all four orientations
        list.append(Entry(cells: [p(0, 0), p(0, 1), p(0, 2), p(1, 1)], weight: 1))
        list.append(Entry(cells: [p(1, 0), p(1, 1), p(1, 2), p(0, 1)], weight: 1))
        list.append(Entry(cells: [p(0, 0), p(1, 0), p(2, 0), p(1, 1)], weight: 1))
        list.append(Entry(cells: [p(0, 1), p(1, 1), p(2, 1), p(1, 0)], weight: 1))

        // S / Z tetrominoes, horizontal only
        list.append(Entry(cells: [p(0, 1), p(0, 2), p(1, 0), p(1, 1)], weight: 1))
        list.append(Entry(cells: [p(0, 0), p(0, 1), p(1, 1), p(1, 2)], weight: 1))

        return list
    }()

    private static let totalWeight = entries.reduce(0) { $0 + $1.weight }

    static func randomPiece(using rng: inout some RandomNumberGenerator) -> Piece {
        var roll = Int.random(in: 0..<totalWeight, using: &rng)
        var chosen = entries[0]
        for entry in entries {
            roll -= entry.weight
            if roll < 0 {
                chosen = entry
                break
            }
        }
        let color = BlockColor.allCases.randomElement(using: &rng) ?? .sky
        return Piece(id: UUID(), cells: chosen.cells, color: color)
    }
}

// MARK: - Board

struct PlacementResult {
    let clearedCells: Set<GridPoint>
    let clearedLineCount: Int
}

struct Board: Codable, Equatable {
    static let size = 8

    private(set) var cells: [BlockColor?]

    init() {
        cells = Array(repeating: nil, count: Self.size * Self.size)
    }

    var isEmpty: Bool { cells.allSatisfy { $0 == nil } }

    static func contains(_ point: GridPoint) -> Bool {
        point.r >= 0 && point.r < size && point.c >= 0 && point.c < size
    }

    subscript(_ point: GridPoint) -> BlockColor? {
        get { cells[point.r * Self.size + point.c] }
        set { cells[point.r * Self.size + point.c] = newValue }
    }

    func canPlace(_ piece: Piece, at origin: GridPoint) -> Bool {
        for offset in piece.cells {
            let target = GridPoint(r: origin.r + offset.r, c: origin.c + offset.c)
            guard Self.contains(target), self[target] == nil else { return false }
        }
        return true
    }

    func hasAnyPlacement(for piece: Piece) -> Bool {
        for r in 0...(Self.size - piece.rows) {
            for c in 0...(Self.size - piece.cols) {
                if canPlace(piece, at: GridPoint(r: r, c: c)) { return true }
            }
        }
        return false
    }

    /// Rows and columns that would complete if the piece were placed at origin.
    /// Assumes the placement is valid.
    func linesCompleted(byPlacing piece: Piece, at origin: GridPoint) -> (rows: Set<Int>, cols: Set<Int>) {
        var trial = self
        for offset in piece.cells {
            trial[GridPoint(r: origin.r + offset.r, c: origin.c + offset.c)] = piece.color
        }
        return trial.fullLines()
    }

    private func fullLines() -> (rows: Set<Int>, cols: Set<Int>) {
        var rows = Set<Int>()
        var cols = Set<Int>()
        for i in 0..<Self.size {
            if (0..<Self.size).allSatisfy({ self[GridPoint(r: i, c: $0)] != nil }) { rows.insert(i) }
            if (0..<Self.size).allSatisfy({ self[GridPoint(r: $0, c: i)] != nil }) { cols.insert(i) }
        }
        return (rows, cols)
    }

    @discardableResult
    mutating func place(_ piece: Piece, at origin: GridPoint) -> PlacementResult {
        for offset in piece.cells {
            self[GridPoint(r: origin.r + offset.r, c: origin.c + offset.c)] = piece.color
        }
        let (rows, cols) = fullLines()
        var cleared = Set<GridPoint>()
        for r in rows {
            for c in 0..<Self.size { cleared.insert(GridPoint(r: r, c: c)) }
        }
        for c in cols {
            for r in 0..<Self.size { cleared.insert(GridPoint(r: r, c: c)) }
        }
        for point in cleared {
            self[point] = nil
        }
        return PlacementResult(clearedCells: cleared, clearedLineCount: rows.count + cols.count)
    }
}

// MARK: - Scoring

enum Scoring {
    /// Everything is scaled up so the numbers feel big and roll fast.
    static let scale = 25
    /// Flat bonus for sweeping the board completely empty.
    static let boardClearBonus = 5_000

    /// `scale` points per block placed, plus an escalating bonus for
    /// simultaneous line clears (250/750/1500/2500...), multiplied by the
    /// current clear streak.
    static func points(blocksPlaced: Int, linesCleared: Int, streak: Int) -> Int {
        guard linesCleared > 0 else { return scale * blocksPlaced }
        let lineBonus = 10 * scale * linesCleared * (linesCleared + 1) / 2
        return scale * blocksPlaced + lineBonus * max(1, streak)
    }
}
