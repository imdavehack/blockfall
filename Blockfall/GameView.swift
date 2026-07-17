import SwiftUI
import Combine

struct GameView: View {
    let players: PlayerStore
    let player: Player
    /// When set, this view runs one round of a tournament instead of solo play.
    var tournament: TournamentContext?
    let onShowProfiles: () -> Void

    @State private var game: GameState
    @State private var drag: DragInfo?
    @State private var boardFrame: CGRect = .zero
    @State private var showNewGameConfirm = false
    @State private var showQuitTournamentConfirm = false
    @State private var hoverClears = false

    /// Everything a tournament round needs from `GameView`: the mode/clock to play,
    /// labels for the header, and callbacks for finishing or bailing out.
    struct TournamentContext {
        let mode: GameMode
        let roundTime: Int?
        let roundLabel: String
        let onRoundEnd: (Int) -> Void
        let onQuit: () -> Void
    }

    init(players: PlayerStore, player: Player, tournament: TournamentContext? = nil, onShowProfiles: @escaping () -> Void) {
        self.players = players
        self.player = player
        self.tournament = tournament
        self.onShowProfiles = onShowProfiles
        if let tournament {
            _game = State(initialValue: GameState(player: player.id, mode: tournament.mode, roundTime: tournament.roundTime))
        } else {
            _game = State(initialValue: GameState(player: player.id))
        }
    }

    private static let gridGap: CGFloat = 3
    private static let dragLift: CGFloat = 70

    struct DragInfo: Equatable {
        var trayIndex: Int
        var location: CGPoint
    }

    private struct Ghost {
        var cells: Set<GridPoint>
        var color: BlockColor
        var lineCells: Set<GridPoint>
    }

