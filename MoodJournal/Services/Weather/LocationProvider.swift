import Combine
import CoreLocation
import Foundation

nonisolated enum LocationError: Error, Equatable, Sendable {
    case denied
    case unavailable(String)
}

/// One location reading, asking for permission first if needed (ADR 007).
protocol LocationProviding: AnyObject {
    /// Shows the system permission alert if the user has not decided yet; otherwise does nothing.
    func requestAuthorizationIfNeeded()

    /// Starts immediately. Delivered on the main queue.
    func currentCoordinate() -> AnyPublisher<Coordinate, LocationError>
}

/// The parts of `CLLocationManager` we use, so tests can pass a fake.
protocol LocationManaging: AnyObject {
    var delegate: CLLocationManagerDelegate? { get set }
    var authorizationStatus: CLAuthorizationStatus { get }
    var desiredAccuracy: CLLocationAccuracy { get set }
    func requestWhenInUseAuthorization()
    func requestLocation()
}

extension CLLocationManager: LocationManaging {}

/// Wraps `CLLocationManager` in a Combine publisher.
///
/// MainActor: CoreLocation calls the delegate on the thread that created the manager,
/// which is main. Requests that arrive while one is running share its result.
final class CoreLocationProvider: NSObject, LocationProviding {
    private let manager: LocationManaging
    private var waiting: [(Result<Coordinate, LocationError>) -> Void] = []

    init(manager: LocationManaging = CLLocationManager()) {
        self.manager = manager
        super.init()
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.delegate = self
    }

    deinit { Lifecycle.logDeinit(self) }

    func requestAuthorizationIfNeeded() {
        guard manager.authorizationStatus == .notDetermined else { return }
        manager.requestWhenInUseAuthorization()
    }

    func currentCoordinate() -> AnyPublisher<Coordinate, LocationError> {
        Future { [weak self] promise in
            guard let self else { return promise(.failure(.unavailable("Location provider was released"))) }
            self.waiting.append(promise)
            if self.waiting.count == 1 { self.startRequest() }
        }
        .eraseToAnyPublisher()
    }

    // MARK: - Delegate events (internal so tests can drive them)

    func authorizationDidChange() {
        guard !waiting.isEmpty, manager.authorizationStatus != .notDetermined else { return }
        startRequest()
    }

    func didUpdate(_ coordinates: [Coordinate]) {
        guard let latest = coordinates.last else { return }
        finish(.success(latest))
    }

    func didFail(_ message: String) {
        finish(.failure(.unavailable(message)))
    }

    // MARK: - Private

    private func startRequest() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization() // continues in authorizationDidChange()
        case .denied, .restricted:
            finish(.failure(.denied))
        default:
            manager.requestLocation()
        }
    }

    private func finish(_ result: Result<Coordinate, LocationError>) {
        let promises = waiting
        waiting.removeAll()
        promises.forEach { $0(result) }
    }
}

extension CoreLocationProvider: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated { authorizationDidChange() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let coordinates = locations.map { Coordinate(latitude: $0.coordinate.latitude, longitude: $0.coordinate.longitude) }
        MainActor.assumeIsolated { didUpdate(coordinates) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let message = error.localizedDescription
        MainActor.assumeIsolated { didFail(message) }
    }
}
