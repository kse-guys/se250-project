import Foundation

/// A place on Earth, in degrees. Never stored; only used to ask for the weather (ADR 007).
nonisolated struct Coordinate: Equatable, Sendable {
    var latitude: Double
    var longitude: Double

    /// Rounded to 2 decimal places (about 1 km) before it leaves the device.
    var roundedForPrivacy: Coordinate {
        Coordinate(latitude: (latitude * 100).rounded() / 100, longitude: (longitude * 100).rounded() / 100)
    }
}