    var body: some View {
        GeometryReader { geo in
            let boardSide = min(geo.size.width - 32, geo.size.height * 0.52)
            let cell = (boardSide - 7 * Self.gridGap) / CGFloat(Board.size)

            ZStack {
                game.theme.background
                    .ignoresSafeArea()
                    .animation(.easeInOut(duration: 0.9), value: game.themeIndex)

                VStack(spacing: 0) {
                    header
                        .padding(.horizontal, 20)
                        .padding(.top, 8)

                    Spacer(minLength: 12)

                    boardView(cell: cell)

                    Spacer(minLength: 12)

                    trayView(cell: cell)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                }

                dragPreview(cell: cell)
                clearBurstView(cell: cell)
                scorePopView
                comboBannerView

                if game.mode.timeLimit != nil, game.timeRemaining <= 10, !game.isGameOver {
                    PanicVignette()
                }

                if let event = game.boardClearEvent {
                    BoardClearCelebration(themeName: event.themeName, charm: event.charm)
                        .id(event.id)
                        .transition(.opacity)
                }

                if game.isGameOver, tournament == nil {
                    if game.mode == .puzzle {
                        puzzleOverlay
                    } else {
                        gameOverOverlay
                    }
                }

                bombBlastView(cell: cell)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .coordinateSpace(name: "game")
        }
        .environment(\.tileTheme, game.theme)
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: DispatchQueue.main)) { _ in
            // Follow the Settings theme picker while a game is on screen.
            game.reloadThemeIndex()
        }
        .preferredColorScheme(.dark)
        .onChange(of: game.isGameOver) { _, isOver in
            // Let the round's final state (Time's Up / blast) read for a beat,
            // then hand the score back so the tournament can advance.
            guard isOver, let tournament else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(900))
                tournament.onRoundEnd(game.score)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 12) {
            if let tournament {
                tournamentTopRow(tournament)
            } else {
                soloTopRow
            }

            ZStack {
                heroScore

                if game.mode.timeLimit != nil {
                    HStack {
                        Spacer()
                        TimerRing(
                            remaining: game.timeRemaining,
                            total: game.timeLimitTotal ?? 90,
                            ink: game.theme.ink
                        )
                    }
                }
            }

            statusChips
        }
    }

    /// The score front and centre. The theme charm stays hidden during quiet
    /// play and bursts in behind the number when points land — bigger for
    /// bigger plays, glowing in the theme's own colors.
    private var heroScore: some View {
        let pop = game.scorePop
        let celebrating = pop != nil || game.boardClearEvent != nil
        // A line clear pops harder than a plain placement; combos harder still.
        let punch: CGFloat = {
            guard let pop else { return game.boardClearEvent != nil ? 1.45 : 1 }
            return 1 + 0.12 * CGFloat(min(pop.lines, 4)) + 0.05 * CGFloat(min(pop.streak, 5))
        }()
        let glow = game.theme.particles.first ?? .white

        return ZStack {
            if celebrating {
                Text(game.theme.charm)
                    .font(.system(size: 56))
                    .scaleEffect(punch)
                    .shadow(color: glow.opacity(0.85), radius: 18)
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
            }

            Text("\(game.score)")
                .font(.system(size: 54, weight: .black, design: .rounded))
                .foregroundStyle(game.theme.ink)
                .shadow(color: game.theme.light ? .white.opacity(0.6) : .black.opacity(0.35), radius: 3, y: 2)
                .contentTransition(.numericText(value: Double(game.score)))
                .animation(.easeOut(duration: 0.7), value: game.score)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .animation(.spring(duration: 0.4, bounce: 0.55), value: celebrating)
        .animation(.spring(duration: 0.3, bounce: 0.5), value: pop?.id)
        .frame(maxWidth: .infinity)
    }

    private var soloTopRow: some View {
        HStack(spacing: 10) {
            Button {
                onShowProfiles()
            } label: {
                PlayerAvatar(player: player, size: 36)
            }
            modeSwitcher
            Spacer()
            resetButton
        }
    }

    private func tournamentTopRow(_ ctx: TournamentContext) -> some View {
        HStack(spacing: 10) {
            PlayerAvatar(player: player, size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(player.name)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(game.theme.ink)
                    .lineLimit(1)
                Text(ctx.roundLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(game.theme.inkSecondary)
            }
            Spacer()
            Button {
                showQuitTournamentConfirm = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(game.theme.inkSecondary)
                    .padding(10)
                    .background(Circle().fill(game.theme.ink.opacity(0.1)))
            }
            .confirmationDialog("End the tournament?", isPresented: $showQuitTournamentConfirm, titleVisibility: .visible) {
                Button("End Tournament", role: .destructive) { ctx.onQuit() }
            }
        }
    }

    private var modeSwitcher: some View {
        Menu {
            Picker("Mode", selection: modeBinding) {
                ForEach(GameMode.allCases) { mode in
                    Label(mode.isAvailable ? mode.title : "\(mode.title) · Soon",
                          systemImage: mode.icon)
                        .tag(mode)
                }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: game.mode.icon)
                Text(modeChipTitle)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(game.theme.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(game.theme.ink.opacity(0.1)))
        }
    }

    private var modeBinding: Binding<GameMode> {
        Binding(
            get: { game.mode },
            set: { newMode in
                guard newMode.isAvailable, newMode != game.mode else { return }
                withAnimation(.spring(duration: 0.35)) { game.start(mode: newMode) }
            }
        )
    }

    private var resetButton: some View {
        Button {
            showNewGameConfirm = true
        } label: {
            Image(systemName: "arrow.counterclockwise")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(game.theme.inkSecondary)
                .padding(10)
                .background(Circle().fill(game.theme.ink.opacity(0.1)))
        }
        .confirmationDialog("Start a new game?", isPresented: $showNewGameConfirm, titleVisibility: .visible) {
            Button("New Game", role: .destructive) {
                withAnimation(.spring(duration: 0.35)) {
                    game.newGame()
                }
            }
        }
    }

    @ViewBuilder
    private var statusChips: some View {
        HStack(spacing: 10) {
            if game.mode == .puzzle {
                let lowMoves = game.puzzleMovesLeft <= 2
                pillChip(text: "\(game.puzzleLinesCleared)/\(game.puzzleTarget)",
                         systemImage: "flag.checkered",
                         tint: Theme.color(for: .mint))
                pillChip(text: "\(game.puzzleMovesLeft)",
                         systemImage: "hand.tap.fill",
                         tint: lowMoves ? Theme.color(for: .coral) : Theme.color(for: .sky))
            } else {
                if game.streak >= 2 {
                    Text("x\(game.streak)")
                        .font(.system(.subheadline, design: .rounded).weight(.heavy))
                        .foregroundStyle(Theme.color(for: .amber))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.color(for: .amber).opacity(0.15)))
                }

                if game.mode == .bombBlitz, let low = game.lowestBombCountdown {
                    let urgent = low <= 3
                    let tint = urgent ? Theme.color(for: .coral) : Theme.color(for: .amber)
                    TimelineView(.animation(paused: !urgent)) { context in
                        let t = context.date.timeIntervalSinceReferenceDate
                        let pulse = urgent ? 0.5 + 0.5 * sin(t * 9) : 0
                        pillChip(text: "\(low)", systemImage: "flame.fill", tint: tint)
                            .scaleEffect(1 + 0.12 * pulse)
                            .shadow(color: tint.opacity(0.8 * pulse), radius: 8 * pulse)
                    }
                }

                if tournament == nil {
                    Label("\(game.best)", systemImage: "crown.fill")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(Theme.color(for: .amber))
                }
            }
        }
    }

    private func pillChip(text: String, systemImage: String, tint: Color) -> some View {
        Label(text, systemImage: systemImage)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(tint)
            .contentTransition(.numericText())
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(tint.opacity(0.15)))
    }

    private var modeChipTitle: String {
        game.mode == .puzzle ? "Puzzle · L\(game.puzzleLevelIndex + 1)" : game.mode.title
    }

    // MARK: - Board

    private func boardView(cell: CGFloat) -> some View {
        let ghost = currentGhost(cell: cell)
        return VStack(spacing: Self.gridGap) {
            ForEach(0..<Board.size, id: \.self) { r in
                HStack(spacing: Self.gridGap) {
                    ForEach(0..<Board.size, id: \.self) { c in
                        boardCell(GridPoint(r: r, c: c), cell: cell, ghost: ghost)
                    }
                }
            }
        }
        .overlay { lineClearHighlight(cell: cell, ghost: ghost) }
        .overlay { facesOverlay(cell: cell) }
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named("game"))
        } action: { newValue in
            boardFrame = newValue
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(game.theme.boardSurface)
        )
        .overlay {
            if game.streak >= 2 {
                RainbowBorder(cornerRadius: 24)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.3), value: game.streak >= 2)
    }

    /// Kawaii faces over any isolated squares, in grid-local coordinates.
    @ViewBuilder
    private func facesOverlay(cell: CGFloat) -> some View {
        let p = pitch(cell)
        ZStack(alignment: .topLeading) {
            ForEach(game.faces) { spot in
                let side = CGFloat(spot.size) * p - Self.gridGap
                KawaiiFaceView(variety: spot.variety, size: side)
                    .frame(width: side, height: side)
                    .position(x: CGFloat(spot.origin.c) * p + side / 2,
                              y: CGFloat(spot.origin.r) * p + side / 2)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func boardCell(_ point: GridPoint, cell: CGFloat, ghost: Ghost?) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: cell * 0.18, style: .continuous)
                .fill(game.theme.boardWell)

            if let countdown = game.bombs[point] {
                BombCell(countdown: countdown, size: cell)
            } else if let color = game.board[point] {
                BlockCell(color: color, size: cell)
            }

            if let ghost, ghost.cells.contains(point) {
                BlockCell(color: ghost.color, size: cell)
                    .opacity(ghost.lineCells.isEmpty ? 0.4 : 0.7)
            }

            if game.clearFlash.contains(point) {
                RoundedRectangle(cornerRadius: cell * 0.18, style: .continuous)
                    .fill(.white.opacity(0.6))
            }
        }
        .frame(width: cell, height: cell)
    }

    /// Pulsing glow over every cell of a row/column that the hovered piece would
    /// clear, so an available line clear is unmistakable.
    @ViewBuilder
    private func lineClearHighlight(cell: CGFloat, ghost: Ghost?) -> some View {
        if let ghost, !ghost.lineCells.isEmpty {
            let pitch = cell + Self.gridGap
            let glow = Theme.color(for: ghost.color)
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                let pulse = 0.5 + 0.5 * sin(t * 6)
                ZStack(alignment: .topLeading) {
                    ForEach(Array(ghost.lineCells), id: \.self) { p in
                        RoundedRectangle(cornerRadius: cell * 0.18, style: .continuous)
                            .fill(.white)
                            .opacity(0.32 + 0.45 * pulse)
                            .frame(width: cell, height: cell)
                            .shadow(color: glow.opacity(0.85), radius: 5 + 7 * pulse)
                            .position(x: CGFloat(p.c) * pitch + cell / 2,
                                      y: CGFloat(p.r) * pitch + cell / 2)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .allowsHitTesting(false)
        }
    }

    /// The explosion(s) a bomb leaves behind, positioned over the board using the
    /// captured grid frame so they line up even on top of the game-over dim.
    @ViewBuilder
    private func bombBlastView(cell: CGFloat) -> some View {
        if let blast = game.blast, boardFrame.width > 0 {
            let pitch = pitch(cell)
            ForEach(Array(blast.cells), id: \.self) { p in
                BombBlast(size: cell)
                    .id(blast.id)
                    .position(x: boardFrame.minX + CGFloat(p.c) * pitch + cell / 2,
                              y: boardFrame.minY + CGFloat(p.r) * pitch + cell / 2)
            }
            .allowsHitTesting(false)
        }
    }

    // MARK: - Tray

    private func trayView(cell: CGFloat) -> some View {
        HStack(spacing: 12) {
            ForEach(0..<3, id: \.self) { index in
                traySlot(index, cell: cell)
            }
        }
        .frame(height: 104)
    }

    @ViewBuilder
    private func traySlot(_ index: Int, cell: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.white.opacity(0.04))

            if let piece = game.tray[index] {
                let isDragging = drag?.trayIndex == index
                PieceView(piece: piece, cellSize: trayCellSize(for: piece))
                    .opacity(isDragging ? 0 : 1)
                    .animation(.easeOut(duration: 0.15), value: isDragging)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .gesture(dragGesture(index: index, cell: cell))
    }

    private func trayCellSize(for piece: Piece) -> CGFloat {
        min(19, 78 / CGFloat(max(piece.rows, piece.cols)))
    }

    // MARK: - Drag handling

    private func dragGesture(index: Int, cell: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("game"))
            .onChanged { value in
                guard !game.isGameOver, game.tray[index] != nil else { return }
                if drag == nil {
                    Feedback.pickUp()
                }
                drag = DragInfo(trayIndex: index, location: value.location)
                let clears = clearsLine(trayIndex: index, finger: value.location, cell: cell)
                if clears && !hoverClears { Feedback.lineReady() }
                hoverClears = clears
            }
            .onEnded { value in
                defer {
                    withAnimation(.spring(duration: 0.25)) { drag = nil }
                    hoverClears = false
                }
                guard !game.isGameOver,
                      let piece = game.tray[index],
                      let origin = targetOrigin(for: piece, finger: value.location, cell: cell) else { return }
                _ = withAnimation(.spring(duration: 0.3)) {
                    game.place(trayIndex: index, at: origin)
                }
            }
    }

    @ViewBuilder
    private func dragPreview(cell: CGFloat) -> some View {
        if let drag, let piece = game.tray[drag.trayIndex] {
            PieceView(piece: piece, cellSize: cell, gapOverride: Self.gridGap)
                .shadow(color: .black.opacity(0.45), radius: 14, y: 10)
                .position(previewCenter(for: piece, finger: drag.location, cell: cell))
                .allowsHitTesting(false)
        }
    }

    private func pitch(_ cell: CGFloat) -> CGFloat { cell + Self.gridGap }

    private func previewCenter(for piece: Piece, finger: CGPoint, cell: CGFloat) -> CGPoint {
        let height = CGFloat(piece.rows) * pitch(cell) - Self.gridGap
        return CGPoint(x: finger.x, y: finger.y - Self.dragLift - height / 2)
    }

    private func targetOrigin(for piece: Piece, finger: CGPoint, cell: CGFloat) -> GridPoint? {
        guard boardFrame.width > 0 else { return nil }
        let center = previewCenter(for: piece, finger: finger, cell: cell)
        let width = CGFloat(piece.cols) * pitch(cell) - Self.gridGap
        let height = CGFloat(piece.rows) * pitch(cell) - Self.gridGap
        let topLeft = CGPoint(x: center.x - width / 2, y: center.y - height / 2)
        let col = Int(round((topLeft.x - boardFrame.minX) / pitch(cell)))
        let row = Int(round((topLeft.y - boardFrame.minY) / pitch(cell)))
        guard row >= 0, col >= 0,
              row + piece.rows <= Board.size,
              col + piece.cols <= Board.size else { return nil }
        return GridPoint(r: row, c: col)
    }

    private func currentGhost(cell: CGFloat) -> Ghost? {
        guard let drag,
              let piece = game.tray[drag.trayIndex],
              let origin = targetOrigin(for: piece, finger: drag.location, cell: cell),
              game.board.canPlace(piece, at: origin) else { return nil }

        let cells = Set(piece.cells.map { GridPoint(r: origin.r + $0.r, c: origin.c + $0.c) })
        let (rows, cols) = game.board.linesCompleted(byPlacing: piece, at: origin)
        var lineCells = Set<GridPoint>()
        for r in rows {
            for c in 0..<Board.size { lineCells.insert(GridPoint(r: r, c: c)) }
        }
        for c in cols {
            for r in 0..<Board.size { lineCells.insert(GridPoint(r: r, c: c)) }
        }
        return Ghost(cells: cells, color: piece.color, lineCells: lineCells)
    }

    private func clearsLine(trayIndex: Int, finger: CGPoint, cell: CGFloat) -> Bool {
        guard let piece = game.tray[trayIndex],
              let origin = targetOrigin(for: piece, finger: finger, cell: cell),
              game.board.canPlace(piece, at: origin) else { return false }
        let (rows, cols) = game.board.linesCompleted(byPlacing: piece, at: origin)
        return !rows.isEmpty || !cols.isEmpty
    }

    // MARK: - Clear celebrations

    /// Tile debris flung from the cells of the latest line clear, positioned
    /// over the board via the captured grid frame.
    @ViewBuilder
    private func clearBurstView(cell: CGFloat) -> some View {
        if let burst = game.clearBurst, boardFrame.width > 0 {
            ClearBurstView(
                cells: Array(burst.cells),
                colors: game.theme.particles,
                cellSize: cell,
                pitch: pitch(cell),
                origin: boardFrame.origin
            )
            .id(burst.id)
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    /// A "Combo N" splash over the board once a clear streak is rolling.
    @ViewBuilder
    private var comboBannerView: some View {
        if let pop = game.scorePop, pop.streak >= 2, boardFrame.width > 0 {
            ComboBanner(streak: pop.streak)
                .id(pop.id)
                .position(x: boardFrame.midX, y: boardFrame.minY + boardFrame.height * 0.32)
                .transition(.opacity)
        }
    }

    // MARK: - Score pop

    @ViewBuilder
    private var scorePopView: some View {
        if let pop = game.scorePop, boardFrame.width > 0 {
            VStack(spacing: 2) {
                Text("+\(pop.points)")
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.color(for: .amber))
                Text(pop.lines == 1 ? "LINE CLEAR" : "\(pop.lines) LINES")
                    .font(.caption.weight(.bold))
                    .kerning(1.5)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .id(pop.id)
            .position(x: boardFrame.midX, y: boardFrame.minY - 34)
            .transition(.asymmetric(
                insertion: .scale(scale: 0.6).combined(with: .opacity),
                removal: .opacity
            ))
            .allowsHitTesting(false)
        }
    }

    // MARK: - Game over

    private var gameOverOverlay: some View {
        ZStack {
            Color.black.opacity(0.68).ignoresSafeArea()

            VStack(spacing: 20) {
                Text(gameOverTitle)
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)

                if game.isNewBest {
                    Label("New best score", systemImage: "crown.fill")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(Theme.color(for: .amber))
                }

                VStack(spacing: 4) {
                    Text("\(game.score)")
                        .font(.system(size: 60, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text("Best \(game.best)")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(.secondary)
                    if game.mode == .daily {
                        Label("\(game.dailyStreak)-day streak", systemImage: "flame.fill")
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(Theme.color(for: .coral))
                            .padding(.top, 4)
                    }
                }

                VStack(spacing: 10) {
                    Button {
                        withAnimation(.spring(duration: 0.35)) {
                            game.newGame()
                        }
                    } label: {
                        Text("Play Again")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .padding(.horizontal, 32)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(Theme.color(for: .sky))

                    Button {
                        onShowProfiles()
                    } label: {
                        Label("Home", systemImage: "house.fill")
                            .font(.system(.headline, design: .rounded).weight(.semibold))
                            .padding(.horizontal, 24)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .tint(.white)
                }
            }
            .padding(.vertical, 36)
            .padding(.horizontal, 44)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color(red: 0.11, green: 0.12, blue: 0.19))
            )
        }
        .transition(.opacity)
    }

    private var gameOverTitle: String {
        if game.mode == .timeAttack, game.timeRemaining <= 0 {
            return "Time's Up!"
        }
        if game.mode == .bombBlitz, game.bombDetonated {
            return "Boom! 💥"
        }
        return "Game Over"
    }

    // MARK: - Puzzle result

    private var puzzleOverlay: some View {
        ZStack {
            Color.black.opacity(0.68).ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: game.puzzleWon ? "checkmark.seal.fill" : "xmark.octagon.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(game.puzzleWon ? Theme.color(for: .mint) : Theme.color(for: .coral))

                Text(game.puzzleWon ? "Level Complete!" : "Out of Moves")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)

                Text("Level \(game.puzzleLevelIndex + 1) · \(game.currentPuzzleLevel.name)")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.secondary)

                Label("\(game.puzzleLinesCleared) / \(game.puzzleTarget) lines",
                      systemImage: "flag.checkered")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(.white)

                if game.puzzleWon && game.isLastPuzzleLevel {
                    Text("You beat every level! 🎉")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(Theme.color(for: .amber))
                }

                puzzleButtons
            }
            .padding(.vertical, 32)
            .padding(.horizontal, 40)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color(red: 0.11, green: 0.12, blue: 0.19))
            )
        }
        .transition(.opacity)
    }

    @ViewBuilder
    private var puzzleButtons: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    withAnimation(.spring(duration: 0.35)) { game.newGame() }
                } label: {
                    Text(game.puzzleWon ? "Replay" : "Retry")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .padding(.horizontal, 24)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .tint(.white)

                if game.puzzleWon && !game.isLastPuzzleLevel {
                    Button {
                        withAnimation(.spring(duration: 0.35)) { game.nextPuzzleLevel() }
                    } label: {
                        Text("Next Level")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .padding(.horizontal, 24)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(Theme.color(for: .mint))
                }
            }

            Button {
                onShowProfiles()
            } label: {
                Label("Home", systemImage: "house.fill")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 2)
        }
        .padding(.top, 4)
    }
}

#Preview {
    GameView(
        players: PlayerStore(),
        player: Player(id: UUID(), name: "Kid", colorIndex: 3, emoji: "🦊"),
        onShowProfiles: {}
    )
}
