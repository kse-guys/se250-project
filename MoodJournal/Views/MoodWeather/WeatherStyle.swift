import UIKit

/// Symbols and colors for the six weather conditions (Mood & Weather design, section 4.3).
/// Every text color has at least 4.5:1 contrast against its background in both appearances.
enum WeatherStyle {
    static func symbolName(_ condition: WeatherSnapshot.Condition) -> String {
        switch condition {
        case .clear: "sun.max.fill"
        case .cloudy: "cloud.fill"
        case .rain: "cloud.rain.fill"
        case .snow: "snowflake"
        case .fog: "cloud.fog.fill"
        case .storm: "cloud.bolt.rain.fill"
        }
    }

    /// Page background: light and dark variants.
    static func background(_ condition: WeatherSnapshot.Condition) -> UIColor {
        let (light, dark) = hexes(condition)
        return UIColor { traits in UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light) }
    }

    /// Dark navy on the light backgrounds, white on dark ones (and always white on storm).
    static func textColor(_ condition: WeatherSnapshot.Condition) -> UIColor {
        UIColor { traits in
            if condition == .storm || traits.userInterfaceStyle == .dark { return .white }
            return UIColor(hex: 0x0B1630)
        }
    }

    /// The background resolved for `traits` as plain numbers, ready for `blend`.
    static func rgba(_ condition: WeatherSnapshot.Condition, traits: UITraitCollection) -> RGBA {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        background(condition).resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        return RGBA(r: Double(r), g: Double(g), b: Double(b), a: Double(a))
    }

    private static func hexes(_ condition: WeatherSnapshot.Condition) -> (light: UInt32, dark: UInt32) {
        switch condition {
        case .clear: (0xBFE3FF, 0x1D4E89)   // sky blue
        case .cloudy: (0xD3DCE8, 0x2C3A4F)  // soft grey-blue
        case .rain: (0x9DBBE0, 0x1B3358)    // deeper blue
        case .snow: (0xEAF4FB, 0x34506B)    // icy white-blue
        case .fog: (0xE3E6EA, 0x3A3F47)     // pale grey
        case .storm: (0x4A3A7A, 0x22183F)   // dark violet
        }
    }
}
