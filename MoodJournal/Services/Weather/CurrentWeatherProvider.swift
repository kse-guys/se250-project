import Combine
import Foundation

/// What the Log view model uses when saving an entry (ADR 007).
/// Never fails: `nil` means "save the entry without weather".
protocol CurrentWeatherProviding: AnyObject {
    /// Call when the Log screen appears, so the location permission alert is answered
    /// before the first save and does not eat into the save's 5 s weather timeout.
    func requestPermissionIfNeeded()

    /// Starts immediately; delivers exactly one value on the main queue.
    func currentWeather() -> AnyPublisher<WeatherSnapshot?, Never>
}

/// Location, then weather, with a timeout. Any error becomes `nil`.
///
/// A Combine pipeline across three threads: CoreLocation answers on main, the network and
/// JSON decoding run on URLSession's queue, and the result comes back on main.
final class CurrentWeatherProvider: CurrentWeatherProviding {
    static let defaultTimeout: DispatchQueue.SchedulerTimeType.Stride = .seconds(5)

    private let location: LocationProviding
    private let weather: WeatherService
    private let timeout: DispatchQueue.SchedulerTimeType.Stride

    init(
        location: LocationProviding,
        weather: WeatherService,
        timeout: DispatchQueue.SchedulerTimeType.Stride = CurrentWeatherProvider.defaultTimeout
    ) {
        self.location = location
        self.weather = weather
        self.timeout = timeout
    }

    deinit { Lifecycle.logDeinit(self) }

    func requestPermissionIfNeeded() {
        location.requestAuthorizationIfNeeded()
    }

    func currentWeather() -> AnyPublisher<WeatherSnapshot?, Never> {
        let weather = self.weather
        return location.currentCoordinate()
            .mapError(WeatherError.location)
            .flatMap { weather.currentWeather(at: $0) }
            .map { Optional($0) }
            .timeout(timeout, scheduler: DispatchQueue.main, customError: { .timedOut })
            .replaceError(with: nil)
            .receive(on: DispatchQueue.main)
            .eraseToAnyPublisher()
    }
}

/// Used when weather is switched off (`-disableWeather`, UI tests, or if the stretch goal is dropped).
///
/// `nonisolated` on purpose: with Xcode 26.3 (CI), releasing this MainActor class with no stored
/// properties crashed the test host ("pointer being freed was not allocated"). Same bug and fix as
/// HW4, see ADR 006. It has no state, so it needs no isolation.
nonisolated final class NoWeatherProvider: CurrentWeatherProviding {
    func requestPermissionIfNeeded() {}

    func currentWeather() -> AnyPublisher<WeatherSnapshot?, Never> {
        Just(nil).eraseToAnyPublisher()
    }
}
