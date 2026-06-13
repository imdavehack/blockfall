import SwiftUI

@main
struct BlockfallApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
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
