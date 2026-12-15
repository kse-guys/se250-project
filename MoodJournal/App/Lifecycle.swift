import Foundation
import os

/// Debug-only lifecycle logging for the leak check (milestone 9).
///
/// Add one line to every view controller, view model and service:
///
/// ```swift
/// deinit { Lifecycle.logDeinit(self) }
/// ```
///
/// Then filter the Xcode console by `deinit`. Closing a pushed or presented screen should
/// print its view controller *and* its view model. If a line is missing, that object leaked.
nonisolated enum Lifecycle {
    private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "MoodJournal", category: "lifecycle")

    static func logDeinit(_ object: AnyObject) {
        #if DEBUG
        logger.debug("deinit \(String(describing: type(of: object)), privacy: .public)")
        #endif
    }
}
