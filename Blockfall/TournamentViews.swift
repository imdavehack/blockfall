import SwiftUI

// MARK: - Container

/// Drives one tournament from handoff → play → results, swapping the screen as
/// the `Tournament` advances. Each round gets a fresh `GameView` (and engine).
struct TournamentContainerView: View {
    let players: PlayerStore
    let tournament: Tournament
    /// Leave the tournament entirely (quit or done) — back to the home hub.
    let onExit: () -> Void

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            switch tournament.phase {
            case .handoff:
                TournamentHandoffView(
                    tournament: tournament,
                    onReady: { withAnimation(.spring(duration: 0.35)) { tournament.startRound() } },
                    onQuit: onExit
                )
                .transition(.opacity)

            case .playing:
                GameView(
                    players: players,
                    player: tournament.current,
                    tournament: GameView.TournamentContext(
                        mode: tournament.mode,
                        roundTime: tournament.roundTime,
                        roundLabel: tournament.roundLabel,
                        onRoundEnd: { score in
                            withAnimation(.spring(duration: 0.35)) { tournament.finishRound(score: score) }
                        },
                        onQuit: onExit
                    ),
                    onShowProfiles: {}
                )
                .id(tournament.index)
                .transition(.opacity)

            case .results:
                TournamentResultsView(
                    tournament: tournament,
                    onAnotherRound: { withAnimation(.spring(duration: 0.35)) { tournament.nextRound() } },
                    onRematch: { withAnimation(.spring(duration: 0.35)) { tournament.reset() } },
                    onDone: onExit
                )
                .transition(.opacity)
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Flow entry

/// The whole tournament, presented as one full-screen flow: configure first,
/// then run it. Keeping setup and play in a single cover avoids dismissing one
/// presentation to open another.
struct TournamentFlowView: View {
    let players: PlayerStore
    /// Close the entire flow (cancel from setup, or quit/done from play).
    let onClose: () -> Void

    @State private var tournament: Tournament?

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let tournament {
                TournamentContainerView(players: players, tournament: tournament, onExit: onClose)
            } else {
                TournamentSetupView(
                    players: players,
                    onStart: { config in withAnimation(.spring(duration: 0.35)) { tournament = Tournament(config: config) } },
                    onCancel: onClose
                )
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Setup

/// Pick the players, the game, and (for Time Attack) the round length.
struct TournamentSetupView: View {
    let players: PlayerStore
    let onStart: (TournamentConfig) -> Void
    let onCancel: () -> Void

    /// Player ids in the order they were tapped — that's the turn order.
    @State private var selected: [UUID] = []
    @State private var mode: GameMode = .timeAttack
    @State private var roundTime: Int = 90

    private static let modes: [GameMode] = [.timeAttack, .classic, .bombBlitz]
    private static let times: [Int] = [30, 60, 90, 120, 180]
    private let columns = [GridItem(.adaptive(minimum: 84), spacing: 16)]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 28) {
                        playerSection
                        modeSection
                        if mode == .timeAttack { timeSection }
                    }
                    .padding(.vertical, 20)
                }
                .safeAreaInset(edge: .bottom) { startBar }
            }
            .navigationTitle("Tournament")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // Players

    private var playerSection: some View {
        section("Players · tap at least 2") {
            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(players.players) { player in
                    playerToggle(player)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func playerToggle(_ player: Player) -> some View {
        let order = selected.firstIndex(of: player.id)
        let isSelected = order != nil
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { toggle(player.id) }
        } label: {
            VStack(spacing: 6) {
                PlayerAvatar(player: player, size: 72)
                    .opacity(isSelected ? 1 : 0.45)
                    .overlay(alignment: .topTrailing) {
                        if let order {
                            Text("\(order + 1)")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(Theme.color(for: player.color)))
                                .overlay(Circle().strokeBorder(Theme.background, lineWidth: 2))
                                .offset(x: 5, y: -5)
                        }
                    }
                Text(player.name)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(isSelected ? .white : .secondary)
                    .lineLimit(1)
            }
        }
    }

    // Mode

    private var modeSection: some View {
        section("Game") {
            HStack(spacing: 12) {
                ForEach(Self.modes) { modeCard($0) }
            }
            .padding(.horizontal, 20)
        }
    }

    private func modeCard(_ m: GameMode) -> some View {
        let isSelected = mode == m
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { mode = m }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: m.icon)
                    .font(.system(size: 22, weight: .semibold))
                Text(m.title)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 96)
            .foregroundStyle(isSelected ? .white : .secondary)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(isSelected ? Theme.color(for: .sky).opacity(0.22) : .white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isSelected ? Theme.color(for: .sky) : .clear, lineWidth: 2)
            )
        }
    }

    // Round time

    private var timeSection: some View {
        section("Round Time") {
            HStack(spacing: 10) {
                ForEach(Self.times, id: \.self) { t in
                    let isSelected = roundTime == t
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) { roundTime = t }
                    } label: {
                        Text(t.asClock)
                            .font(.system(.subheadline, design: .rounded).weight(.bold))
                            .foregroundStyle(isSelected ? .white : .secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(isSelected ? Theme.color(for: .amber).opacity(0.22) : .white.opacity(0.05))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(isSelected ? Theme.color(for: .amber) : .clear, lineWidth: 2)
                            )
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var startBar: some View {
        let ready = selected.count >= 2
        return Button {
            let lineup = selected.compactMap { id in players.players.first { $0.id == id } }
            onStart(TournamentConfig(
                players: lineup,
                mode: mode,
                roundTime: mode == .timeAttack ? roundTime : nil
            ))
        } label: {
            Text(ready ? "Start Tournament" : "Tap at least 2 players")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .tint(Theme.color(for: .mint))
        .disabled(!ready)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(Theme.background.opacity(0.92))
    }

    // Helpers

    private func toggle(_ id: UUID) {
        if let i = selected.firstIndex(of: id) {
            selected.remove(at: i)
        } else {
            selected.append(id)
        }
    }

    @ViewBuilder
    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 14) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .kerning(1.2)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
            content()
        }
    }
}

