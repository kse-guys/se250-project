import Combine
import UIKit

/// The user's Reduce Motion setting. Animations ask here instead of reading `UIAccessibility` (ADR 007).
protocol MotionPreferences: AnyObject {
    var isReduceMotionEnabled: Bool { get }
    /// Emits the new value whenever the user flips the setting.
    var changes: AnyPublisher<Bool, Never> { get }
}

final class SystemMotionPreferences: MotionPreferences {
    var isReduceMotionEnabled: Bool { UIAccessibility.isReduceMotionEnabled }

    var changes: AnyPublisher<Bool, Never> {
        NotificationCenter.default
            .publisher(for: UIAccessibility.reduceMotionStatusDidChangeNotification)
            .map { _ in UIAccessibility.isReduceMotionEnabled }
            .eraseToAnyPublisher()
    }

    deinit { Lifecycle.logDeinit(self) }
}
