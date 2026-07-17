import SwiftUI

@main
struct BlockfallApp: App {
    init() {
        Self.migrateScoreScale()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }

    /// Scoring was scaled up 25× when the big-numbers update shipped. Bring
    /// every stored best along so old records stay meaningful. Runs once.
    private static func migrateScoreScale() {
        let defaults = UserDefaults.standard
        let flag = "octofill.scores.v2"
        guard !defaults.bool(forKey: flag) else { return }
        for (key, value) in defaults.dictionaryRepresentation()
        where key.hasPrefix("blockfall.") && key.contains("best") {
            if let old = value as? Int {
                defaults.set(old * Scoring.scale, forKey: key)
            }
        }
        defaults.set(true, forKey: flag)
    }
}

struct RootView: View {
    @State private var players = PlayerStore()
    @State private var picking = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            if players.players.isEmpty {
                AddEditPlayerView(players: players, existing: nil)
            } else if let active = players.activePlayer {
                GameView(players: players, player: active) {
                    picking = true
                }
                .id(active.id)
            }
        }
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $picking) {
            ProfilesScreen(players: players) { picking = false }
        }
        .task {
            SoundPlayer.shared.preload()
            // On a shared device, ask who's playing whenever more than one
            // profile exists.
            if players.players.count >= 2 { picking = true }
        }
    }
}
