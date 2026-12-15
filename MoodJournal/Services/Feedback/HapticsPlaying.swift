import UIKit

/// What the user should feel. Views ask for an event, never for a specific generator (ADR 007).
enum HapticEvent: Equatable {
    case success
    case selection
    case lightImpact
}

protocol HapticsPlaying: AnyObject {
    func play(_ event: HapticEvent)
}

/// Real haptics. Generators are tied to a view (iOS 17.5+) and re-prepared after every use.
final class UIKitHaptics: HapticsPlaying {
    private let notification: UINotificationFeedbackGenerator
    private let selection: UISelectionFeedbackGenerator
    private let impact: UIImpactFeedbackGenerator

    init(view: UIView) {
        notification = UINotificationFeedbackGenerator(view: view)
        selection = UISelectionFeedbackGenerator(view: view)
        impact = UIImpactFeedbackGenerator(style: .light, view: view)
        notification.prepare()
        selection.prepare()
        impact.prepare()
    }

    deinit { Lifecycle.logDeinit(self) }

    func play(_ event: HapticEvent) {
        switch event {
        case .success:
            notification.notificationOccurred(.success)
            notification.prepare()
        case .selection:
            selection.selectionChanged()
            selection.prepare()
        case .lightImpact:
            impact.impactOccurred()
            impact.prepare()
        }
    }
}
