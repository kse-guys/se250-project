import Combine
import Foundation
@testable import MoodJournal

/// Test double for `CurrentWeatherProviding`. Answers at once with `result`, or, when
/// `pending` is set, with that subject so a test controls when the weather arrives.
@MainActor
final class FakeWeatherProvider: CurrentWeatherProviding {
    private(set) var requestCount = 0
    private(set) var fetchCount = 0
    var result: WeatherSnapshot?
    var pending: PassthroughSubject<WeatherSnapshot?, Never>?

    func requestPermissionIfNeeded() {
        requestCount += 1
    }

    func currentWeather() -> AnyPublisher<WeatherSnapshot?, Never> {
        fetchCount += 1
        if let pending { return pending.eraseToAnyPublisher() }
        return Just(result).eraseToAnyPublisher()
    }
}
