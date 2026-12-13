import Combine
import UIKit
@testable import MoodJournal

/// Records every haptic event so a test can assert what the user would have felt.
@MainActor
final class SpyHaptics: HapticsPlaying {
    private(set) var events: [HapticEvent] = []

    func play(_ event: HapticEvent) {
        events.append(event)
    }
}

/// Reduce Motion fixed by the test. Change `reduceMotion` to simulate the user flipping the setting.
@MainActor
final class FixedMotionPreferences: MotionPreferences {
    private let subject: CurrentValueSubject<Bool, Never>

    init(reduceMotion: Bool) {
        subject = CurrentValueSubject(reduceMotion)
    }

    var reduceMotion: Bool {
        get { subject.value }
        set { subject.send(newValue) }
    }

    var isReduceMotionEnabled: Bool { subject.value }

    var changes: AnyPublisher<Bool, Never> {
        subject.dropFirst().eraseToAnyPublisher()
    }
}

/// Tilt source driven by the test: `send(_:)` pushes a gravity vector, `isRunning` shows start/stop.
@MainActor
final class FakeTiltProvider: TiltProviding {
    private let subject = PassthroughSubject<CGVector, Never>()
    private(set) var isRunning = false

    var gravity: AnyPublisher<CGVector, Never> { subject.eraseToAnyPublisher() }

    func start() { isRunning = true }
    func stop() { isRunning = false }

    func send(_ vector: CGVector) {
        subject.send(vector)
    }
}
