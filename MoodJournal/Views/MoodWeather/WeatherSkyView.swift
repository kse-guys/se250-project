import UIKit

/// The animated sky behind one weather page: particles for rain, snow and fog, a flash for storm,
/// rotating rays for clear and a drifting cloud for cloudy (ADR 016).
/// Only the visible page animates; with Reduce Motion nothing moves at all.
final class WeatherSkyView: UIView {
    let condition: WeatherSnapshot.Condition
    /// For tests: the emitters this sky owns (empty for clear and cloudy).
    private(set) var emitterLayers: [CAEmitterLayer] = []

    private var specs: [CellSpec] = []
    private var isRunning = false
    /// The running state the emitters and animations last got; `nil` until the first apply.
    private var appliedRunning: Bool?
    private let raysLayer = CAShapeLayer()
    private let cloudLayer = CALayer()
    private let flashLayer = CALayer()

    private struct CellSpec {
        let image: CGImage?
        let birthRate: Float
        let lifetime: Float
        let velocity: CGFloat
        let velocityRange: CGFloat
        let emissionLongitude: CGFloat
        let scale: CGFloat
        let scaleRange: CGFloat
        let alpha: Float
        let spin: CGFloat
    }

    init(condition: WeatherSnapshot.Condition) {
        self.condition = condition
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        clipsToBounds = true
        isAccessibilityElement = false
        buildContent()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    /// Starts or stops the animation. Reduce Motion always means stopped.
    /// Asking for the state it is already in changes nothing, so running rain is not restarted.
    func setAnimating(_ on: Bool, reduceMotion: Bool) {
        let running = on && !reduceMotion
        guard running != appliedRunning else { return }
        isRunning = running
        apply()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { apply() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let rect = bounds
        for emitter in emitterLayers {
            emitter.frame = rect
            if condition == .fog {
                emitter.emitterShape = .rectangle
                emitter.emitterPosition = CGPoint(x: rect.midX, y: rect.midY)
                emitter.emitterSize = rect.size
            } else {
                emitter.emitterShape = .line
                emitter.emitterPosition = CGPoint(x: rect.midX, y: -10)
                emitter.emitterSize = CGSize(width: rect.width, height: 1)
            }
        }
        flashLayer.frame = rect

        let side = max(rect.width, rect.height) * 1.2
        raysLayer.bounds = CGRect(x: 0, y: 0, width: side, height: side)
        raysLayer.position = CGPoint(x: rect.midX, y: rect.height * 0.35)
        raysLayer.path = Self.raysPath(side: side).cgPath

        cloudLayer.bounds = CGRect(x: 0, y: 0, width: 160, height: 100)
        cloudLayer.position = CGPoint(x: rect.midX, y: rect.height * 0.3)
    }

    // MARK: - Build

    private func buildContent() {
        switch condition {
        case .rain:
            addEmitters([Self.rainSpec(light: false)])
        case .storm:
            addEmitters([Self.rainSpec(light: true)])
            flashLayer.backgroundColor = UIColor.white.cgColor
            flashLayer.opacity = 0
            layer.addSublayer(flashLayer)
        case .snow:
            addEmitters([CellSpec(
                image: Self.circleImage(diameter: 8), birthRate: 18, lifetime: 14, velocity: 40, velocityRange: 15,
                emissionLongitude: .pi / 2, scale: 0.8, scaleRange: 0.5, alpha: 0.9, spin: 0.5
            )])
        case .fog:
            addEmitters([CellSpec(
                image: Self.blobImage(diameter: 160), birthRate: 0.6, lifetime: 24, velocity: 12, velocityRange: 6,
                emissionLongitude: 0, scale: 1.4, scaleRange: 0.6, alpha: 0.25, spin: 0
            )])
        case .clear:
            raysLayer.fillColor = UIColor.white.withAlphaComponent(0.28).cgColor
            layer.addSublayer(raysLayer)
        case .cloudy:
            cloudLayer.contents = Self.cloudImage().cgImage
            cloudLayer.contentsGravity = .resizeAspect
            cloudLayer.opacity = 0.55
            layer.addSublayer(cloudLayer)
        }
    }

    private func addEmitters(_ newSpecs: [CellSpec]) {
        specs = newSpecs
        emitterLayers = newSpecs.map { _ in
            let emitter = CAEmitterLayer()
            layer.addSublayer(emitter)
            return emitter
        }
    }

    // MARK: - Run / stop

    private func apply() {
        appliedRunning = isRunning
        for (emitter, spec) in zip(emitterLayers, specs) {
            emitter.emitterCells = [makeCell(spec, running: isRunning)]
        }
        isRunning ? startAnimations() : stopAnimations()
    }

    private func makeCell(_ spec: CellSpec, running: Bool) -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = spec.image
        cell.birthRate = running ? spec.birthRate : 0
        cell.lifetime = spec.lifetime
        cell.velocity = spec.velocity
        cell.velocityRange = spec.velocityRange
        cell.emissionLongitude = spec.emissionLongitude
        cell.emissionRange = condition == .fog ? .pi * 2 : 0.15
        cell.scale = spec.scale
        cell.scaleRange = spec.scaleRange
        cell.alphaSpeed = 0
        cell.color = UIColor.white.withAlphaComponent(CGFloat(spec.alpha)).cgColor
        cell.spin = spec.spin
        cell.spinRange = spec.spin
        return cell
    }

    private func startAnimations() {
        switch condition {
        case .clear:
            guard raysLayer.animation(forKey: "rotate") == nil else { return }
            let rotate = CABasicAnimation(keyPath: "transform.rotation.z")
            rotate.fromValue = 0
            rotate.toValue = CGFloat.pi * 2
            rotate.duration = 90
            rotate.repeatCount = .infinity
            raysLayer.add(rotate, forKey: "rotate")
        case .cloudy:
            guard cloudLayer.animation(forKey: "drift") == nil else { return }
            let drift = CABasicAnimation(keyPath: "transform.translation.x")
            drift.fromValue = -40
            drift.toValue = 40
            drift.duration = 12
            drift.autoreverses = true
            drift.repeatCount = .infinity
            drift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            cloudLayer.add(drift, forKey: "drift")
        case .storm:
            guard flashLayer.animation(forKey: "flash") == nil else { return }
            // A short double flash, then a long pause (about 4 s per cycle).
            let flash = CAKeyframeAnimation(keyPath: "opacity")
            flash.values = [0, 0, 0.75, 0, 0.5, 0, 0]
            flash.keyTimes = [0, 0.7, 0.72, 0.76, 0.78, 0.84, 1]
            flash.duration = 4
            flash.repeatCount = .infinity
            flashLayer.add(flash, forKey: "flash")
        case .rain, .snow, .fog:
            break
        }
    }

    private func stopAnimations() {
        raysLayer.removeAllAnimations()
        cloudLayer.removeAllAnimations()
        flashLayer.removeAllAnimations()
    }

    // MARK: - Generated art (no asset catalog)

    private static func rainSpec(light: Bool) -> CellSpec {
        CellSpec(
            image: dropImage(), birthRate: light ? 140 : 90, lifetime: 2.2, velocity: 520, velocityRange: 120,
            emissionLongitude: .pi / 2, scale: 1, scaleRange: 0.3, alpha: 0.7, spin: 0
        )
    }

    private static func dropImage() -> CGImage? {
        let size = CGSize(width: 2, height: 16)
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 1).fill()
        }.cgImage
    }

    private static func circleImage(diameter: CGFloat) -> CGImage? {
        let size = CGSize(width: diameter, height: diameter)
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.white.setFill()
            UIBezierPath(ovalIn: CGRect(origin: .zero, size: size)).fill()
        }.cgImage
    }

    /// A white disc that fades to transparent at the edge: one fog wisp.
    private static func blobImage(diameter: CGFloat) -> CGImage? {
        let size = CGSize(width: diameter, height: diameter)
        return UIGraphicsImageRenderer(size: size).image { context in
            let colors = [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
            let center = CGPoint(x: diameter / 2, y: diameter / 2)
            context.cgContext.drawRadialGradient(
                gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: diameter / 2, options: []
            )
        }.cgImage
    }

    private static func cloudImage() -> UIImage {
        let configuration = UIImage.SymbolConfiguration(pointSize: 120, weight: .regular)
        let symbol = UIImage(systemName: "cloud.fill", withConfiguration: configuration)?
            .withTintColor(.white, renderingMode: .alwaysOriginal) ?? UIImage()
        return UIGraphicsImageRenderer(size: symbol.size).image { _ in symbol.draw(at: .zero) }
    }

    /// Twelve thin triangles fanning out from the centre.
    private static func raysPath(side: CGFloat) -> UIBezierPath {
        let path = UIBezierPath()
        let center = CGPoint(x: side / 2, y: side / 2)
        let radius = side / 2
        let count = 12
        for index in 0..<count {
            let angle = CGFloat(index) / CGFloat(count) * .pi * 2
            let half = CGFloat.pi / CGFloat(count) * 0.35
            path.move(to: center)
            path.addLine(to: CGPoint(x: center.x + cos(angle - half) * radius, y: center.y + sin(angle - half) * radius))
            path.addLine(to: CGPoint(x: center.x + cos(angle + half) * radius, y: center.y + sin(angle + half) * radius))
            path.close()
        }
        return path
    }
}
