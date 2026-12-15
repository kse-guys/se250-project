import Combine
import UIKit

/// Create or edit one mood entry in a sheet: hero ball, mood picker, tag chips and a note (design 5.1).
/// It renders `LogMoodViewModel.state`, forwards input, and owns the sheet's dismissal rules.
final class EntryFormViewController: UIViewController, UIAdaptivePresentationControllerDelegate, UITextViewDelegate {
    /// Called once per dismissal: Save, Cancel/Discard or swipe-down. Today uses it to show the jar again.
    var onDismiss: (() -> Void)?

    private let viewModel: LogMoodViewModel
    private let motion: MotionPreferences
    private var haptics: HapticsPlaying?
    private var cancellables = Set<AnyCancellable>()
    private var hasDismissed = false
    private var renderedMood: MoodLevel??

    private lazy var cancelItem = UIBarButtonItem(
        systemItem: .cancel, primaryAction: UIAction { [weak self] _ in self?.cancelTapped() }
    )
    private lazy var saveItem: UIBarButtonItem = {
        let item = UIBarButtonItem(primaryAction: UIAction(title: "Save") { [weak self] _ in self?.viewModel.save() })
        item.style = .done  // bold
        return item
    }()
    private let savingIndicator = UIActivityIndicatorView(style: .medium)
    private lazy var savingItem = UIBarButtonItem(customView: savingIndicator)

    private let heroBall = MoodBallView(mood: .okay, size: .large)
    private let heroTitle = UILabel()
    private let heroStack = UIStackView()
    private var picker: MoodPickerView!
    private var chips: TagChipsView!
    private let errorLabel = UILabel()
    private let errorRow = UIStackView()
    private let noteView = UITextView()
    private let notePlaceholder = UILabel()

    /// - Parameter haptics: `nil` in the app: real haptics are made from this controller's view.
    init(viewModel: LogMoodViewModel, haptics: HapticsPlaying? = nil, motion: MotionPreferences) {
        self.viewModel = viewModel
        self.haptics = haptics
        self.motion = motion
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported: views are built in code")
    }

    deinit { Lifecycle.logDeinit(self) }

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        let haptics = haptics ?? UIKitHaptics(view: view)
        self.haptics = haptics
        view.backgroundColor = Theme.background
        navigationItem.leftBarButtonItem = cancelItem
        cancelItem.accessibilityIdentifier = "form.cancel"
        saveItem.accessibilityIdentifier = "form.save"
        savingIndicator.accessibilityLabel = "Saving"

