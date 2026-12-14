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
    private let faceLayer = CAShapeLayer()       // the mouth, stroked
    private let eyesLayer = CAShapeLayer()       // two filled dots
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
        eyesLayer.strokeColor = nil
        layer.addSublayer(eyesLayer)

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
        faceLayer.strokeColor = Self.faceColor.cgColor
        faceLayer.lineWidth = max(1.5, rect.width * 0.06)
        faceLayer.path = mouthPath(in: rect).cgPath

        eyesLayer.frame = rect
        eyesLayer.fillColor = Self.faceColor.cgColor
        eyesLayer.path = eyesPath(in: rect).cgPath
    }

    /// Deep navy on every ball colour, in light and dark mode (the presentation's ink, `#14213D`).
    private static let faceColor = UIColor(hex: 0x14213D)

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

    /// Two solid round eyes, the same for every mood: the mouth alone carries the feeling.
    private func eyesPath(in rect: CGRect) -> UIBezierPath {
        let w = rect.width, h = rect.height
        let radius = max(1.2, w * 0.065)
        let path = UIBezierPath()
        for x in [w * 0.33, w * 0.67] {
            path.append(UIBezierPath(ovalIn: CGRect(x: x - radius, y: h * 0.4 - radius, width: radius * 2, height: radius * 2)))
        }
        return path
    }

    /// One curve from a frown (awful) through a straight line (okay) to a wide smile (great).
    private func mouthPath(in rect: CGRect) -> UIBezierPath {
        let w = rect.width, h = rect.height
        let mouthY = h * 0.665
        let controlY: CGFloat
        switch mood {
        case .awful: controlY = 0.485
        case .bad: controlY = 0.595
        case .okay: controlY = 0.665
        case .good: controlY = 0.81
        case .great: controlY = 0.885
        }
        let path = UIBezierPath()
        path.move(to: CGPoint(x: w * 0.29, y: mouthY))
        path.addQuadCurve(to: CGPoint(x: w * 0.71, y: mouthY), controlPoint: CGPoint(x: w * 0.5, y: h * controlY))
        return path
    }
}
