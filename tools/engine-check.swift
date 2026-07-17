// Standalone sanity check for the game engine. Not part of the app target.
// Run: swiftc Blockfall/GameEngine.swift tools/engine-check.swift -o /tmp/engine-check && /tmp/engine-check
import Foundation

var failures = 0
func check(_ condition: Bool, _ label: String) {
    if condition {
        print("PASS \(label)")
    } else {
        failures += 1
        print("FAIL \(label)")
    }
}

func piece(_ cells: [(Int, Int)]) -> Piece {
    Piece(id: UUID(), cells: cells.map { GridPoint(r: $0.0, c: $0.1) }, color: .sky)
}

// Placement bounds and overlap
var board = Board()
let bar5 = piece([(0, 0), (0, 1), (0, 2), (0, 3), (0, 4)])
check(board.canPlace(bar5, at: GridPoint(r: 0, c: 0)), "5-bar fits at origin")
check(!board.canPlace(bar5, at: GridPoint(r: 0, c: 4)), "5-bar rejected when overflowing right edge")
board.place(bar5, at: GridPoint(r: 0, c: 0))
check(!board.canPlace(piece([(0, 0)]), at: GridPoint(r: 0, c: 2)), "single block rejected on occupied cell")

// Completing a row clears it
let bar3 = piece([(0, 0), (0, 1), (0, 2)])
let result = board.place(bar3, at: GridPoint(r: 0, c: 5))
check(result.clearedLineCount == 1, "completing row 0 clears one line")
check(result.clearedCells.count == 8, "row clear removes 8 cells")
check(board.cells.allSatisfy { $0 == nil }, "board empty after row clear")

// Simultaneous row + column clear
board = Board()
for c in 1..<8 { board.place(piece([(0, 0)]), at: GridPoint(r: 3, c: c)) }
for r in 0..<8 where r != 3 { board.place(piece([(0, 0)]), at: GridPoint(r: r, c: 0)) }
let cross = board.place(piece([(0, 0)]), at: GridPoint(r: 3, c: 0))
check(cross.clearedLineCount == 2, "corner block completes row and column at once")
check(cross.clearedCells.count == 15, "cross clear removes 15 distinct cells")
check(board.cells.allSatisfy { $0 == nil }, "board empty after cross clear")

// hasAnyPlacement (fill via direct writes; place() would trigger clears)
board = Board()
for r in 0..<8 {
    for c in 0..<8 where !(r == 7 && c == 7) {
        board[GridPoint(r: r, c: c)] = .coral
    }
}
check(board.hasAnyPlacement(for: piece([(0, 0)])), "single block fits in last gap")
check(!board.hasAnyPlacement(for: piece([(0, 0), (0, 1)])), "domino cannot fit in single gap")

// Scoring (all values ×25 scale)
check(Scoring.points(blocksPlaced: 4, linesCleared: 0, streak: 0) == 100, "no clear scores scaled block count")
check(Scoring.points(blocksPlaced: 3, linesCleared: 1, streak: 1) == 325, "single clear adds 250")
check(Scoring.points(blocksPlaced: 5, linesCleared: 2, streak: 1) == 875, "double clear adds 750")
check(Scoring.points(blocksPlaced: 3, linesCleared: 1, streak: 3) == 825, "streak multiplies line bonus")

// Shape catalogue integrity: normalised, within 5x5, no duplicate cells
for (i, entry) in ShapeCatalog.entries.enumerated() {
    let cells = entry.cells
    let normalised = cells.contains { $0.r == 0 } && cells.contains { $0.c == 0 }
    let inBounds = cells.allSatisfy { $0.r >= 0 && $0.r < 5 && $0.c >= 0 && $0.c < 5 }
    let unique = Set(cells).count == cells.count
    if !(normalised && inBounds && unique) {
        failures += 1
        print("FAIL shape \(i) integrity")
    }
}
print("shape catalogue: \(ShapeCatalog.entries.count) shapes checked")

// Weighted random draw across many rolls always yields valid pieces
var rng = SystemRandomNumberGenerator()
for _ in 0..<2000 {
    let p = ShapeCatalog.randomPiece(using: &rng)
    if p.cells.isEmpty || p.rows > 5 || p.cols > 5 {
        failures += 1
        print("FAIL random piece out of spec")
        break
    }
}
print("random draw: 2000 pieces ok")

if failures > 0 {
    print("\(failures) FAILURES")
    exit(1)
}
print("ALL CHECKS PASSED")