        picker = MoodPickerView(idPrefix: "form.mood", haptics: haptics, motion: motion)
        chips = TagChipsView(haptics: haptics, motion: motion)
        picker.onSelect = { [weak self] in self?.viewModel.selectMood($0) }
        chips.onToggle = { [weak self] in self?.viewModel.toggleTag($0) }
        buildLayout()
        bind()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        viewModel.onAppear()
    }

    // MARK: - Binding

    private func bind() {
        viewModel.$state
            .sink { [weak self] in self?.render($0) }
            .store(in: &cancellables)
        viewModel.didFinish
            .sink { [weak self] in
                guard let self else { return }
                haptics?.play(.success)
                close()
            }
            .store(in: &cancellables)
    }

    private func render(_ state: EntryFormState) {
        navigationItem.title = state.title
        // While saving, a swipe would deallocate the form and cancel the save before the write.
        isModalInPresentation = state.hasChanges || state.isSaving

        if state.isSaving {
            savingIndicator.startAnimating()
            if navigationItem.rightBarButtonItem !== savingItem { navigationItem.rightBarButtonItem = savingItem }
        } else {
            savingIndicator.stopAnimating()
            if navigationItem.rightBarButtonItem !== saveItem { navigationItem.rightBarButtonItem = saveItem }
        }
        saveItem.isEnabled = state.canSave
        cancelItem.isEnabled = !state.isSaving

        renderHero(state.mood)
        picker.selected = state.mood
        picker.isEnabled = !state.isSaving
        chips.render(selected: state.tags, tint: state.mood?.baseColor ?? view.tintColor)
        chips.isUserInteractionEnabled = !state.isSaving

        if noteView.text != state.note { noteView.text = state.note }
        noteView.isEditable = !state.isSaving
        notePlaceholder.isHidden = !state.note.isEmpty

        errorLabel.text = state.errorMessage
        errorRow.isHidden = state.errorMessage == nil
    }

    /// The hero cross-dissolves to the new mood (0.2 s); with Reduce Motion it just changes.
    private func renderHero(_ mood: MoodLevel?) {
        guard renderedMood != .some(mood) else { return }
        let isFirstRender = renderedMood == nil
        renderedMood = .some(mood)
        let apply = { [heroBall, heroTitle] in
            if let mood { heroBall.mood = mood }
            heroBall.isHidden = mood == nil
            heroTitle.text = mood?.title ?? "How are you feeling?"
        }
        if isFirstRender || motion.isReduceMotionEnabled {
            apply()
        } else {
            UIView.transition(with: heroStack, duration: 0.2, options: .transitionCrossDissolve, animations: apply)
        }
    }

    // MARK: - Dismissal

    private func cancelTapped() {
        if viewModel.state.hasChanges {
            present(makeDiscardConfirmation(), animated: true)
        } else {
            close()
        }
    }

    /// "Discard changes?" as an action sheet (design 8). Anchored to Cancel, or the view, on iPad.
    func makeDiscardConfirmation() -> UIAlertController {
        let alert = UIAlertController(title: nil, message: "You have unsaved changes.", preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "Discard Changes", style: .destructive) { [weak self] _ in
            self?.confirmDiscard()
        })
        alert.addAction(UIAlertAction(title: "Keep Editing", style: .cancel))
        if let popover = alert.popoverPresentationController {
            popover.sourceView = view
            popover.sourceItem = cancelItem
        }
        return alert
    }

    /// The "Discard Changes" action. Internal so tests can run it without tapping the alert.
    func confirmDiscard() {
        close()
    }

    private func close() {
        guard !hasDismissed else { return }
        hasDismissed = true
        view.endEditing(true)
        guard let presenter = presentingViewController else {
            notifyDismissed()
            return
        }
        // Dismissing from the presenter tears down the sheet and anything on top of it (an alert) together.
        presenter.dismiss(animated: true) { [weak self] in self?.notifyDismissed() }
    }

    private func notifyDismissed() {
        let callback = onDismiss
        onDismiss = nil
        callback?()
    }

    // MARK: - UIAdaptivePresentationControllerDelegate

    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        guard !viewModel.state.isSaving else { return }
        present(makeDiscardConfirmation(), animated: true)
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        hasDismissed = true
        notifyDismissed()
    }

    // MARK: - UITextViewDelegate

    func textViewDidChange(_ textView: UITextView) {
        viewModel.updateNote(textView.text)
    }

    // MARK: - Layout

    private func buildLayout() {
        heroTitle.font = .preferredFont(forTextStyle: .title1)
        heroTitle.adjustsFontForContentSizeCategory = true
        heroTitle.textAlignment = .center
        heroTitle.numberOfLines = 0
        heroTitle.accessibilityTraits = .header
        heroBall.isAccessibilityElement = false
        heroBall.setContentHuggingPriority(.required, for: .vertical)
        heroStack.addArrangedSubview(heroBall)
        heroStack.addArrangedSubview(heroTitle)
        heroStack.axis = .vertical
        heroStack.alignment = .center
        heroStack.spacing = 8

        errorLabel.accessibilityIdentifier = "form.error"
        errorLabel.font = .preferredFont(forTextStyle: .footnote)
        errorLabel.adjustsFontForContentSizeCategory = true
        errorLabel.textColor = .systemRed
        errorLabel.numberOfLines = 0
        var dismissConfig = UIButton.Configuration.plain()
        dismissConfig.title = "Dismiss"
        let dismissButton = UIButton(configuration: dismissConfig, primaryAction: UIAction { [weak self] _ in
            self?.viewModel.dismissError()
        })
        dismissButton.setContentHuggingPriority(.required, for: .horizontal)
        dismissButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        errorRow.addArrangedSubview(errorLabel)
        errorRow.addArrangedSubview(dismissButton)
        errorRow.axis = .horizontal
        errorRow.alignment = .center
        errorRow.spacing = 8
        errorRow.isHidden = true

        let content = UIStackView(arrangedSubviews: [heroStack, picker, chips, errorRow])
        content.axis = .vertical
        content.spacing = Theme.spacing * 1.5
        content.setCustomSpacing(Theme.spacing, after: chips)
        content.translatesAutoresizingMaskIntoConstraints = false

        // The top part scrolls when large text needs more room; the note stays outside it (research 13).
        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = false
        scrollView.keyboardDismissMode = .interactive
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)

        noteView.accessibilityIdentifier = "form.note"
        noteView.accessibilityLabel = "Note"
        noteView.delegate = self
        noteView.font = .preferredFont(forTextStyle: .body)
        noteView.adjustsFontForContentSizeCategory = true
        noteView.backgroundColor = Theme.card
        noteView.layer.cornerRadius = Theme.cornerRadius
        noteView.textContainerInset = UIEdgeInsets(top: 14, left: 12, bottom: 14, right: 12)
        noteView.translatesAutoresizingMaskIntoConstraints = false

        notePlaceholder.text = "Add a note"
        notePlaceholder.font = .preferredFont(forTextStyle: .body)
        notePlaceholder.adjustsFontForContentSizeCategory = true
        notePlaceholder.textColor = .placeholderText
        notePlaceholder.isAccessibilityElement = false
        notePlaceholder.translatesAutoresizingMaskIntoConstraints = false
        noteView.addSubview(notePlaceholder)

        view.addSubview(scrollView)
        view.addSubview(noteView)

        let margins = view.layoutMarginsGuide
        let fitContent = scrollView.heightAnchor.constraint(equalTo: content.heightAnchor)
        fitContent.priority = .defaultHigh
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: Theme.spacing),
            scrollView.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            fitContent,

            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),

            noteView.topAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: Theme.spacing),
            noteView.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
            noteView.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
            noteView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -Theme.spacing),
            noteView.heightAnchor.constraint(greaterThanOrEqualToConstant: 120),

            notePlaceholder.topAnchor.constraint(equalTo: noteView.topAnchor, constant: 14),
            notePlaceholder.leadingAnchor.constraint(equalTo: noteView.leadingAnchor, constant: 17),
        ])
    }
}
