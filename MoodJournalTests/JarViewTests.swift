import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class JarViewTests: XCTestCase {
    private var window: UIWindow!
    private var sut: JarView!

    override func setUpWithError() throws {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first,
            "the test host has no window scene"
        )
        window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 360, height: 300)
        sut = JarView(frame: window.bounds)
        window.addSubview(sut)
        window.makeKeyAndVisible()
        sut.layoutIfNeeded()
    }

    override func tearDownWithError() throws {
        sut.removeFromSuperview()
        window.isHidden = true
        sut = nil
        window = nil
    }

    // MARK: - Helpers

    private func ball(_ mood: MoodLevel, id: UUID = UUID()) -> JarBall {
        JarBall(id: id, mood: mood)
    }

    private func insert(_ balls: [JarBall], reduceMotion: Bool = false) {
        sut.apply(JarUpdate(inserted: balls, removed: [], changed: [], isInitial: false), reduceMotion: reduceMotion)
    }

    // MARK: - Initial placement

    func testInitialUpdatePlacesBallsWithoutPhysics() {
        let balls = [ball(.good), ball(.bad), ball(.great)]

        sut.apply(JarUpdate(inserted: [], removed: [], changed: [], isInitial: true), reduceMotion: false)
        sut.setBalls(balls)

        XCTAssertEqual(Set(sut.ballViews.keys), Set(balls.map(\.id)))
        XCTAssertFalse(sut.isPhysicsActive)
        for (index, jarBall) in balls.enumerated() {
            let view = sut.ballViews[jarBall.id]
            XCTAssertEqual(view?.mood, jarBall.mood)
            XCTAssertEqual(view?.center, sut.geometry.restingSlot(index: index, ballDiameter: JarView.ballDiameter))
        }
    }

    func testSetBallsReplacesPreviousBalls() {
        insert([ball(.awful)])
        let replacement = [ball(.okay)]

        sut.setBalls(replacement)

        XCTAssertEqual(Array(sut.ballViews.keys), replacement.map(\.id))
        XCTAssertFalse(sut.isPhysicsActive, "a bulk re-place stops the physics")
    }

    func testSetBallsBeforeLayoutPlacesThemOnceTheJarHasASize() {
        let jar = JarView(frame: .zero)
        let balls = [ball(.good), ball(.bad)]
        jar.setBalls(balls)

        jar.frame = CGRect(x: 0, y: 0, width: 360, height: 300)
        jar.layoutIfNeeded()

        XCTAssertEqual(jar.ballViews[balls[1].id]?.center, jar.geometry.restingSlot(index: 1, ballDiameter: JarView.ballDiameter))
    }

    // MARK: - Insert

    func testInsertAddsBallToPhysics() throws {
        let jarBall = ball(.good)

        insert([jarBall])

        let view = try XCTUnwrap(sut.ballViews[jarBall.id])
        XCTAssertTrue(sut.isPhysicsActive)
        XCTAssertLessThan(view.center.y, sut.geometry.mouth.minY, "a dropped ball starts above the mouth")
        XCTAssertTrue(view.isDescendant(of: sut))
    }

    func testInsertWithReduceMotionAddsNoPhysics() throws {
        let jarBall = ball(.good)

        insert([jarBall], reduceMotion: true)

        let view = try XCTUnwrap(sut.ballViews[jarBall.id])
        XCTAssertFalse(sut.isPhysicsActive)
        XCTAssertEqual(view.center, sut.geometry.restingSlot(index: 0, ballDiameter: JarView.ballDiameter))
    }

    func testReduceMotionInsertTakesTheNextFreeSlot() throws {
        let first = ball(.good), second = ball(.bad)

        insert([first], reduceMotion: true)
        insert([second], reduceMotion: true)

        let view = try XCTUnwrap(sut.ballViews[second.id])
        XCTAssertEqual(view.center, sut.geometry.restingSlot(index: 1, ballDiameter: JarView.ballDiameter))
    }

    func testInsertOfExistingIdIsTreatedAsChange() {
        let id = UUID()
        insert([ball(.good, id: id)], reduceMotion: true)

        insert([ball(.awful, id: id)], reduceMotion: true)

        XCTAssertEqual(sut.ballViews.count, 1)
        XCTAssertEqual(sut.ballViews[id]?.mood, .awful)
    }

    func testDroppedBallsSettleInsideJar() {
        dropBallsAndAssertTheySettleInside(count: 12)
    }

    func testFullJarSettlesBelowRimAtMinimumHeight() {
        window.frame = CGRect(x: 0, y: 0, width: 360, height: JarView.minimumHeight)
        sut.frame = window.bounds
        sut.layoutIfNeeded()

        dropBallsAndAssertTheySettleInside(count: 24)
    }

    func testBallsDroppedOneAtATimeDoNotStackIntoATower() {
        let diameter = JarView.ballDiameter
        var nudges: [CGFloat] = [0.6, -0.3, 0.9, -0.8, 0.1]
        sut.randomUnit = { nudges.isEmpty ? 0.5 : nudges.removeFirst() }
        for index in 0..<5 {
            let settled = expectation(description: "ball \(index) settles")
            settled.assertForOverFulfill = false
            sut.onSettle = { settled.fulfill() }
            insert([ball(MoodLevel.allCases[index])])
            wait(for: [settled], timeout: 10)
        }

        let centers = sut.ballViews.values.map(\.center)
        for center in centers {
            let sameColumn = centers.filter { abs($0.x - center.x) < 0.25 * diameter }.count
            XCTAssertLessThan(sameColumn, 3, "balls form a tower at x = \(center.x): \(centers)")
        }
        let floorRow = sut.geometry.restingSlot(index: 0, ballDiameter: diameter).y
        let highest = centers.map(\.y).min() ?? floorRow
        XCTAssertLessThanOrEqual(floorRow - highest, 2 * diameter, "the pile is too tall: \(centers)")
    }

    func testDroppedBallIsNudgedSidewaysOffTheCentreLane() throws {
        sut.randomUnit = { -1 }
        let jarBall = ball(.good)

        insert([jarBall])

        let view = try XCTUnwrap(sut.ballViews[jarBall.id])
        let centreLane = sut.geometry.spawnPoint(index: 0, ballDiameter: JarView.ballDiameter)
        XCTAssertEqual(view.center.x, centreLane.x - 0.35 * JarView.ballDiameter, accuracy: 0.01)
        XCTAssertEqual(view.center.y, centreLane.y, accuracy: 0.01)
        XCTAssertLessThan(view.center.y + JarView.ballDiameter / 2, sut.geometry.mouth.minY, "still above the mouth")
    }

    /// Drops `count` balls one by one with physics, waits for the animator to pause, then checks
    /// that every ball lies inside the glass and none sticks out of the mouth.
    private func dropBallsAndAssertTheySettleInside(count: Int, file: StaticString = #filePath, line: UInt = #line) {
        let settled = expectation(description: "the animator pauses once every ball rests")
        settled.assertForOverFulfill = false
        sut.onSettle = { settled.fulfill() }

        for index in 0..<count {
            insert([ball(MoodLevel.allCases[index % 5])])
        }
        wait(for: [settled], timeout: 10)

        let radius = JarView.ballDiameter / 2
        let inside = sut.geometry.body.insetBy(dx: radius - 1, dy: radius - 1)
        XCTAssertEqual(sut.ballViews.count, count, file: file, line: line)
        XCTAssertFalse(sut.isPhysicsActive, "a settled pile switches physics off", file: file, line: line)
        for view in sut.ballViews.values {
            XCTAssertTrue(inside.contains(view.center), "ball at \(view.center) escaped the jar \(inside)", file: file, line: line)
        }
    }

    // MARK: - Remove and change

    func testRemovedBallIsRemovedAfterAnimation() throws {
        let jarBall = ball(.bad)
        insert([jarBall])
        let view = try XCTUnwrap(sut.ballViews[jarBall.id])
        let removed = expectation(description: "removal animation finished")
        sut.onBallRemoved = { id in
            XCTAssertEqual(id, jarBall.id)
            removed.fulfill()
        }

        sut.apply(JarUpdate(inserted: [], removed: [jarBall.id], changed: [], isInitial: false), reduceMotion: false)

        XCTAssertNil(sut.ballViews[jarBall.id], "the jar forgets the ball at once")
        wait(for: [removed], timeout: 2)
        XCTAssertNil(view.superview)
    }

    func testRemovingBottomBallsFromSettledPileLetsTheOthersFall() {
        let balls = (0..<6).map { _ in ball(.good) }
        sut.setBalls(balls)   // 4 on the floor, 2 on top of them, physics off
        let settled = expectation(description: "the remaining balls settle")
        settled.assertForOverFulfill = false
        sut.onSettle = { settled.fulfill() }

        sut.apply(JarUpdate(inserted: [], removed: balls.prefix(4).map(\.id), changed: [], isInitial: false),
                  reduceMotion: false)
        wait(for: [settled], timeout: 10)

        let floorRow = sut.geometry.restingSlot(index: 0, ballDiameter: JarView.ballDiameter).y
        for jarBall in balls.suffix(2) {
            let y = sut.ballViews[jarBall.id]?.center.y ?? 0
            XCTAssertEqual(y, floorRow, accuracy: 4, "a ball still floats over the removed ones")
        }
    }

    func testRemovingWithReduceMotionReplacesRemainingBallsAtRest() {
        let balls = (0..<6).map { _ in ball(.good) }
        sut.setBalls(balls)

        sut.apply(JarUpdate(inserted: [], removed: balls.prefix(4).map(\.id), changed: [], isInitial: false),
                  reduceMotion: true)

        XCTAssertFalse(sut.isPhysicsActive)
        XCTAssertEqual(sut.ballViews[balls[4].id]?.center, sut.geometry.restingSlot(index: 0, ballDiameter: JarView.ballDiameter))
        XCTAssertEqual(sut.ballViews[balls[5].id]?.center, sut.geometry.restingSlot(index: 1, ballDiameter: JarView.ballDiameter))
    }

    func testInsertCancelsAPendingFreeze() {
        insert([ball(.good)])
        sut.scheduleFreeze()   // the pile was judged at rest; the freeze waits for the main queue

        insert([ball(.bad)])
        let drained = expectation(description: "main queue drained")
        DispatchQueue.main.async { drained.fulfill() }
        wait(for: [drained], timeout: 1)

        XCTAssertTrue(sut.isPhysicsActive, "the just-dropped ball must keep falling")
    }

    func testChangedBallTakesNewMood() {
        let id = UUID()
        insert([ball(.bad, id: id)], reduceMotion: true)

        sut.apply(JarUpdate(inserted: [], removed: [], changed: [ball(.great, id: id)], isInitial: false), reduceMotion: false)

        XCTAssertEqual(sut.ballViews[id]?.mood, .great)
    }

    // MARK: - Shimmer and Reduce Motion

    func testRestingBallsShimmer() {
        sut.apply(JarUpdate(inserted: [], removed: [], changed: [], isInitial: true), reduceMotion: false)
        sut.setBalls([ball(.good), ball(.bad)])

        XCTAssertEqual(sut.ballViews.values.map(\.isShimmering), [true, true])
    }

    func testFallingBallShimmersOnlyOnceThePileSettles() throws {
        let jarBall = ball(.great)
        let settled = expectation(description: "the pile settles")
        settled.assertForOverFulfill = false
        sut.onSettle = { settled.fulfill() }

        insert([jarBall])
        let view = try XCTUnwrap(sut.ballViews[jarBall.id])
        XCTAssertFalse(view.isShimmering, "a falling ball does not shimmer")

        wait(for: [settled], timeout: 10)
        XCTAssertTrue(view.isShimmering)
    }

    func testShimmerOffWithReduceMotion() {
        sut.apply(JarUpdate(inserted: [], removed: [], changed: [], isInitial: true), reduceMotion: true)
        sut.setBalls([ball(.good), ball(.bad)])
        insert([ball(.great)], reduceMotion: true)

        XCTAssertFalse(sut.isPhysicsActive, "Reduce Motion: no physics")
        XCTAssertEqual(sut.ballViews.count, 3)
        XCTAssertTrue(sut.ballViews.values.allSatisfy { !$0.isShimmering }, "Reduce Motion: no shimmer")
    }

    func testTurningReduceMotionOnStopsTheShimmer() {
        sut.setBalls([ball(.good), ball(.bad)])

        sut.apply(JarUpdate(inserted: [], removed: [], changed: [], isInitial: false), reduceMotion: true)

        XCTAssertTrue(sut.ballViews.values.allSatisfy { !$0.isShimmering })
    }

    // MARK: - Tilt

    func testTiltNeverPointsGravityOutOfTheMouth() {
        sut.setTilt(CGVector(dx: 0.3, dy: -1))

        XCTAssertGreaterThan(sut.gravityDirection.dy, 0, "upside-down still pulls balls to the bottom")
        XCTAssertGreaterThan(sut.gravityDirection.dx, 0, "balls roll toward the low side")
    }

    // MARK: - Accessibility

    func testAccessibilityLabelListsMoods() {
        XCTAssertEqual(sut.accessibilityIdentifier, "today.jar")
        XCTAssertTrue(sut.isAccessibilityElement)
        XCTAssertEqual(sut.accessibilityLabel, "Today, no entries yet")

        sut.setBalls([ball(.good), ball(.bad)])
        insert([ball(.great)], reduceMotion: true)

        XCTAssertEqual(sut.accessibilityLabel, "Today, 3 entries: Good, Bad, Great")
    }

    func testJarLeavesALabelItDoesNotOwnAlone() {
        sut.ownsAccessibilityLabel = false
        sut.accessibilityLabel = "Today, 30 entries: Good, and 6 more"

        sut.setBalls([ball(.good)])
        insert([ball(.great)], reduceMotion: true)

        XCTAssertEqual(sut.accessibilityLabel, "Today, 30 entries: Good, and 6 more")
    }

    func testAccessibilityLabelUsesSingularForOneEntry() {
        sut.setBalls([ball(.okay)])

        XCTAssertEqual(sut.accessibilityLabel, "Today, 1 entry: Okay")
    }

    // MARK: - Memory

    func testJarViewIsDeallocatedAfterUpdates() {
        let host = window!
        assertDeallocated({ JarView(frame: CGRect(x: 0, y: 0, width: 360, height: 300)) }) { jar in
            host.addSubview(jar)
            jar.layoutIfNeeded()
            let id = UUID()
            jar.setBalls([JarBall(id: UUID(), mood: .good)])
            jar.apply(JarUpdate(inserted: [JarBall(id: id, mood: .bad)], removed: [], changed: [], isInitial: false), reduceMotion: false)
            jar.setTilt(CGVector(dx: 0.2, dy: 1))
            jar.apply(JarUpdate(inserted: [], removed: [id], changed: [], isInitial: false), reduceMotion: false)
            jar.removeFromSuperview()
        }
    }
}
