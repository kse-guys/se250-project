import Combine
import XCTest
@testable import MoodJournal

/// Proves the leak-check helper works in both directions, then applies it to the
/// data layer's long-lived objects and to a view controller.
@MainActor
final class LeakCheckingTests: XCTestCase {
    // MARK: - The helper itself

    private final class Plain {}

    /// A classic Combine cycle: the object stores a subscription whose closure captures it strongly.
    private final class CombineCycle {
        let subject = PassthroughSubject<Int, Never>()
        var value = 0
        var cancellables = Set<AnyCancellable>()

        init() {
            subject.sink { self.value = $0 }.store(in: &cancellables) // no [weak self]: cycle
        }
    }

    /// The same object, written correctly.
    private final class CombineWeakSelf {
        let subject = PassthroughSubject<Int, Never>()
        var value = 0
        var cancellables = Set<AnyCancellable>()

        init() {
            subject.sink { [weak self] in self?.value = $0 }.store(in: &cancellables)
        }
    }

    func testPassesForAnObjectWithoutCycles() {
        assertDeallocated({ Plain() })
        assertDeallocated({ CombineWeakSelf() }) { $0.subject.send(1) }
    }

    func testReportsARetainCycle() {
        XCTExpectFailure("a sink capturing self strongly must be reported as a leak")
        assertDeallocated({ CombineCycle() }, timeout: 0.1)
    }

    // MARK: - Data layer

    func testFileRepositoryIsDeallocatedAfterUse() {
        let directory = Fixtures.temporaryFolder()
        defer { try? FileManager.default.removeItem(at: directory.deletingLastPathComponent()) }

        assertDeallocated({ FileMoodRepository(directory: directory) }) { repository in
            XCTAssertNil(self.awaitCompletion(repository.add(Fixtures.entry())))
        }
    }

    func testInMemoryRepositoryIsDeallocatedAfterUse() {
        assertDeallocated({ InMemoryMoodRepository(entries: [Fixtures.entry()]) }) { repository in
            XCTAssertNil(self.awaitCompletion(repository.deleteAll()))
        }
    }

    func testCurrentWeatherProviderIsDeallocatedAfterUse() {
        let make = {
            CurrentWeatherProvider(location: StubLocationProvider(.success(Coordinate(latitude: 1, longitude: 2))),
                                   weather: StubWeatherService(.success(WeatherSnapshot(condition: .clear, temperatureC: 20))))
        }
        assertDeallocated(make) { provider in
            XCTAssertNotNil(self.awaitResult(provider.currentWeather()))
        }
    }

    // MARK: - View controllers (pattern for Members 2–4)

    func testPlaceholderViewControllerIsDeallocatedAfterLoadingItsView() {
        assertDeallocated({ PlaceholderViewController(title: "Log") }) { $0.loadViewIfNeeded() }
    }
}
