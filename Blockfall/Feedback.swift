import Foundation

/// One entry point per game event, firing the matching haptic and sound
/// together. Each engine independently honours its own on/off setting, so
/// these stay safe to call regardless of what the player has enabled.
@MainActor
enum Feedback {
    static func pickUp() {
        Haptics.pickUp()
    }

    static func lineReady() {
        Haptics.lineReady()
    }

    /// A firm cue the instant the clock drops to ten seconds remaining.
    static func timeWarning() {
        Haptics.timeWarning()
    }

    /// A light tick for each of the final few seconds on the clock.
    static func timeTick() {
        Haptics.timeTick()
    }

    static func place() {
        Haptics.place()
        SoundPlayer.shared.play(.place)
    }

    /// Scales both the haptic burst and the clip brightness with line count.
    static func lineClear(_ lines: Int) {
        Haptics.lineClear(lines)
        SoundPlayer.shared.play(SoundPlayer.shared.clearClip(for: lines))
    }

    /// The board was swept completely empty — the biggest moment in the game.
    static func boardClear() {
        Haptics.lineClear(4)
        SoundPlayer.shared.play(.clear4)
    }

    static func puzzleWin() {
        Haptics.lineClear(4)
        SoundPlayer.shared.play(.clear4)
    }

    static func gameOver() {
        Haptics.gameOver()
        SoundPlayer.shared.play(.gameover)
    }

    /// A bomb detonating. The heavy haptic lands first; `gameOver()` follows
    /// right after with the game-over clip.
    static func bombExplode() {
        Haptics.bombExplode()
    }
}
