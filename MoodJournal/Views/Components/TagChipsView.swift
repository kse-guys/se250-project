import UIKit

/// Wrapping pill chips, one per `MoodTag`. Selection is owned by the caller: tap calls `onToggle`,
/// the caller answers with `render(selected:tint:)`. Selected chips fill with the mood color (animation 4).
final class TagChipsView: UIView {
    var onToggle: ((MoodTag) -> Void)?

    private static let spacing: CGFloat = 8

    private let haptics: HapticsPlaying
    private let motion: MotionPreferences
    private var chips: [(tag: MoodTag, button: UIButton)] = []
    private var tint: UIColor = .systemBlue
    private var computedHeight: CGFloat = 0

    init(haptics: HapticsPlaying, motion: MotionPreferences = SystemMotionPreferences()) {
        self.haptics = haptics
        self.motion = motion
        super.init(frame: .zero)

        for tag in MoodTag.allCases {
            let button = UIButton(configuration: .plain())
            button.accessibilityIdentifier = "form.tag.\(tag.rawValue)"
            button.accessibilityLabel = tag.title
            button.configurationUpdateHandler = { [weak self] button in
                self?.style(button, tag: tag)
            }
            button.addAction(UIAction { [weak self] _ in
                guard let self else { return }
                haptics.play(.selection)
                onToggle?(tag)
            }, for: .touchUpInside)
            addSubview(button)
            chips.append((tag, button))
        }

        registerForTraitChanges(
            [UITraitUserInterfaceStyle.self, UITraitPreferredContentSizeCategory.self]
        ) { (self: Self, _) in
            self.chips.forEach { $0.button.setNeedsUpdateConfiguration() }
            self.setNeedsLayout()   // chip sizes change with the text size
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    func render(selected: Set<MoodTag>, tint: UIColor) {
        self.tint = tint
        let apply = {
            for (tag, button) in self.chips {
                button.isSelected = selected.contains(tag)
                button.accessibilityTraits = button.isSelected ? [.button, .selected] : .button
                button.setNeedsUpdateConfiguration()
                button.updateConfiguration()
            }
        }
        if motion.isReduceMotionEnabled {
            apply()
        } else {
            UIView.animate(withDuration: 0.2, animations: apply)
        }
    }

    private func style(_ button: UIButton, tag: MoodTag) {
        var config = UIButton.Configuration.plain()
        config.image = UIImage(systemName: tag.symbolName)
        config.imagePadding = 6
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14)
        var title = AttributedString(tag.title)
        title.font = UIFont.preferredFont(forTextStyle: .subheadline)
        config.attributedTitle = title
        config.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(textStyle: .subheadline)
        var background = UIBackgroundConfiguration.clear()
        background.cornerRadius = 100
        if button.isSelected {
            config.baseForegroundColor = .white
            background.backgroundColor = tint.resolvedColor(with: traitCollection)
        } else {
            config.baseForegroundColor = .label
            background.backgroundColor = .secondarySystemFill
        }
        config.background = background
        button.configuration = config
    }

    // MARK: - Flow layout

    override func layoutSubviews() {
        super.layoutSubviews()
        let height = layoutChips(in: bounds.width, apply: true)
        if height != computedHeight {
            computedHeight = height
            invalidateIntrinsicContentSize()
        }
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: computedHeight)
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        CGSize(width: size.width, height: layoutChips(in: size.width, apply: false))
    }

    /// Lays chips left to right, wrapping when the next chip does not fit. Returns the total height.
    @discardableResult
    private func layoutChips(in width: CGFloat, apply: Bool) -> CGFloat {
        guard width > 0 else { return 0 }
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for (_, button) in chips {
            var size = button.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
            size.width = min(size.width, width)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + Self.spacing
                rowHeight = 0
            }
            if apply { button.frame = CGRect(origin: CGPoint(x: x, y: y), size: size) }
            x += size.width + Self.spacing
            rowHeight = max(rowHeight, size.height)
        }
        return y + rowHeight
    }
}
