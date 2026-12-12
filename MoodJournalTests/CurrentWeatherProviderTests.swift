import Combine
import XCTest
@testable import MoodJournal

@MainActor
final class StubLocationProvider: LocationProviding {
    /// `nil` means "never answers" (to test the timeout).
    var result: Result<Coordinate, LocationError>?

    init(_ result: Result<Coordinate, LocationError>?) { self.result = result }

    func currentCoordinate() -> AnyPublisher<Coordinate, LocationError> {
        guard let result else { return Empty(completeImmediately: false).eraseToAnyPublisher() }
        return result.publisher.eraseToAnyPublisher()
    }
}

final class StubWeatherService: WeatherService, @unchecked Sendable {
    let result: Result<WeatherSnapshot, WeatherError>
    private(set) var requestedCoordinates: [Coordinate] = []

    init(_ result: Result<WeatherSnapshot, WeatherError>) { self.result = result }

    func currentWeather(at coordinate: Coordinate) -> AnyPublisher<WeatherSnapshot, WeatherError> {
        requestedCoordinates.append(coordinate)
        // Answer on a background queue, like URLSession does.
        return result.publisher.receive(on: DispatchQueue.global()).eraseToAnyPublisher()
    }
}

@MainActor
final class CurrentWeatherProviderTests: XCTestCase {
    private let here = Coordinate(latitude: 50.45, longitude: 30.52)
    private let rainy = WeatherSnapshot(condition: .rain, temperatureC: 6)

    private func firstValue(_ provider: CurrentWeatherProviding, timeout: TimeInterval = 2) -> WeatherSnapshot?? {
        let done = expectation(description: "weather")
        var value: WeatherSnapshot??
        let cancellable = provider.currentWeather().sink { snapshot in
            XCTAssertTrue(Thread.isMainThread, "must deliver on main")
            value = .some(snapshot)
            done.fulfill()
        }
        wait(for: [done], timeout: timeout)
        cancellable.cancel()
        return value
    }

    func testLocationThenWeatherGivesSnapshotOnMain() {
        let weather = StubWeatherService(.success(rainy))
        let provider = CurrentWeatherProvider(location: StubLocationProvider(.success(here)), weather: weather)

        XCTAssertEqual(firstValue(provider), .some(rainy))
        XCTAssertEqual(weather.requestedCoordinates, [here])
    }

    func testDeniedLocationGivesNilAndSkipsTheNetwork() {
        let weather = StubWeatherService(.success(rainy))
        let provider = CurrentWeatherProvider(location: StubLocationProvider(.failure(.denied)), weather: weather)

        XCTAssertEqual(firstValue(provider), .some(nil))
        XCTAssertEqual(weather.requestedCoordinates, [])
    }

    func testWeatherFailureGivesNil() {
        let provider = CurrentWeatherProvider(location: StubLocationProvider(.success(here)),
                                              weather: StubWeatherService(.failure(.badStatus(500))))

        XCTAssertEqual(firstValue(provider), .some(nil))
    }

    func testTimeoutGivesNil() {
        let provider = CurrentWeatherProvider(location: StubLocationProvider(nil),
                                              weather: StubWeatherService(.success(rainy)),
                                              timeout: .milliseconds(100))

        XCTAssertEqual(firstValue(provider), .some(nil))
    }

    func testNoWeatherProviderAlwaysGivesNil() {
        XCTAssertEqual(firstValue(NoWeatherProvider()), .some(nil))
    }
}
