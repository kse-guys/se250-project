import XCTest
@testable import MoodJournal

@MainActor
final class JarDiffTests: XCTestCase {
    private var a: JarBall!
    private var b: JarBall!

    override func setUpWithError() throws {
        a = JarBall(id: UUID(), mood: .good)
        b = JarBall(id: UUID(), mood: .bad)
    }

    func testFirstLoadIsInitial() {
        let update = JarDiff.make(old: nil, new: [a])
        XCTAssertTrue(update.isInitial)
        XCTAssertTrue(update.inserted.isEmpty)
    }

    func testNewIdIsInserted() {
        let update = JarDiff.make(old: [a], new: [a, b])
        XCTAssertEqual(update, JarUpdate(inserted: [b], removed: [], changed: [], isInitial: false))
    }

    func testMissingIdIsRemoved() {
        let update = JarDiff.make(old: [a, b], new: [a])
        XCTAssertEqual(update, JarUpdate(inserted: [], removed: [b.id], changed: [], isInitial: false))
    }

    func testMoodChangeIsChanged() {
        let edited = JarBall(id: a.id, mood: .great)
        let update = JarDiff.make(old: [a], new: [edited])
        XCTAssertEqual(update, JarUpdate(inserted: [], removed: [], changed: [edited], isInitial: false))
    }

    func testSameBallsGiveEmptyUpdate() {
        XCTAssertTrue(JarDiff.make(old: [a, b], new: [a, b]).isEmpty)
    }

    func testRemovingAllBallsIsInitial() {
        XCTAssertTrue(JarDiff.make(old: [a, b], new: []).isInitial)
    }

    func testEmptyToEmptyIsNotInitial() {
        XCTAssertTrue(JarDiff.make(old: [], new: []).isEmpty)
    }

    func testInsertedKeepsOrderOfNewBalls() {
        let c = JarBall(id: UUID(), mood: .okay)
        XCTAssertEqual(JarDiff.make(old: [], new: [b, c, a]).inserted, [b, c, a])
    }

    func testMergeInsertThenRemoveCancelsOut() {
        let first = JarUpdate(inserted: [a], removed: [], changed: [], isInitial: false)
        let second = JarUpdate(inserted: [], removed: [a.id], changed: [], isInitial: false)
        XCTAssertTrue(first.merged(with: second).isEmpty)
    }

    func testMergeInsertThenChangeStaysInsertWithLatestMood() {
        let edited = JarBall(id: a.id, mood: .awful)
        let first = JarUpdate(inserted: [a], removed: [], changed: [], isInitial: false)
        let second = JarUpdate(inserted: [], removed: [], changed: [edited], isInitial: false)
        XCTAssertEqual(first.merged(with: second),
                       JarUpdate(inserted: [edited], removed: [], changed: [], isInitial: false))
    }

    func testMergeChangeThenRemoveIsRemove() {
        let edited = JarBall(id: a.id, mood: .awful)
        let first = JarUpdate(inserted: [], removed: [], changed: [edited], isInitial: false)
        let second = JarUpdate(inserted: [], removed: [a.id], changed: [], isInitial: false)
        XCTAssertEqual(first.merged(with: second),
                       JarUpdate(inserted: [], removed: [a.id], changed: [], isInitial: false))
    }

    func testMergeChangeThenChangeKeepsLatestMood() {
        let one = JarBall(id: a.id, mood: .awful)
        let two = JarBall(id: a.id, mood: .great)
        let first = JarUpdate(inserted: [], removed: [], changed: [one], isInitial: false)
        let second = JarUpdate(inserted: [], removed: [], changed: [two], isInitial: false)
        XCTAssertEqual(first.merged(with: second).changed, [two])
    }

    func testMergeRemoveThenReinsertIsChanged() {
        let first = JarUpdate(inserted: [], removed: [a.id], changed: [], isInitial: false)
        let second = JarUpdate(inserted: [a], removed: [], changed: [], isInitial: false)
        XCTAssertEqual(first.merged(with: second),
                       JarUpdate(inserted: [], removed: [], changed: [a], isInitial: false))
    }

    func testMergeKeepsIndependentChanges() {
        let first = JarUpdate(inserted: [a], removed: [], changed: [], isInitial: false)
        let second = JarUpdate(inserted: [b], removed: [UUID()], changed: [], isInitial: false)
        let merged = first.merged(with: second)
        XCTAssertEqual(merged.inserted, [a, b])
        XCTAssertEqual(merged.removed, second.removed)
    }

    func testMergeWithInitialIsInitial() {
        let initial = JarUpdate(inserted: [], removed: [], changed: [], isInitial: true)
        let insert = JarUpdate(inserted: [a], removed: [], changed: [], isInitial: false)
        XCTAssertEqual(insert.merged(with: initial), initial)
        XCTAssertEqual(initial.merged(with: insert), initial)
    }
}
