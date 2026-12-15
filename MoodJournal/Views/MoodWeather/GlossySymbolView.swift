import UIKit

/// An SF Symbol used as a mask over a radial gradient: the same glossy treatment as `MoodBallView`.
/// Gradient colors are `CGColor`s, so they are resolved in `layoutSubviews`.
final class GlossySymbolView: UIView {
    private let pointSize: CGFloat
    private let edgeColor: UIColor
    private let gradientLayer = CAGradientLayer()
    private let maskLayer = CALayer()
    private let symbolImage: UIImage?

    init(symbolName: String, pointSize: CGFloat, edgeColor: UIColor = UIColor(white: 0.82, alpha: 1)) {
        self.pointSize = pointSize
        self.edgeColor = edgeColor
        let configuration = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
        symbolImage = UIImage(systemName: symbolName, withConfiguration: configuration)?
            .withTintColor(.black, renderingMode: .alwaysOriginal)
        super.init(frame: CGRect(origin: .zero, size: symbolImage?.size ?? .zero))

        gradientLayer.type = .radial
        gradientLayer.startPoint = CGPoint(x: 0.35, y: 0.3)
        gradientLayer.endPoint = CGPoint(x: 1.1, y: 1.1)
        maskLayer.contentsGravity = .resizeAspect
        maskLayer.contents = symbolImage.flatMap { Self.render($0).cgImage }
        gradientLayer.mask = maskLayer
        layer.addSublayer(gradientLayer)

        isAccessibilityElement = false
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _: UITraitCollection) in
            self.setNeedsLayout()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    override var intrinsicContentSize: CGSize {
        symbolImage?.size ?? CGSize(width: pointSize, height: pointSize)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
        maskLayer.frame = gradientLayer.bounds
        maskLayer.contentsScale = traitCollection.displayScale
        gradientLayer.colors = [
            UIColor.white.cgColor,
            edgeColor.resolvedColor(with: traitCollection).cgColor,
        ]
    }

    /// Flattens the symbol into a bitmap so it works as a layer mask (alpha is what counts).
    private static func render(_ image: UIImage) -> UIImage {
        UIGraphicsImageRenderer(size: image.size).image { _ in image.draw(at: .zero) }
    }
}
