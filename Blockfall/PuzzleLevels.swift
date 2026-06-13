import Foundation

// MARK: - Puzzle levels

/// A hand-authored puzzle: a pre-stacked board plus a goal (clear N lines)
/// within a move budget. Pieces are dealt from a fixed seed so a level plays
/// identically every attempt — it's a solvable puzzle, not a luck run.
struct PuzzleLevel: Identifiable {
    let id: Int
    let name: String
    let rows: [String]      // 8 strings of 8 chars; any non '.'/' ' is a filled cell
    let targetLines: Int    // rows + columns to clear to win
    let moveLimit: Int      // pieces you may place
    let seed: UInt64

    func makeBoard() -> Board { Board(pattern: rows) }
}

enum PuzzleLevels {
    static let all: [PuzzleLevel] = [
        PuzzleLevel(
            id: 1, name: "Warm Up",
            rows: [
                "........",
                "........",
                "........",
                "........",
                "........",
                "........",
                "........",
                "XXXXXXX.",
            ],
            targetLines: 1, moveLimit: 4, seed: 1001
        ),
        PuzzleLevel(
            id: 2, name: "Double Up",
            rows: [
                "........",
                "........",
                "........",
                "........",
                "........",
                "........",
                "XXXXXX..",
                "XXXXXX..",
            ],
            targetLines: 2, moveLimit: 6, seed: 2002
        ),
        PuzzleLevel(
            id: 3, name: "Corner Pocket",
            rows: [
                "X.......",
                "X.......",
                "X.......",
                "X.......",
                "X.......",
                "X.......",
                "X.....XX",
                "XXXXXX..",
            ],
            targetLines: 2, moveLimit: 7, seed: 3003
        ),
        PuzzleLevel(
            id: 4, name: "Cross Fire",
            rows: [
                "...XX...",
                "...XX...",
                "........",
                "XX....XX",
                "XX....XX",
                "........",
                "XXXXXX..",
                "XXXXXX..",
            ],
            targetLines: 3, moveLimit: 9, seed: 4004
        ),
        PuzzleLevel(
            id: 5, name: "Tight Squeeze",
            rows: [
                "XXX..XXX",
                "XXX..XXX",
                "........",
                "X......X",
                "X......X",
                "........",
                "XXXXXXX.",
                "XXXXXXX.",
            ],
            targetLines: 4, moveLimit: 11, seed: 5005
        ),
        PuzzleLevel(
            id: 6, name: "Gauntlet",
            rows: [
                "XX.XX.XX",
                "XX.XX.XX",
                "........",
                "XXXX..XX",
                "XXXX..XX",
                "........",
                "X.XXXXX.",
                "XXXXXX.X",
            ],
            targetLines: 5, moveLimit: 13, seed: 6006
        ),
    ]

    static func level(at index: Int) -> PuzzleLevel {
        all[min(max(index, 0), all.count - 1)]
    }
}

// MARK: - Board from a text pattern

extension Board {
    init(pattern: [String]) {
        self.init()
        for (r, line) in pattern.enumerated() where r < Self.size {
            for (c, char) in line.enumerated() where c < Self.size {
                guard char != "." && char != " " else { continue }
                let color = BlockColor.allCases[(r + c) % BlockColor.allCases.count]
                self[GridPoint(r: r, c: c)] = color
            }
        }
    }
}
