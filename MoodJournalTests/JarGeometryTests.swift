import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class JarGeometryTests: XCTestCase {
    private let ballDiameter: CGFloat = 44
    private var sut: JarGeometry!

    override func setUpWithError() throws {
        sut = JarGeometry(bounds: CGRect(x: 0, y: 0, width: 360, height: 300))
    }

    override func tearDownWithError() throws {
        sut = nil
    }

    func testSegmentsLeaveTopOpen() {
        let top = sut.body.minY
        for segment in sut.collisionSegments {
            let bothOnTop = abs(segment.from.y - top) < 0.5 && abs(segment.to.y - top) < 0.5
            XCTAssertFalse(bothOnTop, "\(segment.id) closes the mouth of the jar")
        }
    }

    func testSegmentsFollowWallsAndBottom() {
        let ids = sut.collisionSegments.map(\.id)
        XCTAssertEqual(ids.first, "left-wall")
        XCTAssertEqual(ids.last, "right-wall")
        XCTAssertEqual(Set(ids).count, ids.count, "segment ids must be unique")
        let lowest = sut.collisionSegments.flatMap { [$0.from.y, $0.to.y] }.max()
        XCTAssertEqual(lowest ?? 0, sut.body.maxY - JarGeometry.glassThickness, accuracy: 0.01)
        let xs = sut.collisionSegments.flatMap { [$0.from.x, $0.to.x] }
        XCTAssertEqual(xs.min() ?? 0, sut.body.minX + JarGeometry.glassThickness, accuracy: 0.01)
        XCTAssertEqual(xs.max() ?? 0, sut.body.maxX - JarGeometry.glassThickness, accuracy: 0.01)
    }

    func testSpawnPointIsAboveMouthAndInsideWidth() {
        let radius = ballDiameter / 2
        for index in 0..<12 {
            let point = sut.spawnPoint(index: index, ballDiameter: ballDiameter)
            XCTAssertLessThan(point.y + radius, sut.mouth.minY, "ball \(index) would intersect the walls")
            XCTAssertGreaterThanOrEqual(point.x - radius, sut.body.minX, "ball \(index) is left of the mouth")
            XCTAssertLessThanOrEqual(point.x + radius, sut.body.maxX, "ball \(index) is right of the mouth")
            XCTAssertGreaterThanOrEqual(point.x - radius, sut.neck.minX, "ball \(index) starts left of the neck")
            XCTAssertLessThanOrEqual(point.x + radius, sut.neck.maxX, "ball \(index) starts right of the neck")
        }
    }

    func testLidAndNeckSitAboveTheBodyInsideTheView() {
        XCTAssertEqual(sut.neck.width, sut.body.width * JarGeometry.neckRatio, accuracy: 0.01)
        XCTAssertEqual(sut.neck.midX, sut.body.midX, accuracy: 0.01)
        XCTAssertLessThan(sut.neck.maxY, sut.body.minY, "the shoulders need room between neck and body")
        XCTAssertEqual(sut.lid.maxY, sut.neck.minY, accuracy: 0.01)
        XCTAssertGreaterThanOrEqual(sut.lid.minY, 0, "the lid stays inside the view")
        XCTAssertGreaterThan(sut.lid.width, sut.neck.width)
    }

    func testSpawnPointsDoNotOverlapEachOther() {
        let points = (0..<12).map { sut.spawnPoint(index: $0, ballDiameter: ballDiameter) }
        for (index, point) in points.enumerated() {
            for other in points[(index + 1)...] {
                XCTAssertGreaterThanOrEqual(hypot(point.x - other.x, point.y - other.y), ballDiameter)
            }
        }
    }

    func testRestingSlotsStayInsideBody() {
        let radius = ballDiameter / 2
        let inside = sut.body.insetBy(dx: radius, dy: radius)
        for index in 0..<24 {
            let slot = sut.restingSlot(index: index, ballDiameter: ballDiameter)
            XCTAssertTrue(inside.contains(slot), "slot \(index) at \(slot) is outside \(inside)")
        }
    }

    func testRestingSlotsDoNotOverlapEachOther() {
        let slots = (0..<24).map { sut.restingSlot(index: $0, ballDiameter: ballDiameter) }
        for (index, slot) in slots.enumerated() {
            for other in slots[(index + 1)...] {
                XCTAssertGreaterThanOrEqual(hypot(slot.x - other.x, slot.y - other.y), ballDiameter - 0.01)
            }
        }
    }

    func testRestingSlotsFillFromTheBottomUp() {
        let first = sut.restingSlot(index: 0, ballDiameter: ballDiameter)
        let last = sut.restingSlot(index: 23, ballDiameter: ballDiameter)
        XCTAssertGreaterThan(first.y, last.y)
    }

    func testPushedClearMovesASunkenBallOntoTheFloor() {
        let radius = ballDiameter / 2
        let floorY = sut.body.maxY - JarGeometry.glassThickness
        let sunken = CGPoint(x: sut.body.midX, y: floorY - radius + 3)

        let cleared = sut.pushedClear(of: sunken, radius: radius)

        XCTAssertEqual(cleared.x, sunken.x, accuracy: 0.01)
        XCTAssertEqual(cleared.y, floorY - radius, accuracy: 0.01)
    }

    func testPushedClearLeavesAFreeBallAlone() {
        let free = CGPoint(x: sut.body.midX, y: sut.body.midY)

        XCTAssertEqual(sut.pushedClear(of: free, radius: ballDiameter / 2), free)
    }

    func testGeometryScalesWithBounds() {
        let small = JarGeometry(bounds: CGRect(x: 0, y: 0, width: 200, height: 220))
        let large = JarGeometry(bounds: CGRect(x: 0, y: 0, width: 800, height: 600))

        XCTAssertEqual(small.body.width, 200 * 0.72, accuracy: 0.01)
        XCTAssertEqual(sut.body.width, 230, accuracy: 0.01, "width is capped at 230")
        XCTAssertEqual(large.body.width, 230, accuracy: 0.01)
        XCTAssertEqual(small.body.midX, 100, accuracy: 0.01)
        XCTAssertEqual(large.body.midX, 400, accuracy: 0.01)
        XCTAssertGreaterThan(large.body.height, sut.body.height)
        XCTAssertNotEqual(small, large)
        XCTAssertEqual(sut.mouth.height, 26, "the lid band is 26 pt")
    }
}
