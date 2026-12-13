import Combine
import XCTest
@testable import MoodJournal

/// The Log flow end to end below the UI: a save in the entry form reaches the Today jar through
/// the real `FileMoodRepository` (design 5.3, ADR 005).
@MainActor
final class LogFlowIntegrationTests: XCTestCase {
    private var directory: URL!
    private var repository: FileMoodRepository!
    private var today: TodayViewModel!
    private var sut: LogMoodViewModel!

    override func setUpWithError() throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        directory = Fixtures.temporaryFolder()
        repository = FileMoodRepository(directory: directory, now: { Fixtures.referenceDate })
        today = TodayViewModel(
            repository: repository,
            calendar: utc,
            now: { Fixtures.referenceDate },
            dayChanges: Empty().eraseToAnyPublisher()
        )
        sut = LogMoodViewModel(
            mode: .new(.good),
            repository: repository,
            weatherProvider: FakeWeatherProvider(),
            now: { Fixtures.referenceDate }
        )
    }

    override func tearDownWithError() throws {
        sut = nil
        today = nil
        repository = nil
        try? FileManager.default.removeItem(at: directory.deletingLastPathComponent())
    }

    func testSavingInFormMakesTodayEmitInsert() {
        XCTAssertNotNil(awaitValue(today.$state.eraseToAnyPublisher()) { $0.phase == .ready })
        today.setJarVisible(true)

        sut.save()

        let update = awaitValue(today.jarUpdates) { $0.inserted.count == 1 }
        XCTAssertNotNil(update)
        XCTAssertEqual(update?.inserted.first?.mood, .good)
    }
}
