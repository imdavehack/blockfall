import SwiftUI

private struct BoardFrameKey: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        value = nextValue()
    }
}

struct GameView: View {
    @State private var game = GameState()
    @State private var drag: DragInfo?
    @State private var boardFrame: CGRect = .zero
    @State private var showNewGameConfirm = false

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
                Theme.background.ignoresSafeArea()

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
                scorePopView

                if game.isGameOver {
                    gameOverOverlay
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .coordinateSpace(name: "game")
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text("SCORE")
                    .font(.caption.weight(.semibold))
                    .kerning(1.4)
                    .foregroundStyle(.secondary)
                Text("\(game.score)")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText(value: Double(game.score)))
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 8) {
                HStack(spacing: 12) {
                    if game.streak >= 2 {
                        Text("x\(game.streak)")
                            .font(.system(.subheadline, design: .rounded).weight(.heavy))
                            .foregroundStyle(Theme.color(for: .amber))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Theme.color(for: .amber).opacity(0.15)))
                    }
                    Label("\(game.best)", systemImage: "crown.fill")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(Theme.color(for: .amber))
                }

                Button {
                    showNewGameConfirm = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.secondary)
                        .padding(10)
                        .background(Circle().fill(.white.opacity(0.08)))
                }
                .confirmationDialog("Start a new game?", isPresented: $showNewGameConfirm, titleVisibility: .visible) {
                    Button("New Game", role: .destructive) {
                        withAnimation(.spring(duration: 0.35)) {
                            game.newGame()
                        }
                    }
                }
            }
        }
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
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: BoardFrameKey.self, value: geo.frame(in: .named("game")))
            }
        )
        .onPreferenceChange(BoardFrameKey.self) { boardFrame = $0 }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Theme.boardSurface)
        )
    }

    @ViewBuilder
    private func boardCell(_ point: GridPoint, cell: CGFloat, ghost: Ghost?) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: cell * 0.18, style: .continuous)
                .fill(Theme.boardWell)

            if let ghost, ghost.lineCells.contains(point), game.board[point] != nil {
                RoundedRectangle(cornerRadius: cell * 0.18, style: .continuous)
                    .fill(Theme.color(for: ghost.color).opacity(0.30))
            }

            if let color = game.board[point] {
                BlockCell(color: color, size: cell)
            }

            if let ghost, ghost.cells.contains(point) {
                BlockCell(color: ghost.color, size: cell)
                    .opacity(0.4)
            }

            if game.clearFlash.contains(point) {
                RoundedRectangle(cornerRadius: cell * 0.18, style: .continuous)
                    .fill(.white.opacity(0.6))
            }
        }
        .frame(width: cell, height: cell)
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
                    .opacity(isDragging ? 0 : (game.pieceFitsSomewhere(piece) ? 1 : 0.3))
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
                    Haptics.pickUp()
                }
                drag = DragInfo(trayIndex: index, location: value.location)
            }
            .onEnded { value in
                defer {
                    withAnimation(.spring(duration: 0.25)) { drag = nil }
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
                Text("Game Over")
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
                }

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
}

#Preview {
    GameView()
}
