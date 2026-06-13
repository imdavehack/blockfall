import SwiftUI

// MARK: - Avatar

struct PlayerAvatar: View {
    let player: Player
    var size: CGFloat = 64

    var body: some View {
        Text(player.emoji)
            .font(.system(size: size * 0.5))
            .frame(width: size, height: size)
            .background(Circle().fill(Theme.color(for: player.color).opacity(0.22)))
            .overlay(Circle().strokeBorder(Theme.color(for: player.color), lineWidth: max(2, size * 0.045)))
    }
}

// MARK: - "Who's playing?" screen

struct ProfilesScreen: View {
    var players: PlayerStore
    var onPlay: () -> Void

    @State private var addSheet = false
    @State private var editTarget: Player?
    @State private var showLeaderboard = false
    @State private var showSettings = false
    @State private var showTournament = false

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: 18)]

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 22) {
                HStack {
                    Text("Who's Playing?")
                        .font(.system(size: 30, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                    Spacer()
                    Button {
                        onPlay()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.secondary)
                            .padding(10)
                            .background(Circle().fill(.white.opacity(0.08)))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)

                ScrollView {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(players.players) { player in
                            playerButton(player)
                        }
                        addButton
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 12)
                }

                VStack(spacing: 12) {
                    if players.players.count >= 2 {
                        Button {
                            showTournament = true
                        } label: {
                            Label("Tournament", systemImage: "flag.checkered")
                                .font(.system(.headline, design: .rounded).weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(Theme.color(for: .mint).opacity(0.20)))
                                .foregroundStyle(Theme.color(for: .mint))
                        }
                    }

                    HStack(spacing: 12) {
                        Button {
                            showLeaderboard = true
                        } label: {
                            Label("Leaderboard", systemImage: "trophy.fill")
                                .font(.system(.headline, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Capsule().fill(Theme.color(for: .amber).opacity(0.18)))
                                .foregroundStyle(Theme.color(for: .amber))
                        }

                        Button {
                            showSettings = true
                        } label: {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .background(Circle().fill(.white.opacity(0.08)))
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $addSheet) {
            AddEditPlayerView(players: players, existing: nil)
        }
        .sheet(item: $editTarget) { player in
            AddEditPlayerView(players: players, existing: player)
        }
        .sheet(isPresented: $showLeaderboard) {
            LeaderboardView(players: players)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .fullScreenCover(isPresented: $showTournament) {
            TournamentFlowView(players: players) { showTournament = false }
        }
    }

    private func playerButton(_ player: Player) -> some View {
        VStack(spacing: 8) {
            PlayerAvatar(player: player, size: 84)
                .overlay(alignment: .topTrailing) {
                    Button {
                        editTarget = player
                    } label: {
                        Image(systemName: "pencil")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(6)
                            .background(Circle().fill(.black.opacity(0.55)))
                    }
                    .offset(x: 4, y: -4)
                }
            Text(player.name)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            players.setActive(player.id)
            onPlay()
        }
    }

    private var addButton: some View {
        Button {
            addSheet = true
        } label: {
            VStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 84, height: 84)
                    .background(Circle().fill(.white.opacity(0.06)))
                    .overlay(Circle().strokeBorder(.white.opacity(0.15), style: StrokeStyle(lineWidth: 2, dash: [5])))
                Text("Add")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Add / edit a player

struct AddEditPlayerView: View {
    var players: PlayerStore
    let existing: Player?

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var colorIndex: Int
    @State private var emoji: String

    init(players: PlayerStore, existing: Player?) {
        self.players = players
        self.existing = existing
        _name = State(initialValue: existing?.name ?? "")
        _colorIndex = State(initialValue: existing?.colorIndex ?? (players.players.count % Avatar.colorCount))
        _emoji = State(initialValue: existing?.emoji ?? Avatar.emojis[players.players.count % Avatar.emojis.count])
    }

    private let emojiColumns = [GridItem(.adaptive(minimum: 50), spacing: 10)]

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()
                ScrollView {
                    VStack(spacing: 26) {
                        PlayerAvatar(player: preview, size: 96)
                            .padding(.top, 12)

                        TextField("Name", text: $name)
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .multilineTextAlignment(.center)
                            .textInputAutocapitalization(.words)
                            .padding(.vertical, 12)
                            .padding(.horizontal, 18)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(.white.opacity(0.06)))
                            .padding(.horizontal, 24)

                        section("Colour") {
                            HStack(spacing: 12) {
                                ForEach(0..<Avatar.colorCount, id: \.self) { i in
                                    let color = Theme.color(for: BlockColor.allCases[i])
                                    Circle()
                                        .fill(color)
                                        .frame(width: 38, height: 38)
                                        .overlay(Circle().strokeBorder(.white, lineWidth: colorIndex == i ? 3 : 0))
                                        .onTapGesture { colorIndex = i }
                                }
                            }
                        }

                        section("Avatar") {
                            LazyVGrid(columns: emojiColumns, spacing: 10) {
                                ForEach(Avatar.emojis, id: \.self) { e in
                                    Text(e)
                                        .font(.system(size: 26))
                                        .frame(width: 50, height: 50)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(emoji == e ? Theme.color(for: BlockColor.allCases[colorIndex]).opacity(0.3) : .white.opacity(0.05))
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .strokeBorder(.white, lineWidth: emoji == e ? 2 : 0)
                                        )
                                        .onTapGesture { emoji = e }
                                }
                            }
                            .padding(.horizontal, 24)
                        }

                        if let existing, players.players.count > 1 {
                            Button(role: .destructive) {
                                players.delete(existing.id)
                                dismiss()
                            } label: {
                                Label("Delete Player", systemImage: "trash")
                                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            }
                            .padding(.top, 4)
                        }
                    }
                    .padding(.bottom, 30)
                }
            }
            .navigationTitle(existing == nil ? "New Player" : "Edit Player")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.bold)
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var preview: Player {
        Player(id: existing?.id ?? UUID(), name: name.isEmpty ? "Player" : name, colorIndex: colorIndex, emoji: emoji)
    }

    @ViewBuilder
    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 12) {
            Text(title.uppercased())
                .font(.caption.weight(.semibold))
                .kerning(1.2)
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func save() {
        if let existing {
            players.rename(existing.id, to: name)
            players.setAvatar(existing.id, colorIndex: colorIndex, emoji: emoji)
        } else {
            players.add(name: name, colorIndex: colorIndex, emoji: emoji)
        }
        dismiss()
    }
}

// MARK: - Leaderboard

struct LeaderboardView: View {
    var players: PlayerStore
    @Environment(\.dismiss) private var dismiss

    private let modes: [GameMode] = [.classic, .timeAttack, .daily, .bombBlitz]

    var body: some View {
        NavigationStack {
            List {
                ForEach(modes) { mode in
                    Section {
                        let ranked = players.players
                            .map { ($0, GameState.best(player: $0.id, mode: mode)) }
                            .sorted { $0.1 > $1.1 }
                        ForEach(Array(ranked.enumerated()), id: \.element.0.id) { index, entry in
                            row(rank: index, player: entry.0, score: entry.1)
                        }
                    } header: {
                        Label(mode == .daily ? "Daily Challenge · Today" : mode.title, systemImage: mode.icon)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Leaderboard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.bold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func row(rank: Int, player: Player, score: Int) -> some View {
        HStack(spacing: 12) {
            if rank == 0, score > 0 {
                Image(systemName: "crown.fill").foregroundStyle(Theme.color(for: .amber))
            } else {
                Text("\(rank + 1)")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18)
            }
            PlayerAvatar(player: player, size: 34)
            Text(player.name)
                .font(.system(.body, design: .rounded).weight(.semibold))
            Spacer()
            Text("\(score)")
                .font(.system(.body, design: .rounded).weight(.heavy))
                .foregroundStyle(.white)
                .contentTransition(.numericText(value: Double(score)))
        }
        .listRowBackground(Color.white.opacity(0.04))
    }
}
