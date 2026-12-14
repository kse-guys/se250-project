import Combine
import XCTest
@testable import MoodJournal

@MainActor
final class InsightsViewModelTests: XCTestCase {
    private let dayChanges = PassthroughSubject<Void, Never>()
    private var now = Fixtures.referenceDate
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private func makeViewModel(_ repository: MockMoodRepository) -> InsightsViewModel {
        InsightsViewModel(
            repository: repository,
            calendar: calendar,
            now: { [unowned self] in now },
            dayChanges: dayChanges.eraseToAnyPublisher()
        )
    }

    func testStateChangesFromLoadingToEmptyAfterSuccessfulRead() {
        let repository = MockMoodRepository(emitsImmediately: false)
        let viewModel = makeViewModel(repository)
        XCTAssertEqual(viewModel.state, .loading)

        repository.finishLoading()

        XCTAssertEqual(viewModel.state, .empty)
    }

    func testFailedReadShowsErrorWhenRepositoryPublishesEmptyEntries() {
        let repository = MockMoodRepository(loadOutcome: .readFailed("disk error"), emitsImmediately: false)
        let viewModel = makeViewModel(repository)

        repository.finishLoading()
        dayChanges.send()

        XCTAssertEqual(viewModel.state, .readFailed(RepositoryError.readFailed("disk error").localizedDescription))
    }

    func testAddingEditingAndDeletingRefreshesPublishedInsights() {
        let repository = MockMoodRepository()
        repository.echoesWrites = true
        let viewModel = makeViewModel(repository)
        var entry = Fixtures.entry(mood: .good, tags: [.work])

        _ = repository.add(entry)
        guard case .populated(let added) = viewModel.state else { return XCTFail("Expected insights after adding") }
        XCTAssertEqual(added.weeklyAverage, 4)
        XCTAssertEqual(added.monthlyAverage, 4)
        XCTAssertEqual(added.currentStreak, 1)
        XCTAssertEqual(added.rankedTags, [RankedMoodTag(tag: .work, averageMood: 4, place: 1)])

        entry.mood = .bad
        _ = repository.update(entry)
        guard case .populated(let edited) = viewModel.state else { return XCTFail("Expected insights after editing") }
        XCTAssertEqual(edited.weeklyAverage, 2)
        XCTAssertEqual(edited.weeklyChart.last?.averageMood, 2)

        _ = repository.delete(id: entry.id)
        XCTAssertEqual(viewModel.state, .empty)
    }

    func testDayChangeShiftsChartAndRecalculatesAveragesWithoutAWrite() {
        let viewModel = makeViewModel(MockMoodRepository(entries: [
            Fixtures.entry(mood: .good),
            Fixtures.entry(daysAgo: 6, mood: .bad)
        ]))
        guard case .populated(let before) = viewModel.state else { return XCTFail("Expected initial insights") }
        XCTAssertEqual(before.weeklyAverage, 3)

        now = calendar.date(byAdding: .day, value: 1, to: now)!
        dayChanges.send()

        guard case .populated(let after) = viewModel.state else { return XCTFail("Expected refreshed insights") }
        XCTAssertEqual(after.weeklyAverage, 4)
        XCTAssertEqual(after.monthlyAverage, 3)
        XCTAssertEqual(after.weeklyChart.map(\.averageMood), [nil, nil, nil, nil, nil, 4, nil])
    }

    func testViewModelDeallocatesWhilePublishersAreStillAlive() {
        let repository = MockMoodRepository()
        assertDeallocated({ self.makeViewModel(repository) }) { _ in
            repository.send([Fixtures.entry()])
            self.dayChanges.send()
        }
    }
}
