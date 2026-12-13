import UIKit

/// "Mood by temperature": a smooth line through one dot per temperature bin.
/// x = temperature, y = mood 1...5. With fewer than two points it shows a message instead.
final class TemperatureChartView: UIView {
    /// For tests.
    private(set) var dotLayers: [CAShapeLayer] = []
    let emptyLabel = UILabel()

    private var points: [TemperaturePoint] = []
    let lineLayer = CAShapeLayer()
    private let gridLayer = CAShapeLayer()
    private(set) var axisLabels: [UILabel] = []
    private let lowBall = MoodBallView(mood: .awful, size: .small)
    private let highBall = MoodBallView(mood: .great, size: .small)

    private let ballInset: CGFloat = 36
    private let plotInsets = UIEdgeInsets(top: 20, left: 40, bottom: 28, right: 16)

    override init(frame: CGRect) {
        super.init(frame: frame)
        gridLayer.fillColor = nil
        gridLayer.lineWidth = 1
        layer.addSublayer(gridLayer)

        lineLayer.fillColor = nil
        lineLayer.lineWidth = 3
        lineLayer.lineCap = .round
        lineLayer.lineJoin = .round
        layer.addSublayer(lineLayer)

        emptyLabel.text = "Not enough data yet"
        emptyLabel.font = .preferredFont(forTextStyle: .subheadline)
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.textColor = Theme.secondaryText
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
        ])

        for ball in [lowBall, highBall] {
            ball.transform = CGAffineTransform(scaleX: 0.6, y: 0.6)
            ball.isAccessibilityElement = false
            addSubview(ball)
        }

        isAccessibilityElement = true
        accessibilityIdentifier = "moodWeather.chart"
        render([])
        registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitPreferredContentSizeCategory.self]) { (self: Self, _: UITraitCollection) in
            self.setNeedsLayout()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    func render(_ points: [TemperaturePoint]) {
        self.points = points
        let enough = points.count >= 2

        dotLayers.forEach { $0.removeFromSuperlayer() }
        dotLayers = enough ? points.map { _ in
            let dot = CAShapeLayer()
            layer.addSublayer(dot)
            return dot
        } : []

        axisLabels.forEach { $0.removeFromSuperview() }
        axisLabels = []
        if enough {
            for value in Self.axisValues(points) {
                let label = UILabel()
                label.text = Self.temperatureText(value)
                label.font = .preferredFont(forTextStyle: .caption2)
                label.textColor = Theme.secondaryText
                label.textAlignment = .center
                label.adjustsFontForContentSizeCategory = true
                label.accessibilityElementsHidden = true
                addSubview(label)
                axisLabels.append(label)
            }
        }

        emptyLabel.isHidden = enough
        lineLayer.isHidden = !enough
        gridLayer.isHidden = !enough
        lowBall.isHidden = !enough
        highBall.isHidden = !enough

        if let best = points.max(by: { $0.averageMood < $1.averageMood }), enough {
            accessibilityLabel = "Your mood is highest around \(Int(best.bucketStart)) °C"
        } else {
            accessibilityLabel = "Not enough data yet"
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard points.count >= 2 else { return }
        let plot = bounds.inset(by: plotInsets)
        guard plot.width > 0, plot.height > 0 else { return }

        let xs = points.map(\.bucketStart)
        let minX = xs.min() ?? 0, maxX = xs.max() ?? 1
        func position(x: Double, mood: Double) -> CGPoint {
            let fx = maxX == minX ? 0.5 : (x - minX) / (maxX - minX)
            let fy = (mood - 1) / 4
            return CGPoint(x: plot.minX + plot.width * CGFloat(fx), y: plot.maxY - plot.height * CGFloat(min(max(fy, 0), 1)))
        }

        gridLayer.frame = bounds
        lineLayer.frame = bounds
        gridLayer.strokeColor = UIColor.separator.resolvedColor(with: traitCollection).cgColor
        let grid = UIBezierPath()
        for mood in [1.0, 3.0, 5.0] {
            let y = position(x: minX, mood: mood).y
            grid.move(to: CGPoint(x: plot.minX, y: y))
            grid.addLine(to: CGPoint(x: plot.maxX, y: y))
        }
        gridLayer.path = grid.cgPath

        let positions = points.map { position(x: $0.bucketStart, mood: $0.averageMood) }
        lineLayer.strokeColor = tintColor.resolvedColor(with: traitCollection).cgColor
        lineLayer.path = Self.smoothPath(through: positions).cgPath

        for (index, dot) in dotLayers.enumerated() {
            let center = positions[index]
            let mood = MoodLevel(rawValue: Int(points[index].averageMood.rounded(.toNearestOrAwayFromZero))) ?? .okay
            dot.frame = bounds
            dot.path = UIBezierPath(ovalIn: CGRect(x: center.x - 6, y: center.y - 6, width: 12, height: 12)).cgPath
            dot.fillColor = mood.baseColor.resolvedColor(with: traitCollection).cgColor
            dot.strokeColor = Theme.card.resolvedColor(with: traitCollection).cgColor
            dot.lineWidth = 2
        }

        highBall.center = CGPoint(x: ballInset / 2 + 2, y: position(x: minX, mood: 5).y)
        lowBall.center = CGPoint(x: ballInset / 2 + 2, y: position(x: minX, mood: 1).y)

        let values = Self.axisValues(points)
        for (label, value) in zip(axisLabels, values) {
            label.sizeToFit()
            label.center = CGPoint(x: position(x: value, mood: 1).x, y: plot.maxY + 14)
        }
    }

    // MARK: - Helpers

    /// First, middle and last bucket: "-6°", "0°", "+4°".
    private static func axisValues(_ points: [TemperaturePoint]) -> [Double] {
        let xs = points.map(\.bucketStart)
        guard let lo = xs.min(), let hi = xs.max() else { return [] }
        return lo == hi ? [lo] : [lo, (lo + hi) / 2, hi]
    }

    private static func temperatureText(_ value: Double) -> String {
        let rounded = Int(value.rounded())
        if rounded > 0 { return "+\(rounded)°" }
        if rounded < 0 { return "\u{2212}\(abs(rounded))°" }
        return "0°"
    }

    /// Catmull-Rom spline converted to cubic Beziers.
    private static func smoothPath(through p: [CGPoint]) -> UIBezierPath {
        let path = UIBezierPath()
        guard let first = p.first else { return path }
        path.move(to: first)
        for i in 0..<(p.count - 1) {
            let p0 = i > 0 ? p[i - 1] : p[i]
            let p1 = p[i], p2 = p[i + 1]
            let p3 = i + 2 < p.count ? p[i + 2] : p2
            let c1 = CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6)
            let c2 = CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6)
            path.addCurve(to: p2, controlPoint1: c1, controlPoint2: c2)
        }
        return path
    }
}
