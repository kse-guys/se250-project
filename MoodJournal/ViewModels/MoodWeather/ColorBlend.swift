import Foundation

/// A colour as plain numbers, so blending is pure and testable without UIKit.
nonisolated struct RGBA: Equatable, Sendable {
    var r, g, b, a: Double
}

/// Linear interpolation between two colours. `t` is clamped to 0...1.
nonisolated func blend(_ a: RGBA, _ b: RGBA, t: Double) -> RGBA {
    let t = min(max(t, 0), 1)
    func mix(_ x: Double, _ y: Double) -> Double { x + (y - x) * t }
    return RGBA(r: mix(a.r, b.r), g: mix(a.g, b.g), b: mix(a.b, b.b), a: mix(a.a, b.a))
}
