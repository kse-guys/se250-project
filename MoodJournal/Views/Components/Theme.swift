import UIKit

/// Shared colors and metrics for the Log screen (design spec section 7).
enum Theme {
    static let cornerRadius: CGFloat = 24
    static let spacing: CGFloat = 16

    /// `#EEF3FB` light, `#0F1424` dark.
    static let background = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0x0F1424) : UIColor(hex: 0xEEF3FB)
    }

    /// White light, `#1B2236` dark.
    static let card = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: 0x1B2236) : .white
    }

    static let secondaryText = UIColor.secondaryLabel
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
