import UIKit

/// Mood colors live in the View layer: the model must not import UIKit (ADR 005).
/// Every base color has at least 3:1 contrast against `Theme.card` in both appearances.
extension MoodLevel {
    /// Saturated edge color of the ball.
    var baseColor: UIColor {
        let (light, dark) = hexes
        return UIColor { traits in UIColor(hex: traits.userInterfaceStyle == .dark ? dark.base : light.base) }
    }

    /// Lighter center color of the glossy gradient.
    var highlightColor: UIColor {
        let (light, dark) = hexes
        return UIColor { traits in UIColor(hex: traits.userInterfaceStyle == .dark ? dark.highlight : light.highlight) }
    }

    private var hexes: (light: (base: UInt32, highlight: UInt32), dark: (base: UInt32, highlight: UInt32)) {
        switch self {
        case .awful: ((0x7E57C2, 0xC5B0F0), (0xB39DDB, 0xE6DBFA))   // purple
        case .bad: ((0x2F6FDE, 0x9CC0FF), (0x6FA3FF, 0xC9DDFF))     // blue
        case .okay: ((0x00897B, 0x7FDCD0), (0x3CC8B8, 0xA9EEE5))    // teal
        case .good: ((0x2E9E4F, 0x93E0A8), (0x5BD27D, 0xB4F0C4))    // green
        case .great: ((0xE5484D, 0xFFA3A6), (0xFF7A7F, 0xFFBFC1))   // coral-red
        }
    }
}
