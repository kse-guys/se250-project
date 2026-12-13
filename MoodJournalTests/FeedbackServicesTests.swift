import Combine
import CoreMotion
import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class FeedbackServicesTests: XCTestCase {
    func testTiltDeadBandIgnoresTinyChanges() {
        let previous = CGVector(dx: 0.2, dy: -0.4)

        XCTAssertTrue(CoreMotionTiltProvider.shouldEmit(previous: nil, next: previous), "first sample always emits")
        XCTAssertFalse(CoreMotionTiltProvider.shouldEmit(previous: previous, next: CGVector(dx: 0.24, dy: -0.43)))
        XCTAssertFalse(CoreMotionTiltProvider.shouldEmit(previous: previous, next: previous))
        XCTAssertTrue(CoreMotionTiltProvider.shouldEmit(previous: previous, next: CGVector(dx: 0.26, dy: -0.4)))
        XCTAssertTrue(CoreMotionTiltProvider.shouldEmit(previous: previous, next: CGVector(dx: 0.2, dy: -0.46)))
    }

    func testPortraitMapping() {
        XCTAssertEqual(CoreMotionTiltProvider.vector(x: 0.3, y: -0.9), CGVector(dx: 0.3, dy: 0.9))
        XCTAssertEqual(CoreMotionTiltProvider.vector(x: -0.5, y: 0.25), CGVector(dx: -0.5, dy: -0.25))
    }

    func testNoTiltProviderNeverEmits() {
        let sut = NoTiltProvider()
        var received: [CGVector] = []
        let cancellable = sut.gravity.sink { received.append($0) }

        sut.start()
        sut.stop()

        XCTAssertTrue(received.isEmpty)
        cancellable.cancel()
    }

    func testSystemMotionPreferencesReadsCurrentValue() {
        let sut = SystemMotionPreferences()

        XCTAssertEqual(sut.isReduceMotionEnabled, UIAccessibility.isReduceMotionEnabled)
    }
}
