import XCTest
@testable import MoodJournal

@MainActor
final class MoodWeatherViewModelTests: XCTestCase {
    private func entry(_ mood: MoodLevel, _ condition: WeatherSnapshot.Condition?, temp: Double = 10) -> MoodEntry {
        var entry = Fixtures.entry(mood: mood)
        if let condition {
            entry.weather = WeatherSnapshot(condition: condition, temperatureC: temp)
        }
        return entry
    }

    private func entries(_ mood: MoodLevel, _ condition: WeatherSnapshot.Condition, count: Int) -> [MoodEntry] {
        (0..<count).map { _ in entry(mood, condition) }
    }

    func testLoadingUntilFirstEmission() {
        let repository = MockMoodRepository(emitsImmediately: false)
        let viewModel = MoodWeatherViewModel(repository: repository)
        XCTAssertTrue(viewModel.state.isLoading)

        repository.finishLoading()

        XCTAssertFalse(viewModel.state.isLoading)
    }

    func testEmptyWhenNoWeather() {
        let repository = MockMoodRepository(entries: [entry(.good, nil)])
        let viewModel = MoodWeatherViewModel(repository: repository)

        XCTAssertTrue(viewModel.state.isEmpty)
        XCTAssertNil(viewModel.state.headline)
        XCTAssertTrue(viewModel.state.curve.isEmpty)
    }

    func testNotEmptyWhenAnyEntryHasWeather() {
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository(entries: [entry(.good, .rain, temp: 5)]))

        XCTAssertFalse(viewModel.state.isEmpty)
        XCTAssertEqual(viewModel.state.curve.count, 1)
    }

    func testPagesAlwaysSix() {
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository())

        XCTAssertEqual(viewModel.state.pages.map(\.condition), MoodWeatherCalculator.order)
    }

    func testHeadlineForBestCondition() {
        let data = entries(.great, .clear, count: 3) + entries(.bad, .rain, count: 3)
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository(entries: data))

        XCTAssertEqual(viewModel.state.headline, "You feel best on clear days")
    }

    func testNoHeadlineWithoutQualifyingCondition() {
        let data = entries(.great, .clear, count: 2)
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository(entries: data))

        XCTAssertNil(viewModel.state.headline)
    }

    func testInitialSelectionIsBest() {
        let data = entries(.great, .snow, count: 3) + entries(.bad, .clear, count: 3)
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository(entries: data))

        XCTAssertEqual(viewModel.state.selectedIndex, 3)
    }

    func testInitialSelectionFallsBackToFirstWithData() {
        let data = entries(.good, .fog, count: 1) + entries(.good, .storm, count: 1)
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository(entries: data))

        XCTAssertEqual(viewModel.state.selectedIndex, 4)
    }

    func testInitialSelectionIsZeroWithoutData() {
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository())

        XCTAssertEqual(viewModel.state.selectedIndex, 0)
    }

    func testSelectionKeptOnLaterEmission() {
        let repository = MockMoodRepository(entries: entries(.great, .snow, count: 3))
        let viewModel = MoodWeatherViewModel(repository: repository)
        viewModel.select(index: 1)

        repository.send(entries(.great, .snow, count: 4))

        XCTAssertEqual(viewModel.state.selectedIndex, 1)
        XCTAssertEqual(viewModel.state.pages[3].count, 4)
    }

    func testSelectClampsIndex() {
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository())

        viewModel.select(index: 99)
        XCTAssertEqual(viewModel.state.selectedIndex, 5)
        viewModel.select(index: -3)
        XCTAssertEqual(viewModel.state.selectedIndex, 0)
    }

    func testReadFailureShowsErrorInsteadOfEmptyState() {
        let repository = MockMoodRepository(loadOutcome: .readFailed("disk error"))
        let viewModel = MoodWeatherViewModel(repository: repository)

        XCTAssertEqual(viewModel.state.errorMessage, RepositoryError.readFailed("disk error").errorDescription)
        XCTAssertFalse(viewModel.state.isEmpty, "a failed read is not an empty journal")
        XCTAssertFalse(viewModel.state.isLoading)
    }

    func testNoErrorAfterSuccessfulLoad() {
        let viewModel = MoodWeatherViewModel(repository: MockMoodRepository(entries: [entry(.good, .clear)]))

        XCTAssertNil(viewModel.state.errorMessage)
    }

    func testViewModelIsDeallocated() {
        assertDeallocated({ MoodWeatherViewModel(repository: MockMoodRepository()) }) { viewModel in
            viewModel.select(index: 2)
        }
    }
}
