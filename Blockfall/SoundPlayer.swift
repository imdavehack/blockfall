import AVFoundation

/// Plays short SFX from the bundle. Uses the `.ambient` audio session category
/// so effects respect the hardware mute switch and mix with (rather than
/// interrupt) any music or podcast the player already has going.
@MainActor
final class SoundPlayer {
    static let shared = SoundPlayer()

    /// Clips that ship in `Blockfall/Sounds/`.
    enum Clip: String, CaseIterable {
        case place, clear1, clear2, clear3, clear4, gameover
    }

    private var players: [Clip: AVAudioPlayer] = [:]
    private var sessionReady = false

    private init() {}

    /// Decode all clips up front so the first clear doesn't hitch.
    func preload() {
        guard players.isEmpty else { return }
        for clip in Clip.allCases {
            guard let url = Bundle.main.url(forResource: clip.rawValue, withExtension: "wav"),
                  let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            players[clip] = player
        }
    }

    func play(_ clip: Clip) {
        guard Settings.soundEnabled else { return }
        activateSession()
        if players.isEmpty { preload() }
        guard let player = players[clip] else { return }
        player.currentTime = 0
        player.play()
    }

    /// The clear clip whose brightness matches how many lines went at once.
    func clearClip(for lines: Int) -> Clip {
        switch max(1, lines) {
        case 1: return .clear1
        case 2: return .clear2
        case 3: return .clear3
        default: return .clear4
        }
    }

    private func activateSession() {
        guard !sessionReady else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)
        sessionReady = true
    }
}
