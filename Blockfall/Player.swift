import SwiftUI
import Observation

// MARK: - Player

struct Player: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var name: String
    var colorIndex: Int
    var emoji: String

    var color: BlockColor {
        let all = BlockColor.allCases
        let i = ((colorIndex % all.count) + all.count) % all.count
        return all[i]
    }
}

enum Avatar {
    static let emojis = ["🦊", "🐼", "🐸", "🦄", "🐱", "🐶", "🦖", "🐙", "🦉", "🐝", "🐢", "🦋", "🐰", "🐯", "🐨", "🐵"]
    static var colorCount: Int { BlockColor.allCases.count }
}

// MARK: - Player store

@Observable
@MainActor
final class PlayerStore {
    private(set) var players: [Player]
    private(set) var activeID: UUID?

    private static let playersKey = "blockfall.players"
    private static let activeKey = "blockfall.activePlayer"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.playersKey),
           let decoded = try? JSONDecoder().decode([Player].self, from: data) {
            players = decoded
        } else {
            players = []
        }
        if let raw = UserDefaults.standard.string(forKey: Self.activeKey) {
            activeID = UUID(uuidString: raw)
        }
        if let id = activeID, !players.contains(where: { $0.id == id }) {
            activeID = players.first?.id
        }
    }

    var activePlayer: Player? {
        if let id = activeID, let match = players.first(where: { $0.id == id }) {
            return match
        }
        return players.first
    }

    func setActive(_ id: UUID) {
        activeID = id
        UserDefaults.standard.set(id.uuidString, forKey: Self.activeKey)
    }

    @discardableResult
    func add(name: String, colorIndex: Int, emoji: String) -> Player {
        let isFirst = players.isEmpty
        let player = Player(
            id: UUID(),
            name: name.trimmingCharacters(in: .whitespaces).isEmpty ? "Player \(players.count + 1)" : name,
            colorIndex: colorIndex,
            emoji: emoji
        )
        players.append(player)
        persist()
        if isFirst {
            // First profile inherits the single-player high scores from before profiles existed.
            GameState.migrateLegacy(into: player.id)
        }
        setActive(player.id)
        return player
    }

    func rename(_ id: UUID, to name: String) {
        update(id) { $0.name = name.trimmingCharacters(in: .whitespaces).isEmpty ? $0.name : name }
    }

    func setAvatar(_ id: UUID, colorIndex: Int, emoji: String) {
        update(id) { $0.colorIndex = colorIndex; $0.emoji = emoji }
    }

    func delete(_ id: UUID) {
        players.removeAll { $0.id == id }
        GameState.clearData(for: id)
        if activeID == id {
            activeID = players.first?.id
            UserDefaults.standard.set(activeID?.uuidString, forKey: Self.activeKey)
        }
        persist()
    }

    private func update(_ id: UUID, _ change: (inout Player) -> Void) {
        guard let i = players.firstIndex(where: { $0.id == id }) else { return }
        change(&players[i])
        persist()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(players) {
            UserDefaults.standard.set(data, forKey: Self.playersKey)
        }
    }
}
