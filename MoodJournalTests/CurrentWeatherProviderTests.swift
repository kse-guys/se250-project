import Combine
import XCTest
@testable import MoodJournal

@MainActor
final class StubLocationProvider: LocationProviding {
    /// `nil` means "never answers" (to test the timeout).
    var result: Result<Coordinate, LocationError>?

    private(set) var authorizationRequests = 0

    init(_ result: Result<Coordinate, LocationError>?) { self.result = result }

    func requestAuthorizationIfNeeded() { authorizationRequests += 1 }

    func currentCoordinate() -> AnyPublisher<Coordinate, LocationError> {
        guard let result else { return Empty(completeImmediately: false).eraseToAnyPublisher() }
        return result.publisher.eraseToAnyPublisher()
    }
}

final class StubWeatherService: WeatherService, @unchecked Sendable {
    private static let queue = DispatchQueue(label: "StubWeatherService")
    let result: Result<WeatherSnapshot, WeatherError>
    private(set) var requestedCoordinates: [Coordinate] = []

    init(_ result: Result<WeatherSnapshot, WeatherError>) { self.result = result }

    func currentWeather(at coordinate: Coordinate) -> AnyPublisher<WeatherSnapshot, WeatherError> {
        requestedCoordinates.append(coordinate)
        // Answer on a background *serial* queue, like URLSession's delegate queue.
        // (A concurrent queue such as .global() lets receive(on:) deliver the completion
        // before the value; that made this stub flaky about 1 in 300 runs.)
        return result.publisher.receive(on: Self.queue).eraseToAnyPublisher()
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
        let provider = NoWeatherProvider()
        provider.requestPermissionIfNeeded() // no-op, must not crash
        XCTAssertEqual(firstValue(provider), .some(nil))
    }

    func testRequestPermissionIsForwardedToLocation() {
        let location = StubLocationProvider(.success(here))
        let provider = CurrentWeatherProvider(location: location, weather: StubWeatherService(.success(rainy)))

        provider.requestPermissionIfNeeded()

        XCTAssertEqual(location.authorizationRequests, 1)
    }
}
