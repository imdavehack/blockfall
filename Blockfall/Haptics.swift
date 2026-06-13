import UIKit

@MainActor
enum Haptics {
    private static let pickUpGenerator = UIImpactFeedbackGenerator(style: .light)
    private static let placeGenerator = UIImpactFeedbackGenerator(style: .rigid)
    private static let notifyGenerator = UINotificationFeedbackGenerator()

    static func pickUp() {
        pickUpGenerator.impactOccurred(intensity: 0.7)
    }

    static func place() {
        placeGenerator.impactOccurred()
    }

    static func clear() {
        notifyGenerator.notificationOccurred(.success)
    }

    static func gameOver() {
        notifyGenerator.notificationOccurred(.error)
    }
}
