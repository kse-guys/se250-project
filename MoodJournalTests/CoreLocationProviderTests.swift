import Combine
import CoreLocation
import XCTest
@testable import MoodJournal

@MainActor
final class FakeLocationManager: LocationManaging {
    weak var delegate: CLLocationManagerDelegate?
    var authorizationStatus: CLAuthorizationStatus
    var desiredAccuracy: CLLocationAccuracy = kCLLocationAccuracyBest
    private(set) var authorizationRequests = 0
    private(set) var locationRequests = 0

    init(status: CLAuthorizationStatus) {
        authorizationStatus = status
    }

    func requestWhenInUseAuthorization() { authorizationRequests += 1 }
    func requestLocation() { locationRequests += 1 }
}

@MainActor
final class CoreLocationProviderTests: XCTestCase {
    private let here = Coordinate(latitude: 50.45, longitude: 30.52)

    /// Collects every event from a coordinate publisher without waiting.
    private func record(_ publisher: AnyPublisher<Coordinate, LocationError>, into results: Box) -> AnyCancellable {
        publisher.sink(receiveCompletion: { completion in
            if case .failure(let error) = completion { results.values.append(.failure(error)) }
        }, receiveValue: { results.values.append(.success($0)) })
    }

    final class Box { var values: [Result<Coordinate, LocationError>] = [] }

    func testSetsReducedAccuracyAndDelegate() {
        let manager = FakeLocationManager(status: .authorizedWhenInUse)
        let provider = CoreLocationProvider(manager: manager)

        XCTAssertEqual(manager.desiredAccuracy, kCLLocationAccuracyKilometer)
        XCTAssertTrue(manager.delegate === provider)
    }

    func testRequestAuthorizationOnlyAsksWhenUndecided() {
        let undecided = FakeLocationManager(status: .notDetermined)
        CoreLocationProvider(manager: undecided).requestAuthorizationIfNeeded()
        XCTAssertEqual(undecided.authorizationRequests, 1)

        for status in [CLAuthorizationStatus.authorizedWhenInUse, .denied, .restricted] {
            let manager = FakeLocationManager(status: status)
            CoreLocationProvider(manager: manager).requestAuthorizationIfNeeded()
            XCTAssertEqual(manager.authorizationRequests, 0, "must not ask again when \(status.rawValue)")
        }
    }

    func testAuthorizedRequestsLocationAndDeliversIt() {
        let manager = FakeLocationManager(status: .authorizedWhenInUse)
        let provider = CoreLocationProvider(manager: manager)
        let results = Box()
        let cancellable = record(provider.currentCoordinate(), into: results)

        XCTAssertEqual(manager.locationRequests, 1)
        provider.didUpdate([Coordinate(latitude: 1, longitude: 1), here])

        XCTAssertEqual(results.values, [.success(here)])
        cancellable.cancel()
    }

    func testNotDeterminedAsksPermissionThenContinuesWhenGranted() {
        let manager = FakeLocationManager(status: .notDetermined)
        let provider = CoreLocationProvider(manager: manager)
        let results = Box()
        let cancellable = record(provider.currentCoordinate(), into: results)

        XCTAssertEqual(manager.authorizationRequests, 1)
        XCTAssertEqual(manager.locationRequests, 0)

        provider.authorizationDidChange() // still undecided: nothing happens
        XCTAssertEqual(manager.locationRequests, 0)

        manager.authorizationStatus = .authorizedWhenInUse
        provider.authorizationDidChange()
        XCTAssertEqual(manager.locationRequests, 1)

        provider.didUpdate([here])
        XCTAssertEqual(results.values, [.success(here)])
        cancellable.cancel()
    }

    func testPermissionDeniedLaterFailsWithDenied() {
        let manager = FakeLocationManager(status: .notDetermined)
        let provider = CoreLocationProvider(manager: manager)
        let results = Box()
        let cancellable = record(provider.currentCoordinate(), into: results)

        manager.authorizationStatus = .denied
        provider.authorizationDidChange()

        XCTAssertEqual(results.values, [.failure(.denied)])
        cancellable.cancel()
    }

    func testDeniedOrRestrictedFailsImmediately() {
        for status in [CLAuthorizationStatus.denied, .restricted] {
            let manager = FakeLocationManager(status: status)
            let provider = CoreLocationProvider(manager: manager)
            let results = Box()
            let cancellable = record(provider.currentCoordinate(), into: results)

            XCTAssertEqual(results.values, [.failure(.denied)])
            XCTAssertEqual(manager.locationRequests, 0)
            cancellable.cancel()
        }
    }

    func testLocationErrorFailsWithUnavailable() {
        let manager = FakeLocationManager(status: .authorizedWhenInUse)
        let provider = CoreLocationProvider(manager: manager)
        let results = Box()
        let cancellable = record(provider.currentCoordinate(), into: results)

        provider.didFail("GPS off")

        XCTAssertEqual(results.values, [.failure(.unavailable("GPS off"))])
        cancellable.cancel()
    }

    func testConcurrentRequestsShareOneReading() {
        let manager = FakeLocationManager(status: .authorizedWhenInUse)
        let provider = CoreLocationProvider(manager: manager)
        let first = Box()
        let second = Box()
        let cancellables = [record(provider.currentCoordinate(), into: first),
                            record(provider.currentCoordinate(), into: second)]

        XCTAssertEqual(manager.locationRequests, 1)
        provider.didUpdate([here])

        XCTAssertEqual(first.values, [.success(here)])
        XCTAssertEqual(second.values, [.success(here)])
        cancellables.forEach { $0.cancel() }
    }

    func testEventsWithoutAPendingRequestAreIgnored() {
        let manager = FakeLocationManager(status: .authorizedWhenInUse)
        let provider = CoreLocationProvider(manager: manager)

        provider.authorizationDidChange()
        provider.didUpdate([])
        provider.didUpdate([here])

        XCTAssertEqual(manager.locationRequests, 0)
    }

    func testProviderIsDeallocatedWhenReleased() {
        let manager = FakeLocationManager(status: .authorizedWhenInUse)
        var provider: CoreLocationProvider? = CoreLocationProvider(manager: manager)
        weak var weakProvider: CoreLocationProvider?
        weakProvider = provider

        provider = nil

        XCTAssertNil(weakProvider, "CoreLocationProvider leaked")
        XCTAssertNil(manager.delegate)
    }
}
