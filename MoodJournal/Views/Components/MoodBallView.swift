import UIKit

/// A glossy, round mood ball: radial gradient, white highlight and a face drawn with shape layers.
/// Layer colors are `CGColor`s, so they are resolved in `layoutSubviews`; a trait-change
/// registration asks for a new layout when the appearance changes.
/// An idle ball can shimmer: a soft diagonal light sweeps across it (design §6, animation 7).
final class MoodBallView: UIView {
    enum Size {
        case small, medium, large

        var diameter: CGFloat {
            switch self {
            case .small: 28
            case .medium: 44
            case .large: 96
            }
        }
    }

    var mood: MoodLevel {
        didSet {
            accessibilityLabel = mood.title
            setNeedsLayout()
        }
    }

    override var collisionBoundsType: UIDynamicItemCollisionBoundsType { .ellipse }

    static let shimmerKey = "shimmer"
    static let shimmerDuration: CFTimeInterval = 2.4

    /// `true` between `setShimmering(true)` and `setShimmering(false)`.
    private(set) var isShimmering = false

    private let size: Size
    private let gradientLayer = CAGradientLayer()
    private let highlightLayer = CAShapeLayer()
    private let faceLayer = CAShapeLayer()
    private let shimmerLayer = CAGradientLayer()

    init(mood: MoodLevel, size: Size) {
        self.mood = mood
        self.size = size
        super.init(frame: CGRect(x: 0, y: 0, width: size.diameter, height: size.diameter))

        gradientLayer.type = .radial
        gradientLayer.startPoint = CGPoint(x: 0.35, y: 0.3)
        gradientLayer.endPoint = CGPoint(x: 1.1, y: 1.1)
        layer.addSublayer(gradientLayer)

        highlightLayer.fillColor = UIColor.white.withAlphaComponent(0.55).cgColor
        layer.addSublayer(highlightLayer)

        // A diagonal band of light; the ball's round mask (masksToBounds) clips it to the ball.
        shimmerLayer.startPoint = CGPoint(x: 0, y: 0)
        shimmerLayer.endPoint = CGPoint(x: 1, y: 1)
        shimmerLayer.colors = [
            UIColor.white.withAlphaComponent(0).cgColor,
            UIColor.white.withAlphaComponent(0.35).cgColor,
            UIColor.white.withAlphaComponent(0).cgColor,
        ]
        shimmerLayer.locations = Self.shimmerStart
        shimmerLayer.isHidden = true
        layer.addSublayer(shimmerLayer)

        faceLayer.fillColor = nil
        faceLayer.lineCap = .round
        layer.addSublayer(faceLayer)

        layer.masksToBounds = true
        isAccessibilityElement = true
        accessibilityLabel = mood.title

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _: UITraitCollection) in
            self.setNeedsLayout()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: size.diameter, height: size.diameter)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let rect = bounds
        layer.cornerRadius = rect.width / 2

        gradientLayer.frame = rect
        gradientLayer.colors = [
            mood.highlightColor.resolvedColor(with: traitCollection).cgColor,
            mood.baseColor.resolvedColor(with: traitCollection).cgColor,
        ]

        highlightLayer.frame = rect
        highlightLayer.path = UIBezierPath(
            ovalIn: CGRect(x: rect.width * 0.2, y: rect.height * 0.1, width: rect.width * 0.38, height: rect.height * 0.2)
        ).cgPath

        shimmerLayer.frame = rect

        faceLayer.frame = rect
        faceLayer.strokeColor = UIColor.black.withAlphaComponent(0.7).cgColor
        faceLayer.lineWidth = max(1.5, rect.width * 0.055)
        faceLayer.path = facePath(in: rect).cgPath
    }

    // MARK: - Shimmer

    /// The band starts beyond the top-left corner and ends beyond the bottom-right one.
    private static let shimmerStart: [NSNumber] = [-0.6, -0.3, 0]
    private static let shimmerEnd: [NSNumber] = [1, 1.3, 1.6]

    func setShimmering(_ on: Bool) {
        guard on != isShimmering else { return }
        isShimmering = on
        shimmerLayer.isHidden = !on
        if on {
            addShimmerAnimation()
        } else {
            shimmerLayer.removeAnimation(forKey: Self.shimmerKey)
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // UIKit drops layer animations when the view leaves the window or the app goes to the background.
        if isShimmering, window != nil, shimmerLayer.animation(forKey: Self.shimmerKey) == nil {
            addShimmerAnimation()
        }
    }

    private func addShimmerAnimation() {
        let sweep = CABasicAnimation(keyPath: "locations")
        sweep.fromValue = Self.shimmerStart
        sweep.toValue = Self.shimmerEnd
        sweep.duration = Self.shimmerDuration
        sweep.repeatCount = .infinity
        // Each ball starts at a different point of the sweep, so a pile does not flash in sync.
        sweep.timeOffset = .random(in: 0..<Self.shimmerDuration)
        shimmerLayer.add(sweep, forKey: Self.shimmerKey)
    }

    // MARK: - Face

    /// Eyes plus a mouth curve whose bend goes from a deep frown (awful) to a wide smile (great).
    private func facePath(in rect: CGRect) -> UIBezierPath {
        let path = UIBezierPath()
        let w = rect.width, h = rect.height
        let eyeY = h * 0.45
        let eyeRadius = w * 0.04

        for x in [w * 0.34, w * 0.66] {
            if mood == .great {
                // Happy closed eyes: small upward arcs.
                path.move(to: CGPoint(x: x - w * 0.06, y: eyeY + h * 0.02))
                path.addQuadCurve(to: CGPoint(x: x + w * 0.06, y: eyeY + h * 0.02),
                                  controlPoint: CGPoint(x: x, y: eyeY - h * 0.06))
            } else {
                path.move(to: CGPoint(x: x + eyeRadius, y: eyeY))
                path.addArc(withCenter: CGPoint(x: x, y: eyeY), radius: eyeRadius, startAngle: 0, endAngle: .pi * 2, clockwise: true)
            }
        }

        let bend: CGFloat
        switch mood {
        case .awful: bend = -0.2
        case .bad: bend = -0.09
        case .okay: bend = 0
        case .good: bend = 0.1
        case .great: bend = 0.2
        }
        let mouthY = h * (bend < 0 ? 0.7 : 0.6)
        path.move(to: CGPoint(x: w * 0.32, y: mouthY))
        path.addQuadCurve(to: CGPoint(x: w * 0.68, y: mouthY),
                          controlPoint: CGPoint(x: w * 0.5, y: mouthY + h * bend * 2))
        return path
    }
}
