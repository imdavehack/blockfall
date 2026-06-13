import Foundation

// MARK: - Game modes

enum GameMode: String, CaseIterable, Identifiable, Codable {
    case classic
    case timeAttack
    case daily
    case puzzle
    case bombBlitz

    var id: String { rawValue }

    var title: String {
        switch self {
        case .classic: return "Classic"
        case .timeAttack: return "Time Attack"
        case .daily: return "Daily Challenge"
        case .puzzle: return "Puzzle"
        case .bombBlitz: return "Bomb Blitz"
        }
    }

    var blurb: String {
        switch self {
        case .classic: return "Endless. Play until nothing fits."
        case .timeAttack: return "Score as high as you can in 90 seconds."
        case .daily: return "Same pieces for everyone, once a day."
        case .puzzle: return "Clear a stacked board within a move limit."
        case .bombBlitz: return "Defuse bombs before their countdown hits zero."
        }
    }

    var icon: String {
        switch self {
        case .classic: return "infinity"
        case .timeAttack: return "timer"
        case .daily: return "calendar"
        case .puzzle: return "puzzlepiece.fill"
        case .bombBlitz: return "flame.fill"
        }
    }

    /// Every mode is wired up.
    var isAvailable: Bool { true }

    /// Seconds on the clock, or nil for untimed modes.
    var timeLimit: Int? {
        self == .timeAttack ? 90 : nil
    }
}

// MARK: - Seedable RNG (SplitMix64)

/// A deterministic generator so the Daily Challenge deals the same pieces to
/// everyone on a given day. Its whole state is one UInt64, so it round-trips
/// cleanly through the saved-game snapshot.
struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) {
        // Avoid an all-zero state producing a degenerate stream.
        state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    /// Restore an exact in-flight state (used when reloading a saved Daily run).
    init(state: UInt64) {
        self.state = state
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

/// One generator type the engine can hold regardless of mode, so its state can
/// be persisted when it matters (Daily) and ignored when it doesn't (the rest).
enum GameRNG: RandomNumberGenerator {
    case system(SystemRandomNumberGenerator)
    case seeded(SeededGenerator)

    mutating func next() -> UInt64 {
        switch self {
        case .system(var g):
            let v = g.next(); self = .system(g); return v
        case .seeded(var g):
            let v = g.next(); self = .seeded(g); return v
        }
    }

    /// The persistable state, present only for the seeded (Daily) generator.
    var seededState: UInt64? {
        if case .seeded(let g) = self { return g.state }
        return nil
    }
}

// MARK: - Daily seed helpers

enum DailySeed {
    /// A stable yyyymmdd integer for the given day in the user's calendar.
    static func seed(for date: Date) -> UInt64 {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let y = UInt64(comps.year ?? 2000)
        let m = UInt64(comps.month ?? 1)
        let d = UInt64(comps.day ?? 1)
        return y * 10_000 + m * 100 + d
    }

    /// A "2026-06-13" key for per-day best-score storage.
    static func key(for date: Date) -> String {
        String(format: "%llu", seed(for: date))
    }
}
