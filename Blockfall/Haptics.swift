import UIKit

@MainActor
enum Haptics {
    private static let pickUpGenerator = UIImpactFeedbackGenerator(style: .light)
    private static let placeGenerator = UIImpactFeedbackGenerator(style: .rigid)
    private static let lineReadyGenerator = UIImpactFeedbackGenerator(style: .soft)
    private static let comboGenerator = UIImpactFeedbackGenerator(style: .medium)
    private static let bigGenerator = UIImpactFeedbackGenerator(style: .heavy)
    private static let notifyGenerator = UINotificationFeedbackGenerator()

    static func pickUp() {
        guard Settings.hapticsEnabled else { return }
        pickUpGenerator.impactOccurred(intensity: 0.7)
    }

    /// A gentle tick the moment a hovered piece lines up to clear a row/column.
    static func lineReady() {
        guard Settings.hapticsEnabled else { return }
        lineReadyGenerator.impactOccurred(intensity: 0.55)
    }

    /// A firm warning when the clock drops to ten seconds left.
    static func timeWarning() {
        guard Settings.hapticsEnabled else { return }
        notifyGenerator.notificationOccurred(.warning)
    }

    /// A light tick for each of the final few seconds.
    static func timeTick() {
        guard Settings.hapticsEnabled else { return }
        pickUpGenerator.impactOccurred(intensity: 0.6)
    }

    static func place() {
        guard Settings.hapticsEnabled else { return }
        placeGenerator.impactOccurred()
    }

    /// A burst that grows with the number of lines cleared at once: a single
    /// solid tap for one line, escalating into a multi-tap "combo" roll capped
    /// by a success flourish on a four-line clear.
    static func lineClear(_ lines: Int) {
        guard Settings.hapticsEnabled else { return }
        let count = max(1, min(lines, 4))
        Task { @MainActor in
            for i in 0..<count {
                let intensity = min(1.0, 0.65 + 0.12 * Double(i))
                let generator = i >= 3 ? bigGenerator : comboGenerator
                generator.prepare()
                generator.impactOccurred(intensity: CGFloat(intensity))
                if i < count - 1 {
                    try? await Task.sleep(for: .milliseconds(75))
                }
            }
            if count >= 4 {
                notifyGenerator.notificationOccurred(.success)
            }
        }
    }

    static func gameOver() {
        guard Settings.hapticsEnabled else { return }
        notifyGenerator.notificationOccurred(.error)
    }

    /// A bomb going off: a heavy double thump that lands harder than a normal
    /// game over, capped by the error notification.
    static func bombExplode() {
        guard Settings.hapticsEnabled else { return }
        Task { @MainActor in
            bigGenerator.prepare()
            bigGenerator.impactOccurred(intensity: 1.0)
            try? await Task.sleep(for: .milliseconds(55))
            bigGenerator.impactOccurred(intensity: 0.85)
        }
    }
}
