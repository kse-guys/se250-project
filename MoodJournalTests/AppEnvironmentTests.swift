import XCTest
@testable import MoodJournal

@MainActor
final class AppEnvironmentTests: XCTestCase {
    private var directory: URL!

    override func setUp() {
        super.setUp()
        directory = Fixtures.temporaryFolder()
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory.deletingLastPathComponent())
        super.tearDown()
    }

    // MARK: - Parsing

    func testNoFlags() {
        let environment = AppEnvironment(arguments: ["MoodJournal"])
        XCTAssertFalse(environment.shouldResetData)
        XCTAssertFalse(environment.shouldSeedDemoData)
    }

    func testEachFlagAlone() {
        XCTAssertTrue(AppEnvironment(arguments: ["MoodJournal", "-resetData"]).shouldResetData)
        XCTAssertFalse(AppEnvironment(arguments: ["MoodJournal", "-resetData"]).shouldSeedDemoData)
        XCTAssertTrue(AppEnvironment(arguments: ["MoodJournal", "-seedDemoData"]).shouldSeedDemoData)
        XCTAssertFalse(AppEnvironment(arguments: ["MoodJournal", "-seedDemoData"]).shouldResetData)
    }

    func testBothFlagsAndUnknownOnesIgnored() {
        let environment = AppEnvironment(arguments: ["MoodJournal", "-NSDoubleLocalizedStrings", "YES", "-seedDemoData", "-resetData"])
        XCTAssertEqual(environment, AppEnvironment(arguments: ["-resetData", "-seedDemoData"]))
        XCTAssertTrue(environment.shouldResetData && environment.shouldSeedDemoData)
    }

    func testFlagsMustMatchExactly() {
        let environment = AppEnvironment(arguments: ["-resetdata", "seedDemoData"])
        XCTAssertFalse(environment.shouldResetData)
        XCTAssertFalse(environment.shouldSeedDemoData)
    }

    func testDisableWeatherFlag() {
        XCTAssertFalse(AppEnvironment(arguments: []).shouldDisableWeather)
        XCTAssertTrue(AppEnvironment(arguments: ["-disableWeather"]).shouldDisableWeather)
    }

    func testWeatherProviderIsOffWhenDisabledAndRealOtherwise() {
        XCTAssertTrue(AppEnvironment(arguments: ["-disableWeather"]).makeWeatherProvider() is NoWeatherProvider)
        XCTAssertTrue(AppEnvironment(arguments: []).makeWeatherProvider() is CurrentWeatherProvider)
    }

    // MARK: - Preparing the store

    private func storedEntries() -> [MoodEntry]? {
        awaitValue(FileMoodRepository(directory: directory).entriesPublisher)
    }

    func testNoFlagsLeaveTheStoreUntouched() throws {
        let existing = [Fixtures.entry()]
        try FileMoodRepository.writeStore(existing, in: directory)

        try AppEnvironment(arguments: []).prepareStore(in: directory, makeDemoEntries: { XCTFail("must not seed"); return [] })

        XCTAssertEqual(storedEntries(), existing)
    }

    func testResetEmptiesTheStore() throws {
        try FileMoodRepository.writeStore([Fixtures.entry()], in: directory)

        try AppEnvironment(arguments: ["-resetData"]).prepareStore(in: directory)

        XCTAssertEqual(storedEntries(), [])
    }

    func testSeedReplacesTheStoreWithDemoEntries() throws {
        try FileMoodRepository.writeStore([Fixtures.entry(note: "old")], in: directory)
        let demo = [Fixtures.entry(daysAgo: 1, note: "demo"), Fixtures.entry(daysAgo: 2, note: "demo")]

        try AppEnvironment(arguments: ["-seedDemoData"]).prepareStore(in: directory, makeDemoEntries: { demo })

        XCTAssertEqual(storedEntries(), demo)
    }

    func testResetThenSeedGivesExactlyTheRealDemoData() throws {
        try FileMoodRepository.writeStore([Fixtures.entry()], in: directory)
        let demo = DemoDataSeeder.makeEntries(now: Fixtures.referenceDate)

        try AppEnvironment(arguments: ["-resetData", "-seedDemoData"])
            .prepareStore(in: directory, makeDemoEntries: { demo })

        XCTAssertEqual(storedEntries(), demo)
    }
}
