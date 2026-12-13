import UIKit

/// Card under the picker showing today's newest entry. Tapping it opens the edit form.
/// Not tappable while loading, empty or after a failed read.
final class LatestEntryCardView: UIControl {
    var onTap: (() -> Void)?

    private let ball = MoodBallView(mood: .okay, size: .medium)
    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let weatherView = UIImageView()
    private let chevron = UIImageView(image: UIImage(systemName: "chevron.right"))
    private let content = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityIdentifier = "today.latest"
        backgroundColor = Theme.card
        layer.cornerRadius = Theme.cornerRadius
        layer.shadowOffset = CGSize(width: 0, height: 4)
        layer.shadowRadius = 12

        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.textColor = .label
        detailLabel.font = .preferredFont(forTextStyle: .footnote)
        detailLabel.textColor = Theme.secondaryText
        for label in [titleLabel, detailLabel] {
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
        }
        weatherView.tintColor = Theme.secondaryText
        weatherView.contentMode = .scaleAspectFit
        weatherView.setContentHuggingPriority(.required, for: .horizontal)
        chevron.tintColor = Theme.secondaryText
        chevron.setContentHuggingPriority(.required, for: .horizontal)

        let texts = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        texts.axis = .vertical
        texts.spacing = 2
        content.axis = .horizontal
        content.alignment = .center
        content.spacing = 12
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        [ball, texts, weatherView, chevron].forEach(content.addArrangedSubview)
        addSubview(content)
        let inset = Theme.spacing
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: topAnchor, constant: inset),
            content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -inset),
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset),
            content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 44 + 2 * inset),
            // Same hugging as the text column, so without these the stack stretches the ball wide.
            ball.widthAnchor.constraint(equalToConstant: MoodBallView.Size.medium.diameter),
            ball.heightAnchor.constraint(equalTo: ball.widthAnchor),
        ])

        addAction(UIAction { [weak self] _ in
            guard let self, isEnabled else { return }
            onTap?()
        }, for: .touchUpInside)

        isAccessibilityElement = true
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.setNeedsLayout()
        }
        render(nil, phase: .loading)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0 : 0.08
    }

    func render(_ entry: MoodEntry?, phase: TodayState.Phase) {
        switch phase {
        case .loading:
            showStatic(text: nil)
        case .readFailed(let message):
            showStatic(text: message)
        case .ready:
            if let entry {
                showEntry(entry)
            } else {
                showStatic(text: "Tap a mood above to log how you feel.")
            }
        }
    }

    // MARK: - States

    private func showStatic(text: String?) {
        isEnabled = false
        content.isHidden = text == nil
        ball.isHidden = true
        weatherView.isHidden = true
        chevron.isHidden = true
        detailLabel.isHidden = true
        titleLabel.text = text
        titleLabel.font = .preferredFont(forTextStyle: .body)
        titleLabel.textColor = Theme.secondaryText
        isAccessibilityElement = text != nil
        accessibilityLabel = text
        // Still a disabled control: without `.notEnabled` the accessibility audit flags it.
        accessibilityTraits = [.staticText, .notEnabled]
    }

    private func showEntry(_ entry: MoodEntry) {
        isEnabled = true
        content.isHidden = false
        ball.isHidden = false
        ball.mood = entry.mood
        chevron.isHidden = false
        detailLabel.isHidden = false

        let tags = MoodTag.allCases.filter { entry.tags.contains($0) }.map(\.title)
        let time = entry.date.formatted(.dateTime.hour().minute())
        titleLabel.text = entry.mood.title
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.textColor = .label
        detailLabel.text = tags.isEmpty ? time : "\(tags.joined(separator: ", ")) · \(time)"

        if let weather = entry.weather {
            weatherView.image = UIImage(systemName: WeatherStyle.symbolName(weather.condition))
            weatherView.isHidden = false
        } else {
            weatherView.isHidden = true
        }

        isAccessibilityElement = true
        accessibilityLabel = "Latest: \(entry.mood.title), \(tags.isEmpty ? "no tags" : tags.joined(separator: " and ")), \(time). Edit"
        accessibilityTraits = .button
    }
}
