import UIKit

/// One History row: the entry's glossy mood ball, mood name, date and time, tags and note.
/// VoiceOver reads the row as one element; swipe actions become VoiceOver actions automatically.
final class HistoryEntryCell: UITableViewCell {
    static let reuseIdentifier = "HistoryEntryCell"

    private let ball = MoodBallView(mood: .okay, size: .medium)
    private let moodLabel = UILabel()
    private let dateLabel = UILabel()
    private let tagsLabel = UILabel()
    private let noteLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = Theme.card
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityHint = "Opens the entry to edit."

        ball.isAccessibilityElement = false
        ball.translatesAutoresizingMaskIntoConstraints = false
        ball.setContentHuggingPriority(.required, for: .horizontal)
        ball.setContentCompressionResistancePriority(.required, for: .horizontal)

        configure(moodLabel, style: .headline, color: .label)
        configure(dateLabel, style: .subheadline, color: Theme.secondaryText)
        configure(tagsLabel, style: .footnote, color: Theme.secondaryText)
        configure(noteLabel, style: .body, color: .label)
        noteLabel.numberOfLines = 3

        let text = UIStackView(arrangedSubviews: [moodLabel, dateLabel, tagsLabel, noteLabel])
        text.axis = .vertical
        text.spacing = 4
        text.setCustomSpacing(8, after: dateLabel)

        let row = UIStackView(arrangedSubviews: [ball, text])
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)

        NSLayoutConstraint.activate([
            ball.widthAnchor.constraint(equalToConstant: MoodBallView.Size.medium.diameter),
            ball.heightAnchor.constraint(equalToConstant: MoodBallView.Size.medium.diameter),
            row.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            row.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(with entry: MoodEntry) {
        ball.mood = entry.mood
        moodLabel.text = entry.mood.title
        // The week is in the section header, so the weekday and time are enough here;
        // VoiceOver still reads the full date.
        dateLabel.text = entry.date.formatted(.dateTime.weekday(.wide).hour().minute())

        let tags = MoodTag.allCases.filter(entry.tags.contains)
        tagsLabel.attributedText = Self.tagsText(tags)
        tagsLabel.isHidden = tags.isEmpty
        noteLabel.text = entry.note
        noteLabel.isHidden = entry.note.isEmpty

        accessibilityIdentifier = "history.entry.\(entry.id.uuidString)"
        accessibilityLabel = "\(entry.mood.title), \(entry.date.formatted(date: .complete, time: .shortened))"
        var details: [String] = []
        if !tags.isEmpty { details.append("Tags: " + tags.map(\.title).joined(separator: ", ")) }
        if !entry.note.isEmpty { details.append("Note: " + entry.note) }
        accessibilityValue = details.isEmpty ? nil : details.joined(separator: ". ")
    }

    /// Tag symbols and names, for example "💼 Work  🛏 Sleep", scaled with the footnote style.
    private static func tagsText(_ tags: [MoodTag]) -> NSAttributedString {
        let text = NSMutableAttributedString()
        let symbolConfiguration = UIImage.SymbolConfiguration(textStyle: .footnote)
        for (index, tag) in tags.enumerated() {
            if index > 0 { text.append(NSAttributedString(string: "   ")) }
            if let image = UIImage(systemName: tag.symbolName, withConfiguration: symbolConfiguration)?
                .withTintColor(Theme.secondaryText, renderingMode: .alwaysTemplate) {
                text.append(NSAttributedString(attachment: NSTextAttachment(image: image)))
                text.append(NSAttributedString(string: " "))
            }
            text.append(NSAttributedString(string: tag.title))
        }
        // Preferred fonts in the attributes, so the label still follows Dynamic Type.
        text.addAttributes(
            [.font: UIFont.preferredFont(forTextStyle: .footnote), .foregroundColor: Theme.secondaryText],
            range: NSRange(location: 0, length: text.length)
        )
        return text
    }

    private func configure(_ label: UILabel, style: UIFont.TextStyle, color: UIColor) {
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        label.numberOfLines = 0
    }
}
