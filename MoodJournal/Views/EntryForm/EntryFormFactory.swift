import UIKit

/// Builds the entry form for a mode. Today (and later History) present whatever it returns (design 5.3).
typealias EntryFormFactory = (EntryFormMode) -> UIViewController

enum EntryForm {
    /// A page sheet with a navigation bar. The form is the sheet's presentation delegate, so it can
    /// confirm a swipe-down with changes and report every dismissal through `onDismiss`.
    static func makeFactory(
        repository: MoodRepository,
        weatherProvider: CurrentWeatherProviding,
        motion: MotionPreferences
    ) -> EntryFormFactory {
        // Strong captures are fine: the services are app-wide and never hold the factory.
        { mode in
            let viewModel = LogMoodViewModel(mode: mode, repository: repository, weatherProvider: weatherProvider)
            let form = EntryFormViewController(viewModel: viewModel, motion: motion)
            let navigation = UINavigationController(rootViewController: form)
            navigation.modalPresentationStyle = .pageSheet
            if let sheet = navigation.sheetPresentationController {
                sheet.detents = [.large()]
                sheet.prefersGrabberVisible = true
            }
            // Set before `present`, or the first swipe-down is not reported (research item 12).
            navigation.presentationController?.delegate = form
            return navigation
        }
    }
}
