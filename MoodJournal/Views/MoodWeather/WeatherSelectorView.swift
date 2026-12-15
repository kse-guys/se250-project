import UIKit

/// The row of six condition buttons under the pages: a small symbol plus a small ball (or a grey dot
/// when the condition has no entries). The highlight follows the pager's scroll progress.
final class WeatherSelectorView: UIView {
    var onSelect: ((Int) -> Void)?
    private(set) var highlightedIndex = 0
    private(set) var buttons: [UIButton] = []
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .horizontal
        stack.distribution = .fillEqually
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    func configure(pages: [WeatherSummary]) {
        buttons.forEach { $0.removeFromSuperview() }
        buttons = pages.enumerated().map { index, summary in makeButton(index: index, summary: summary) }
        buttons.forEach(stack.addArrangedSubview)
        setHighlight(index: highlightedIndex)
    }

    func setHighlight(index: Int) {
        highlightedIndex = index
        for (position, button) in buttons.enumerated() {
            let selected = position == index
            button.isSelected = selected
            button.backgroundColor = selected ? tintColor.withAlphaComponent(0.18) : .clear
            if selected {
                button.accessibilityTraits.insert(.selected)
            } else {
                button.accessibilityTraits.remove(.selected)
            }
        }
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        setHighlight(index: highlightedIndex)
    }

    private func makeButton(index: Int, summary: WeatherSummary) -> UIButton {
        let condition = summary.condition
        let button = UIButton(type: .custom)
        button.layer.cornerRadius = 16
        button.accessibilityIdentifier = "moodWeather.selector.\(condition.rawValue)"
        button.accessibilityLabel = condition.title
        button.addAction(UIAction { [weak self] _ in self?.onSelect?(index) }, for: .touchUpInside)

        let symbol = UIImageView(image: UIImage(systemName: WeatherStyle.symbolName(condition)))
        symbol.contentMode = .scaleAspectFit
        symbol.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 20, weight: .regular)

        let marker: UIView
        if let mood = summary.roundedMood {
            marker = MoodBallView(mood: mood, size: .small)
        } else {
            let dot = UIView()
            dot.backgroundColor = .systemGray3
            dot.layer.cornerRadius = 5
            dot.translatesAutoresizingMaskIntoConstraints = false
            dot.widthAnchor.constraint(equalToConstant: 10).isActive = true
            dot.heightAnchor.constraint(equalToConstant: 10).isActive = true
            marker = dot
        }

        let content = UIStackView(arrangedSubviews: [symbol, marker])
        content.axis = .vertical
        content.alignment = .center
        content.spacing = 4
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(content)
        NSLayoutConstraint.activate([
            content.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            content.centerYAnchor.constraint(equalTo: button.centerYAnchor),
        ])
        return button
    }
}
