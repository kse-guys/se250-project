import UIKit

/// Row of five mood buttons (ball + title). Wraps to two rows at accessibility text sizes.
/// Tapping asks the owner to select via `onSelect`; the owner sets `selected` back (design 6, animation 2).
final class MoodPickerView: UIView {
    var onSelect: ((MoodLevel) -> Void)?

    var selected: MoodLevel? {
        didSet { buttons.forEach { $0.isSelected = ($0.mood == selected) } }
    }

    var isEnabled: Bool = true {
        didSet { buttons.forEach { $0.isEnabled = isEnabled } }
    }

    private let haptics: HapticsPlaying
    private let motion: MotionPreferences
    private let buttons: [MoodChoiceButton]
    private let firstRow = UIStackView()
    private let secondRow = UIStackView()
    private let rows = UIStackView()
    private var isWrapped: Bool?

    init(idPrefix: String, haptics: HapticsPlaying, motion: MotionPreferences) {
        self.haptics = haptics
        self.motion = motion
        buttons = MoodLevel.allCases.map { MoodChoiceButton(mood: $0) }
        super.init(frame: .zero)

        for button in buttons {
            button.accessibilityIdentifier = "\(idPrefix).\(button.mood.rawValue)"
            button.addAction(UIAction { [weak self, weak button] _ in
                guard let self, let button else { return }
                handleTap(on: button)
            }, for: .touchUpInside)
        }

        for row in [firstRow, secondRow] {
            row.axis = .horizontal
            row.distribution = .fillEqually
            row.spacing = 8
        }
        rows.axis = .vertical
        rows.spacing = 12
        rows.translatesAutoresizingMaskIntoConstraints = false
        rows.addArrangedSubview(firstRow)
        rows.addArrangedSubview(secondRow)
        addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: topAnchor),
            rows.bottomAnchor.constraint(equalTo: bottomAnchor),
            rows.leadingAnchor.constraint(equalTo: leadingAnchor),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        arrangeButtons()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (self: Self, _) in
            self.arrangeButtons()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    private func arrangeButtons() {
        let wrap = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        guard wrap != isWrapped else { return }
        isWrapped = wrap
        let split = wrap ? 3 : buttons.count
        for (index, button) in buttons.enumerated() {
            (index < split ? firstRow : secondRow).addArrangedSubview(button)
        }
        secondRow.isHidden = !wrap
    }

    private func handleTap(on button: MoodChoiceButton) {
        guard isEnabled else { return }
        haptics.play(.lightImpact)
        if !motion.isReduceMotionEnabled { button.pop() }
        onSelect?(button.mood)
    }
}

/// One mood choice: a ball in a selection ring, with the mood title below.
private final class MoodChoiceButton: UIButton {
    let mood: MoodLevel
    private let ball: MoodBallView
    private let ring = UIView()
    private let titleText = UILabel()

    override var isSelected: Bool {
        didSet { updateState() }
    }

    override var isEnabled: Bool {
        didSet { updateState() }
    }

    init(mood: MoodLevel) {
        self.mood = mood
        ball = MoodBallView(mood: mood, size: .medium)
        super.init(frame: .zero)

        ball.isUserInteractionEnabled = false
        ball.isAccessibilityElement = false
        ball.translatesAutoresizingMaskIntoConstraints = false
        ring.isUserInteractionEnabled = false
        ring.layer.borderWidth = 3
        ring.layer.cornerRadius = 28
        ring.translatesAutoresizingMaskIntoConstraints = false
        ring.addSubview(ball)

        titleText.text = mood.title
        titleText.font = .preferredFont(forTextStyle: .caption1)
        titleText.adjustsFontForContentSizeCategory = true
        titleText.textColor = .label
        titleText.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [ring, titleText])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 4
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            ring.widthAnchor.constraint(equalToConstant: 56),
            ring.heightAnchor.constraint(equalToConstant: 56),
            ball.centerXAnchor.constraint(equalTo: ring.centerXAnchor),
            ball.centerYAnchor.constraint(equalTo: ring.centerYAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        accessibilityLabel = mood.title
        updateState()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.setNeedsLayout()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let color: UIColor = isSelected ? .label : .clear
        ring.layer.borderColor = color.resolvedColor(with: traitCollection).cgColor
    }

    /// Traits and dimming follow `isSelected` / `isEnabled` at once; the ring color waits for layout.
    private func updateState() {
        var traits: UIAccessibilityTraits = .button
        if isSelected { traits.insert(.selected) }
        if !isEnabled { traits.insert(.notEnabled) }
        accessibilityTraits = traits
        alpha = isEnabled ? 1 : 0.5
        setNeedsLayout()
    }

    /// Squash, then spring back (design 6, animation 2).
    func pop() {
        ball.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        UIView.animate(
            withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.5,
            initialSpringVelocity: 0, options: [.allowUserInteraction]
        ) {
            self.ball.transform = .identity
        }
    }
}
