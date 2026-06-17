import SwiftUI
import Observation

@Observable
@MainActor
final class GameState {
    let playerID: UUID
    /// A throwaway game (a tournament round): never restores or writes to storage,
    /// so it can't disturb the player's solo saves, bests, or last-played mode.
    let isEphemeral: Bool
    /// Overrides the mode's clock with a tournament-configured round time (Time Attack only).
    private let customTimeLimit: Int?
    private(set) var mode: GameMode = .classic
    private(set) var board = Board()
    private(set) var tray: [Piece?] = [nil, nil, nil]
    private(set) var score = 0
    private(set) var best: Int
    private(set) var streak = 0
    private(set) var isGameOver = false
    private(set) var isNewBest = false

    /// Seconds left on the clock. Meaningful only when `mode.timeLimit != nil`.
    private(set) var timeRemaining = 0
    /// Consecutive days the daily challenge has been played.
    private(set) var dailyStreak = 0

    // Puzzle mode
    private(set) var puzzleLevelIndex = 0
    private(set) var puzzleMovesUsed = 0
    private(set) var puzzleLinesCleared = 0
    private(set) var puzzleWon = false

    // Bomb Blitz: a countdown per bomb cell, ticking down each placement.
    private(set) var bombs: [GridPoint: Int] = [:]
    private var bombMoveCount = 0

    private static let bombColor: BlockColor = .coral
    private static let bombCountdown = 12
    private static let bombStartCount = 2
    private static let bombSpawnEvery = 6
    private static let bombMaxActive = 6

    var lowestBombCountdown: Int? { bombs.values.min() }

    /// Set when a fuse hits zero; drives the "Boom!" game-over title.
    private(set) var bombDetonated = false
    /// A one-shot explosion the view renders over the cells that just blew.
    private(set) var blast: Blast?

    struct Blast: Identifiable, Equatable {
        let id: UUID
        let cells: Set<GridPoint>
    }

    // Transient state used by the view for animation.
    private(set) var clearFlash: Set<GridPoint> = []
    private(set) var scorePop: ScorePop?

    struct ScorePop: Identifiable, Equatable {
        let id: UUID
        let points: Int
        let lines: Int
    }

    var currentPuzzleLevel: PuzzleLevel { PuzzleLevels.level(at: puzzleLevelIndex) }
    var puzzleTarget: Int { currentPuzzleLevel.targetLines }
    var puzzleMovesLeft: Int { max(0, currentPuzzleLevel.moveLimit - puzzleMovesUsed) }
    var isLastPuzzleLevel: Bool { puzzleLevelIndex >= PuzzleLevels.all.count - 1 }

    private var rng: GameRNG = .system(SystemRandomNumberGenerator())
    private var flashTask: Task<Void, Never>?
    private var blastTask: Task<Void, Never>?
    private var timerTask: Task<Void, Never>?

    // MARK: - Storage keys (namespaced per player)

    private static func ns(_ p: UUID) -> String { "blockfall.\(p.uuidString)." }
    private static func lastModeKey(_ p: UUID) -> String { ns(p) + "lastMode" }
    private static func dailyStreakKey(_ p: UUID) -> String { ns(p) + "daily.streak" }
    private static func dailyLastKey(_ p: UUID) -> String { ns(p) + "daily.lastDate" }
    private static func puzzleLevelKey(_ p: UUID) -> String { ns(p) + "puzzle.level" }
    private static func bestKey(_ p: UUID, _ m: GameMode) -> String { ns(p) + "best.\(m.rawValue)" }
    private static func snapshotKey(_ p: UUID, _ m: GameMode) -> String { ns(p) + "snapshot.\(m.rawValue)" }
    private static func dailyBestKey(_ p: UUID, _ date: Date) -> String { ns(p) + "daily.best.\(DailySeed.key(for: date))" }
    private static func loadBest(player p: UUID, for m: GameMode) -> Int {
        let key = m == .daily ? dailyBestKey(p, Date()) : bestKey(p, m)
        return UserDefaults.standard.integer(forKey: key)
    }

    /// Read-only best lookup for the leaderboard.
    static func best(player: UUID, mode: GameMode) -> Int {
        loadBest(player: player, for: mode)
    }

