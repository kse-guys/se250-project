import Combine
import CoreMotion
import UIKit

/// Device tilt as a gravity vector in UIKit coordinates (ADR 007).
protocol TiltProviding: AnyObject {
    var gravity: AnyPublisher<CGVector, Never> { get }
    func start()
    func stop()
}

final class CoreMotionTiltProvider: TiltProviding {
    private static let deadBand: CGFloat = 0.05
    private static let updateInterval: TimeInterval = 1.0 / 30.0

    private let manager: CMMotionManager
    private let subject = PassthroughSubject<CGVector, Never>()
    private var lastEmitted: CGVector?
    private var isRunning = false

    init(manager: CMMotionManager) {
        self.manager = manager
    }

    deinit {
        manager.stopDeviceMotionUpdates()
        Lifecycle.logDeinit(self)
    }

    var gravity: AnyPublisher<CGVector, Never> { subject.eraseToAnyPublisher() }

    /// CoreMotion gravity (portrait) to UIKit: x stays, y flips because UIKit's y points down.
    static func vector(x: Double, y: Double) -> CGVector {
        CGVector(dx: x, dy: -y)
    }

    /// Drops jitter: emit the first sample, then only changes bigger than the dead-band.
    static func shouldEmit(previous: CGVector?, next: CGVector) -> Bool {
        guard let previous else { return true }
        return abs(next.dx - previous.dx) > deadBand || abs(next.dy - previous.dy) > deadBand
    }

    func start() {
        guard !isRunning, manager.isDeviceMotionAvailable else { return }
        isRunning = true
        lastEmitted = nil
        manager.deviceMotionUpdateInterval = Self.updateInterval
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let gravity = motion?.gravity else { return }
            let next = Self.vector(x: gravity.x, y: gravity.y)
            guard Self.shouldEmit(previous: lastEmitted, next: next) else { return }
            lastEmitted = next
            subject.send(next)
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        manager.stopDeviceMotionUpdates()
    }
}

/// Tilt source for UI tests and devices without motion: never emits.
/// `nonisolated` on purpose: Xcode 26.3 (CI) crashes when releasing a MainActor class with no
/// stored properties in tests ("pointer being freed was not allocated") — same toolchain bug and
/// fix as `NoWeatherProvider` (team ADR 006). It has no state to protect.
nonisolated final class NoTiltProvider: TiltProviding {
    var gravity: AnyPublisher<CGVector, Never> { Empty().eraseToAnyPublisher() }
    func start() {}
    func stop() {}
}
