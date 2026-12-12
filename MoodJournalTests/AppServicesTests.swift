import XCTest
@testable import MoodJournal

@MainActor
final class AppServicesTests: XCTestCase {
    private var directory: URL!

    override func setUp() {
        super.setUp()
        directory = Fixtures.temporaryFolder()
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory.deletingLastPathComponent())
        super.tearDown()
    }

    func testAppliesLaunchFlagsBeforeCreatingTheRepository() throws {
        try FileMoodRepository.writeStore([Fixtures.entry(note: "old")], in: directory)

        let services = AppServices.make(environment: AppEnvironment(arguments: ["-resetData", "-disableWeather"]),
                                        directory: directory)

        XCTAssertEqual(awaitValue(services.repository.loadOutcomePublisher), .loaded(count: 0))
        XCTAssertTrue(services.repository is FileMoodRepository)
        XCTAssertTrue(services.weatherProvider is NoWeatherProvider)
    }

    func testKeepsExistingDataWithoutFlags() throws {
        let existing = [Fixtures.entry()]
        try FileMoodRepository.writeStore(existing, in: directory)

        let services = AppServices.make(environment: AppEnvironment(arguments: []), directory: directory)

        XCTAssertEqual(awaitValue(services.repository.entriesPublisher), existing)
        XCTAssertTrue(services.weatherProvider is CurrentWeatherProvider)
    }
}