    /// Copy the pre-profiles single-player values into a player's namespace.
    static func migrateLegacy(into player: UUID) {
        let d = UserDefaults.standard
        let prefix = ns(player)
        func move(_ legacy: String, _ suffix: String) {
            let newKey = prefix + suffix
            guard d.object(forKey: newKey) == nil, let value = d.object(forKey: legacy) else { return }
            d.set(value, forKey: newKey)
        }
        move("blockfall.best", "best.classic")
        move("blockfall.best.timeAttack", "best.timeAttack")
        move("blockfall.best.daily", "best.daily")
        move("blockfall.daily.streak", "daily.streak")
        move("blockfall.daily.lastDate", "daily.lastDate")
        move("blockfall.lastMode", "lastMode")
        for mode in GameMode.allCases {
            move("blockfall.snapshot.\(mode.rawValue)", "snapshot.\(mode.rawValue)")
        }
        let dailyKey = "blockfall.daily.best.\(DailySeed.key(for: Date()))"
        move(dailyKey, "daily.best.\(DailySeed.key(for: Date()))")
    }

    /// Erase everything stored for a deleted player.
    static func clearData(for player: UUID) {
        let d = UserDefaults.standard
        let prefix = ns(player)
        for key in d.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            d.removeObject(forKey: key)
        }
    }

    // MARK: - Lifecycle

    init(player: UUID) {
        playerID = player
        isEphemeral = false
        customTimeLimit = nil
        let last = UserDefaults.standard.string(forKey: Self.lastModeKey(player))
            .flatMap(GameMode.init(rawValue:)) ?? .classic
        let resolved = last.isAvailable ? last : .classic
        mode = resolved
        best = Self.loadBest(player: player, for: resolved)
        dailyStreak = UserDefaults.standard.integer(forKey: Self.dailyStreakKey(player))
        if resolved == .puzzle {
            puzzleLevelIndex = min(
                max(UserDefaults.standard.integer(forKey: Self.puzzleLevelKey(player)), 0),
                PuzzleLevels.all.count - 1
            )
        }
        if !restore(mode: resolved) {
            startFresh(mode: resolved)
        }
    }

    /// A self-contained tournament round: a fresh game in `mode` (with an optional
    /// custom Time Attack length) that never reads or writes persistent storage.
    init(player: UUID, mode: GameMode, roundTime: Int?) {
        playerID = player
        isEphemeral = true
        customTimeLimit = mode == .timeAttack ? roundTime : nil
        best = 0
        startFresh(mode: mode)
    }

    /// The clock for the live game: a tournament's custom round time when set,
    /// otherwise the mode's default. `nil` for untimed modes.
    private var effectiveTimeLimit: Int? { customTimeLimit ?? mode.timeLimit }

    /// Switch modes from the in-game switcher. Each mode keeps its own
    /// in-progress game, so switching never destroys the one you left.
    func start(mode newMode: GameMode) {
        guard newMode.isAvailable, newMode != mode else { return }
        save()
        flashTask?.cancel()
        timerTask?.cancel()
        UserDefaults.standard.set(newMode.rawValue, forKey: Self.lastModeKey(playerID))
        if newMode == .puzzle { loadPuzzleProgress() }
        if !restore(mode: newMode) {
            startFresh(mode: newMode)
        }
    }

    func newGame() {
        startFresh(mode: mode)
    }

    func nextPuzzleLevel() {
        puzzleLevelIndex = min(puzzleLevelIndex + 1, PuzzleLevels.all.count - 1)
        startFresh(mode: .puzzle)
    }

    private func loadPuzzleProgress() {
        let stored = UserDefaults.standard.integer(forKey: Self.puzzleLevelKey(playerID))
        puzzleLevelIndex = min(max(stored, 0), PuzzleLevels.all.count - 1)
    }

    private func completePuzzleLevel() {
        let unlocked = min(puzzleLevelIndex + 1, PuzzleLevels.all.count - 1)
        let stored = UserDefaults.standard.integer(forKey: Self.puzzleLevelKey(playerID))
        UserDefaults.standard.set(max(stored, unlocked), forKey: Self.puzzleLevelKey(playerID))
    }

    private func startFresh(mode m: GameMode) {
        flashTask?.cancel()
        timerTask?.cancel()
        mode = m
        if !isEphemeral {
            UserDefaults.standard.set(m.rawValue, forKey: Self.lastModeKey(playerID))
        }
        tray = []
        score = 0
        streak = 0
        isGameOver = false
        isNewBest = false
        clearFlash = []
        scorePop = nil
        timeRemaining = effectiveTimeLimit ?? 0
        best = isEphemeral ? 0 : Self.loadBest(player: playerID, for: m)
        puzzleMovesUsed = 0
        puzzleLinesCleared = 0
        puzzleWon = false
        bombs = [:]
        bombMoveCount = 0
        bombDetonated = false
        blast = nil
        blastTask?.cancel()

        switch m {
        case .daily:
            board = Board()
            rng = .seeded(SeededGenerator(seed: DailySeed.seed(for: Date())))
        case .puzzle:
            board = currentPuzzleLevel.makeBoard()
            rng = .seeded(SeededGenerator(seed: currentPuzzleLevel.seed))
        case .bombBlitz:
            board = Board()
            rng = .system(SystemRandomNumberGenerator())
            spawnBombs(count: Self.bombStartCount)
        default:
            board = Board()
            rng = .system(SystemRandomNumberGenerator())
        }

        refillTray()
        save()
        if effectiveTimeLimit != nil { startTimer() }
    }

    // MARK: - Placement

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
            persistBest()
        }

        if result.clearedLineCount > 0 {
            Feedback.lineClear(result.clearedLineCount)
            scorePop = ScorePop(id: UUID(), points: gained, lines: result.clearedLineCount)
            flashCleared(result.clearedCells)
        } else {
            Feedback.place()
        }

        if mode == .puzzle {
            puzzleMovesUsed += 1
            puzzleLinesCleared += result.clearedLineCount
            if puzzleLinesCleared >= puzzleTarget {
                puzzleWon = true
                completePuzzleLevel()
                triggerGameOver()
                return true
            }
        }

        if mode == .bombBlitz {
            tickBombs(clearedCells: result.clearedCells)
            if isGameOver { return true }   // a bomb went off
        }

        if tray.allSatisfy({ $0 == nil }) {
            refillTray()
        }
        checkGameOver()
        if mode == .puzzle, !isGameOver, puzzleMovesLeft <= 0 {
            triggerGameOver()   // out of moves
        }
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

    // MARK: - Bomb Blitz

    /// Defuse bombs caught in this move's clears, tick the rest down, then
    /// occasionally drop a new one. Sets game over if any bomb hits zero.
    private func tickBombs(clearedCells: Set<GridPoint>) {
        for cell in clearedCells {
            bombs.removeValue(forKey: cell)
        }
        bombMoveCount += 1

        var detonated: Set<GridPoint> = []
        for (point, value) in bombs {
            let next = value - 1
            bombs[point] = next
            if next <= 0 { detonated.insert(point) }
        }
        if !detonated.isEmpty {
            detonate(detonated)
            return
        }

        if bombMoveCount % Self.bombSpawnEvery == 0 {
            spawnBombs(count: 1)
        }
    }

    /// A fuse ran out: clear the spent bomb cells, fire a heavy haptic, and end
    /// the run. The view renders a one-shot blast over each cleared cell.
    private func detonate(_ points: Set<GridPoint>) {
        for point in points {
            bombs.removeValue(forKey: point)
            board[point] = nil
        }
        bombDetonated = true
        blast = Blast(id: UUID(), cells: points)
        Feedback.bombExplode()

        blastTask?.cancel()
        blastTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(850))
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) { self.blast = nil }
        }

        triggerGameOver()
    }

    private func spawnBombs(count: Int) {
        var empties: [GridPoint] = []
        for r in 0..<Board.size {
            for c in 0..<Board.size {
                let point = GridPoint(r: r, c: c)
                if board[point] == nil { empties.append(point) }
            }
        }
        for _ in 0..<count {
            guard bombs.count < Self.bombMaxActive, !empties.isEmpty else { break }
            let index = Int.random(in: 0..<empties.count, using: &rng)
            let point = empties.remove(at: index)
            board[point] = Self.bombColor
            bombs[point] = Self.bombCountdown
        }
    }

    // MARK: - Game over

    private func checkGameOver() {
        let remaining = tray.compactMap { $0 }
        guard !remaining.isEmpty else { return }
        if remaining.allSatisfy({ !board.hasAnyPlacement(for: $0) }) {
            triggerGameOver()
        }
    }

    private func triggerGameOver() {
        guard !isGameOver else { return }
        isGameOver = true
        timerTask?.cancel()
        if mode == .puzzle, puzzleWon {
            Feedback.puzzleWin()
        } else {
            Feedback.gameOver()
        }
        guard !isEphemeral else { return }   // a tournament round touches no storage
        UserDefaults.standard.removeObject(forKey: Self.snapshotKey(playerID, mode))
        if mode == .daily { recordDailyCompletion() }
    }

    // MARK: - Timer (Time Attack)

    private func startTimer() {
        timerTask?.cancel()
        guard effectiveTimeLimit != nil, !isGameOver else { return }
        timerTask = Task { [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled, !self.isGameOver else { return }
                if self.timeRemaining > 0 {
                    self.timeRemaining -= 1
                    if self.timeRemaining == 10 {
                        Feedback.timeWarning()
                    } else if (1...3).contains(self.timeRemaining) {
                        Feedback.timeTick()
                    }
                    self.save()
                }
                if self.timeRemaining <= 0 {
                    self.triggerGameOver()
                    return
                }
            }
        }
    }

    // MARK: - Daily streak

    private func recordDailyCompletion() {
        let defaults = UserDefaults.standard
        let today = Int(DailySeed.seed(for: Date()))
        let last = defaults.integer(forKey: Self.dailyLastKey(playerID))
        guard last != today else { return }   // already counted today

        let yesterday = Int(DailySeed.seed(
            for: Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        ))
        dailyStreak = (last == yesterday) ? dailyStreak + 1 : 1
        defaults.set(dailyStreak, forKey: Self.dailyStreakKey(playerID))
        defaults.set(today, forKey: Self.dailyLastKey(playerID))
    }

    // MARK: - Persistence

    private func persistBest() {
        guard !isEphemeral else { return }
        let key = mode == .daily ? Self.dailyBestKey(playerID, Date()) : Self.bestKey(playerID, mode)
        UserDefaults.standard.set(best, forKey: key)
    }

    private struct Snapshot: Codable {
        var mode: GameMode
        var board: Board
        var tray: [Piece?]
        var score: Int
        var streak: Int
        var timeRemaining: Int
        var rngSeededState: UInt64?
        var daySeed: UInt64?
        var puzzleLevelIndex: Int?
        var puzzleMovesUsed: Int?
        var puzzleLinesCleared: Int?
        var bombs: [GridPoint: Int]?
        var bombMoveCount: Int?
    }

    private func save() {
        guard !isGameOver, !isEphemeral else { return }
        let snapshot = Snapshot(
            mode: mode,
            board: board,
            tray: tray,
            score: score,
            streak: streak,
            timeRemaining: timeRemaining,
            rngSeededState: rng.seededState,
            daySeed: mode == .daily ? DailySeed.seed(for: Date()) : nil,
            puzzleLevelIndex: mode == .puzzle ? puzzleLevelIndex : nil,
            puzzleMovesUsed: mode == .puzzle ? puzzleMovesUsed : nil,
            puzzleLinesCleared: mode == .puzzle ? puzzleLinesCleared : nil,
            bombs: mode == .bombBlitz ? bombs : nil,
            bombMoveCount: mode == .bombBlitz ? bombMoveCount : nil
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: Self.snapshotKey(playerID, mode))
        }
    }

    private func restore(mode m: GameMode) -> Bool {
        guard let data = UserDefaults.standard.data(forKey: Self.snapshotKey(playerID, m)),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
              snapshot.mode == m,
              snapshot.tray.count == 3,
              snapshot.board.cells.count == Board.size * Board.size else { return false }
        // The daily challenge resets at the start of each calendar day.
        if m == .daily, snapshot.daySeed != DailySeed.seed(for: Date()) {
            return false
        }

        mode = m
        board = snapshot.board
        tray = snapshot.tray
        puzzleWon = false
        puzzleMovesUsed = snapshot.puzzleMovesUsed ?? 0
        puzzleLinesCleared = snapshot.puzzleLinesCleared ?? 0
        if let idx = snapshot.puzzleLevelIndex {
            puzzleLevelIndex = min(max(idx, 0), PuzzleLevels.all.count - 1)
        }
        bombs = snapshot.bombs ?? [:]
        bombMoveCount = snapshot.bombMoveCount ?? 0
        score = snapshot.score
        streak = snapshot.streak
        timeRemaining = snapshot.timeRemaining
        best = Self.loadBest(player: playerID, for: m)
        if let state = snapshot.rngSeededState {
            rng = .seeded(SeededGenerator(state: state))
        } else {
            rng = .system(SystemRandomNumberGenerator())
        }

        isGameOver = false
        checkGameOver()
        if m.timeLimit != nil, !isGameOver {
            if timeRemaining <= 0 {
                triggerGameOver()
            } else {
                startTimer()
            }
        }
        return true
    }
}
