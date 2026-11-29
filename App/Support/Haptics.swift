import UIKit

/// Haptics are the only feedback channel that works without looking at the screen,
/// which is exactly what a touch-typing trainer needs.
enum Haptics {
    @MainActor
    static func key() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.6)
    }

    @MainActor
    static func keyHold() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.8)
    }

    @MainActor
    static func correct() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.5)
    }

    @MainActor
    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }

    @MainActor
    static func passComplete() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    @MainActor
    static func mastered() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 1)
    }
}
