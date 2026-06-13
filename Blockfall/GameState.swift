import SwiftUI
import Observation

@Observable
@MainActor
final class GameState {
    private(set) var board = Board()
    private(set) var tray: [Piece?] = [nil, nil, nil]
    private(set) var score = 0
    private(set) var best: Int
    private(set) var streak = 0
    private(set) var isGameOver = false
    private(set) var isNewBest = false

    // Transient state used by the view for animation.
    private(set) var clearFlash: Set<GridPoint> = []
    private(set) var scorePop: ScorePop?

    struct ScorePop: Identifiable, Equatable {
        let id: UUID
        let points: Int
        let lines: Int
    }

    private var rng = SystemRandomNumberGenerator()
    private var flashTask: Task<Void, Never>?

    private static let bestKey = "blockfall.best"
    private static let snapshotKey = "blockfall.snapshot"

    init() {
        best = UserDefaults.standard.integer(forKey: Self.bestKey)
        if !restore() {
            newGame()
        }
    }

    func newGame() {
        flashTask?.cancel()
        board = Board()
        tray = []
        score = 0
        streak = 0
        isGameOver = false
        isNewBest = false
        clearFlash = []
        scorePop = nil
        refillTray()
        save()
    }

    func canPlace(trayIndex: Int, at origin: GridPoint) -> Bool {
        guard let piece = tray[trayIndex] else { return false }
        return board.canPlace(piece, at: origin)
    }

    func pieceFitsSomewhere(_ piece: Piece) -> Bool {
        board.hasAnyPlacement(for: piece)
    }

    @discardableResult
    func place(trayIndex: Int, at origin: GridPoint) -> Bool {
        guard !isGameOver,
              let piece = tray[trayIndex],
              board.canPlace(piece, at: origin) else { return false }

        let result = board.place(piece, at: origin)
        tray[trayIndex] = nil

        streak = result.clearedLineCount > 0 ? streak + 1 : 0
        let gained = Scoring.points(
            blocksPlaced: piece.blockCount,
            linesCleared: result.clearedLineCount,
            streak: streak
        )
        score += gained
        if score > best {
            best = score
            isNewBest = true
            UserDefaults.standard.set(best, forKey: Self.bestKey)
        }

        if result.clearedLineCount > 0 {
            Haptics.clear()
            scorePop = ScorePop(id: UUID(), points: gained, lines: result.clearedLineCount)
            flashCleared(result.clearedCells)
        } else {
            Haptics.place()
        }

        if tray.allSatisfy({ $0 == nil }) {
            refillTray()
        }
        checkGameOver()
        save()
        return true
    }

    private func flashCleared(_ cells: Set<GridPoint>) {
        clearFlash = cells
        flashTask?.cancel()
        flashTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) {
                self.clearFlash = []
            }
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self.scorePop = nil
            }
        }
    }

    private func refillTray() {
        tray = (0..<3).map { _ in ShapeCatalog.randomPiece(using: &rng) }
    }

    private func checkGameOver() {
        let remaining = tray.compactMap { $0 }
        guard !remaining.isEmpty else { return }
        if remaining.allSatisfy({ !board.hasAnyPlacement(for: $0) }) {
            isGameOver = true
            Haptics.gameOver()
            UserDefaults.standard.removeObject(forKey: Self.snapshotKey)
        }
    }

    // MARK: - Persistence

    private struct Snapshot: Codable {
        var board: Board
        var tray: [Piece?]
        var score: Int
        var streak: Int
    }

    private func save() {
        guard !isGameOver else { return }
        let snapshot = Snapshot(board: board, tray: tray, score: score, streak: streak)
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: Self.snapshotKey)
        }
    }

    private func restore() -> Bool {
        guard let data = UserDefaults.standard.data(forKey: Self.snapshotKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
              snapshot.tray.count == 3,
              snapshot.board.cells.count == Board.size * Board.size else { return false }
        board = snapshot.board
        tray = snapshot.tray
        score = snapshot.score
        streak = snapshot.streak
        checkGameOver()
        return true
    }
}
