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
        let streak: Int
    }

    // MARK: - Theme progression
    //
    // Every board clear rotates to the next tile theme. The index is global
    // (shared across players and modes) so the game keeps evolving.

    private(set) var themeIndex = UserDefaults.standard.integer(forKey: SettingsKey.themeIndex)
    var theme: TileTheme { ThemeCatalog.theme(at: themeIndex) }

    /// Re-read the theme after Settings changes it (the picker writes straight
    /// to UserDefaults; the running game follows along).
    func reloadThemeIndex() {
        let stored = UserDefaults.standard.integer(forKey: SettingsKey.themeIndex)
        guard stored != themeIndex else { return }
        withAnimation(.easeInOut(duration: 0.6)) { themeIndex = stored }
    }

    /// Fires the full-screen celebration when the board is swept empty.
    struct BoardClearEvent: Identifiable, Equatable {
        let id: UUID
        let themeName: String
        let charm: String
    }
    private(set) var boardClearEvent: BoardClearEvent?
    private var boardClearTask: Task<Void, Never>?

    /// Debris flung from the cells of the most recent line clear.
    struct ClearBurst: Identifiable, Equatable {
        let id: UUID
        let cells: Set<GridPoint>
    }
    private(set) var clearBurst: ClearBurst?

    /// Kawaii faces on isolated squares, refreshed after every board change.
    private(set) var faces: [FaceSpot] = []
    private var faceSalt = Int.random(in: 0..<10_000)

    // Assist waves: placements since the last full board clear, and whether
    // the dealer is currently in a sweep wave (dealing hands that drive the
    // board toward empty). See `refillTray()`.
    private var movesSinceSweep = 0
    private var sweepWave = false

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

    /// Full clock length for the timer ring. `nil` for untimed modes.
    var timeLimitTotal: Int? { effectiveTimeLimit }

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
        clearBurst = nil
        boardClearEvent = nil
        boardClearTask?.cancel()
        faceSalt = Int.random(in: 0..<10_000)
        movesSinceSweep = 0
        sweepWave = false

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
        refreshFaces()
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
        movesSinceSweep += 1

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
            scorePop = ScorePop(id: UUID(), points: gained, lines: result.clearedLineCount, streak: streak)
            clearBurst = ClearBurst(id: UUID(), cells: result.clearedCells)
            flashCleared(result.clearedCells)
            if board.isEmpty {
                movesSinceSweep = 0
                sweepWave = false
                score += Scoring.boardClearBonus
                if score > best {
                    best = score
                    isNewBest = true
                    persistBest()
                }
                advanceTheme()
            }
        } else {
            Feedback.place()
        }
        refreshFaces()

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
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            self.clearBurst = nil
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self.scorePop = nil
            }
        }
    }

    // MARK: - Theme rotation & kawaii faces

    /// The board was swept clean: move to the next theme and let the view
    /// throw its full-screen party.
    private func advanceTheme() {
        themeIndex = (themeIndex + 1) % ThemeCatalog.all.count
        UserDefaults.standard.set(themeIndex, forKey: SettingsKey.themeIndex)
        Feedback.boardClear()
        boardClearEvent = BoardClearEvent(id: UUID(), themeName: theme.name, charm: theme.charm)
        boardClearTask?.cancel()
        boardClearTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(2_100))
            guard let self, !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.4)) { self.boardClearEvent = nil }
        }
    }

    private func refreshFaces() {
        let excluded = Set(bombs.keys)
        let spots = FaceFinder.spots(in: board, excluding: excluded, salt: faceSalt)
        if spots != faces {
            withAnimation(.spring(duration: 0.4, bounce: 0.5)) { faces = spots }
        }
    }

    private func refillTray() {
        guard mode != .puzzle else {
            tray = (0..<3).map { _ in ShapeCatalog.randomPiece(using: &rng) }
            return
        }

        // The dealer works in waves. Normal play deals mostly-random hands
        // with a strong bias toward useful pieces. Once the board has gone
        // too long without a full sweep, a "sweep wave" kicks in: every hand
        // is dealt greedily — each piece chosen (on a simulated board) to
        // walk the board down toward empty — until the player clears it and
        // the wave resets. Higher scores wait longer between waves, so the
        // game gets harder, but a wave always comes.
        if movesSinceSweep >= sweepWaveThreshold { sweepWave = true }

        if sweepWave {
            tray = sweepHand()
            return
        }

        tray = (0..<3).map { _ in ShapeCatalog.randomPiece(using: &rng) }
        let strength = assistChance()
        if Double.random(in: 0..<1, using: &rng) < strength,
           let helper = bestMove(on: board)?.piece {
            tray[Int.random(in: 0..<3, using: &rng)] = helper
        }
        // Early on, often slip in a second useful piece as well.
        if Double.random(in: 0..<1, using: &rng) < strength * 0.6,
           let helper = bestMove(on: board)?.piece {
            tray[Int.random(in: 0..<3, using: &rng)] = helper
        }
    }

    /// How often the dealer helps between waves: near-certain at the start of
    /// a run, easing to about half by 200k points and staying there.
    private func assistChance() -> Double {
        let fade = max(0.0, 1.0 - Double(score) / 200_000)
        return 0.45 + 0.5 * fade
    }

    /// Placements without a full board clear before the next sweep wave:
    /// quick early (about 8 moves), stretching out as the score climbs.
    private var sweepWaveThreshold: Int {
        8 + min(17, score / 8_000)
    }

    /// A whole hand dealt to sweep the board: each piece is picked greedily
    /// against a simulated board that assumes the previous picks get played
    /// at their best spots.
    private func sweepHand() -> [Piece?] {
        var sim = board
        var hand: [Piece] = []
        for _ in 0..<3 {
            guard let move = bestMove(on: sim) else { break }
            sim.place(move.piece, at: move.origin)
            hand.append(move.piece)
        }
        while hand.count < 3 {
            hand.append(ShapeCatalog.randomPiece(using: &rng))
        }
        return hand
    }

    /// The most helpful piece + placement on the given board. Emptying the
    /// board trumps everything; then clearing more cells while leaving fewer
    /// behind; a piece that merely sets up a nearly-full line still beats a
    /// random deal.
    private func bestMove(on b: Board) -> (piece: Piece, origin: GridPoint)? {
        var best: (piece: Piece, origin: GridPoint)?
        var bestValue = Int.min
        for entry in ShapeCatalog.entries.shuffled(using: &rng) {
            let candidate = Piece(
                id: UUID(),
                cells: entry.cells,
                color: BlockColor.allCases.randomElement(using: &rng) ?? .sky
            )
            for r in 0...(Board.size - candidate.rows) {
                for c in 0...(Board.size - candidate.cols) {
                    let origin = GridPoint(r: r, c: c)
                    guard b.canPlace(candidate, at: origin) else { continue }
                    var trial = b
                    let result = trial.place(candidate, at: origin)
                    let remaining = trial.cells.compactMap { $0 }.count
                    // "Fewest blocks left behind" dominates everything: that is
                    // what actually walks a board down to empty (validated in
                    // simulation — ~15 placements per full sweep).
                    var value: Int
                    if trial.isEmpty {
                        value = 1_000_000
                    } else if result.clearedLineCount > 0 {
                        value = 100_000 - remaining * 1_000 + result.clearedCells.count
                    } else {
                        // No clear available: smallest piece, stacked toward
                        // the fullest line so the next deal can finish it.
                        value = -remaining * 1_000 + fullestLineCount(trial) * 10
                    }
                    if value > bestValue {
                        bestValue = value
                        best = (candidate, origin)
                    }
                }
            }
        }
        return best
    }

    /// Cells filled in the fullest single row or column.
    private func fullestLineCount(_ b: Board) -> Int {
        var bestLine = 0
        for i in 0..<Board.size {
            var row = 0, col = 0
            for j in 0..<Board.size {
                if b[GridPoint(r: i, c: j)] != nil { row += 1 }
                if b[GridPoint(r: j, c: i)] != nil { col += 1 }
            }
            bestLine = max(bestLine, row, col)
        }
        return bestLine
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
        var movesSinceSweep: Int?
        var sweepWave: Bool?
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
            bombMoveCount: mode == .bombBlitz ? bombMoveCount : nil,
            movesSinceSweep: movesSinceSweep,
            sweepWave: sweepWave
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
        movesSinceSweep = snapshot.movesSinceSweep ?? 0
        sweepWave = snapshot.sweepWave ?? false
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
        refreshFaces()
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
