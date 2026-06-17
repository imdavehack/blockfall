import SwiftUI
import Observation

// MARK: - Setup result

/// The choices made on the tournament setup screen.
struct TournamentConfig {
    var players: [Player]
    var mode: GameMode
    /// Round length in seconds for Time Attack; `nil` for untimed modes.
    var roundTime: Int?
}

// MARK: - Tournament session

/// One pass-and-play tournament: each chosen player takes a turn at the same
/// mode on the shared device, and the highest score wins. Rounds are played
/// through an ephemeral `GameState`, so scores never touch saved bests.
@Observable
@MainActor
final class Tournament: Identifiable {
    let id = UUID()
    let participants: [Player]
    let mode: GameMode
    let roundTime: Int?

    /// Whose turn it is.
    private(set) var index = 0
    /// Which pass through the lineup we're on (1-based). Scores accumulate across rounds.
    private(set) var round = 1
    private(set) var scores: [UUID: Int] = [:]
    /// The score the player who just finished posted — shown on the next handoff.
    private(set) var lastScore: Int?
    private(set) var lastPlayer: Player?
    private(set) var phase: Phase = .handoff

    enum Phase { case handoff, playing, results }

    init(config: TournamentConfig) {
        participants = config.players
        mode = config.mode
        roundTime = config.roundTime
    }

    var current: Player { participants[min(index, participants.count - 1)] }
    var roundLabel: String { "Round \(round) · Turn \(index + 1)/\(participants.count)" }

    /// Players ranked high-to-low, ties broken by play order.
    var standings: [(player: Player, score: Int)] {
        participants
            .enumerated()
            .map { ($0.element, scores[$0.element.id] ?? 0, $0.offset) }
            .sorted { $0.1 != $1.1 ? $0.1 > $1.1 : $0.2 < $1.2 }
            .map { ($0.0, $0.1) }
    }

    var winner: Player? { standings.first?.player }

    func startRound() { phase = .playing }

    /// Record the finishing player's score and advance to the next handoff,
    /// or to the results once everyone has played.
    func finishRound(score: Int) {
        let finisher = current
        scores[finisher.id, default: 0] += score
        lastScore = score
        lastPlayer = finisher
        if index + 1 < participants.count {
            index += 1
            phase = .handoff
        } else {
            phase = .results
        }
    }

    /// Play another round with the same lineup, carrying every score forward.
    func nextRound() {
        round += 1
        index = 0
        lastScore = nil
        lastPlayer = nil
        phase = .handoff
    }

    /// Start a brand-new tournament with the same lineup — scores back to zero.
    func reset() {
        round = 1
        index = 0
        scores = [:]
        lastScore = nil
        lastPlayer = nil
        phase = .handoff
    }
}

// MARK: - Time formatting

extension Int {
    /// Seconds rendered as `m:ss` for the tournament clock labels.
    var asClock: String { String(format: "%d:%02d", self / 60, self % 60) }
}
