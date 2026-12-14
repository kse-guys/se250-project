import Combine
import UIKit

final class AppTabBarController: UITabBarController {
    private let loadOutcome: AnyPublisher<LoadOutcome, Never>
    private let claimRecoveryNotice: () -> Bool
    private var subscription: AnyCancellable?
    private var recoveryPending = false
    private var isVisible = false

    init(repository: MoodRepository, claimRecoveryNotice: @escaping () -> Bool) {
        loadOutcome = repository.loadOutcomePublisher
        self.claimRecoveryNotice = claimRecoveryNotice
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    deinit { Lifecycle.logDeinit(self) }

    override func viewDidLoad() {
        super.viewDidLoad()
        subscription = loadOutcome.prefix(1).sink { [weak self] outcome in
            guard let self, case .recoveredFromCorruptFile = outcome else { return }
            recoveryPending = true
            presentRecoveryNoticeIfNeeded()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        isVisible = true
        presentRecoveryNoticeIfNeeded()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        isVisible = false
    }

    private func presentRecoveryNoticeIfNeeded() {
        guard recoveryPending, isVisible, viewIfLoaded?.window != nil, presentedViewController == nil else { return }
        recoveryPending = false
        guard claimRecoveryNotice() else { return }

        let alert = UIAlertController(
            title: "Journal Restored",
            message: "Your journal couldn't be read, so it was moved to a backup and a new one was started.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