// MARK: - Handoff

/// "Pass the device" between turns. Shows the previous score (if any) and who's
/// up next, gated behind a Ready tap so a player can't peek at someone's board.
///
/// After a finished turn the Ready button locks for a few seconds — the round
/// often ends while someone is still tapping furiously, and without the pause
/// it was too easy to start the next player's game by accident.
struct TournamentHandoffView: View {
    let tournament: Tournament
    let onReady: () -> Void
    let onQuit: () -> Void

    private static let lockSeconds = 4

    /// Seconds left before Ready unlocks. The first handoff of a tournament
    /// (no previous score on screen) starts unlocked.
    @State private var lockRemaining = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button { onQuit() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.secondary)
                        .padding(10)
                        .background(Circle().fill(.white.opacity(0.08)))
                }
                Spacer()
                Text(tournament.roundLabel)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(.secondary)
                Spacer()
                Color.clear.frame(width: 38, height: 38)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)

            Spacer()

            VStack(spacing: 22) {
                if let last = tournament.lastScore, let who = tournament.lastPlayer {
                    VStack(spacing: 2) {
                        Text("\(who.name) scored")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text("\(last)")
                            .font(.system(size: 34, weight: .black, design: .rounded))
                            .foregroundStyle(Theme.color(for: .amber))
                    }
                    .padding(.bottom, 8)
                }

                Text("Pass to")
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundStyle(.secondary)

                PlayerAvatar(player: tournament.current, size: 132)

                Text(tournament.current.name)
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .foregroundStyle(.white)

                Label(modeLabel, systemImage: tournament.mode.icon)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(.white.opacity(0.06)))
            }

            Spacer()

            Button {
                guard lockRemaining == 0 else { return }
                Feedback.pickUp()
                onReady()
            } label: {
                HStack(spacing: 8) {
                    if lockRemaining > 0 {
                        Image(systemName: "hand.raised.fill")
                        Text("Pass the phone… \(lockRemaining)")
                            .contentTransition(.numericText(countsDown: true))
                    } else {
                        Text("I'm Ready")
                    }
                }
                .font(.system(.title3, design: .rounded).weight(.bold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .tint(lockRemaining > 0 ? .gray : Theme.color(for: tournament.current.color))
            .disabled(lockRemaining > 0)
            .animation(.spring(duration: 0.35, bounce: 0.4), value: lockRemaining)
            .padding(.horizontal, 24)
            .padding(.bottom, 32)
        }
        .task {
            // Lock only when a turn just ended; the opening handoff is free.
            guard tournament.lastScore != nil else { return }
            lockRemaining = Self.lockSeconds
            while lockRemaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                lockRemaining -= 1
            }
        }
    }

    private var modeLabel: String {
        if tournament.mode == .timeAttack, let time = tournament.roundTime {
            return "Time Attack · \(time.asClock)"
        }
        return tournament.mode.title
    }
}

// MARK: - Results

/// Final standings with the winner crowned, plus Rematch / Done.
struct TournamentResultsView: View {
    let tournament: Tournament
    let onAnotherRound: () -> Void
    let onRematch: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 4) {
                Text("Results")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Text(tournament.round == 1 ? "Round 1 complete" : "\(tournament.round) rounds played")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 28)

            if let winner = tournament.winner {
                VStack(spacing: 8) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(Theme.color(for: .amber))
                    PlayerAvatar(player: winner, size: 104)
                    Text(winner.name)
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Text("\(tournament.scores[winner.id] ?? 0) points")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Array(tournament.standings.enumerated()), id: \.element.player.id) { index, entry in
                        standingRow(rank: index, player: entry.player, score: entry.score)
                    }
                }
                .padding(.horizontal, 24)
            }

            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    Button { onDone() } label: {
                        Label("Home", systemImage: "house.fill")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .tint(.white)

                    Button {
                        Feedback.pickUp()
                        onAnotherRound()
                    } label: {
                        Label("Another Round", systemImage: "arrow.right.circle.fill")
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(Theme.color(for: .mint))
                }

                Button { onRematch() } label: {
                    Text("New tournament · reset scores")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
        }
    }

    private func standingRow(rank: Int, player: Player, score: Int) -> some View {
        HStack(spacing: 12) {
            if rank == 0 {
                Image(systemName: "crown.fill").foregroundStyle(Theme.color(for: .amber))
                    .frame(width: 22)
            } else {
                Text("\(rank + 1)")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22)
            }
            PlayerAvatar(player: player, size: 38)
            Text(player.name)
                .font(.system(.body, design: .rounded).weight(.semibold))
                .foregroundStyle(.white)
            Spacer()
            Text("\(score)")
                .font(.system(.body, design: .rounded).weight(.heavy))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(rank == 0 ? Theme.color(for: .amber).opacity(0.12) : .white.opacity(0.04))
        )
    }
}
