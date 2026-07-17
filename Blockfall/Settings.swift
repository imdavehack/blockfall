import Foundation

/// Device-wide feedback preferences. Stored globally rather than per-player —
/// haptics and sound are a comfort/hardware choice, not tied to a profile.
enum SettingsKey {
    static let haptics = "blockfall.settings.haptics"
    static let sound = "blockfall.settings.sound"
    /// The active tile theme. Board clears advance it; Settings can jump to
    /// any theme directly. Shared with `GameState`.
    static let themeIndex = "octofill.theme.index"
}

enum Settings {
    /// Both default on when unset, matching the `@AppStorage` defaults in the UI.
    static var hapticsEnabled: Bool {
        UserDefaults.standard.object(forKey: SettingsKey.haptics) as? Bool ?? true
    }

    static var soundEnabled: Bool {
        UserDefaults.standard.object(forKey: SettingsKey.sound) as? Bool ?? true
    }
}
