import XCTest
@testable import MoodJournal

final class RepositoryErrorTests: XCTestCase {
    /// View models show `localizedDescription`, so every case needs a readable message
    /// that does not leak technical details such as file paths.
    func testEveryErrorHasAUserFacingMessage() {
        let errors: [RepositoryError] = [
            .notFound(UUID()),
            .readFailed("/private/var/…/entries.json: permission denied"),
            .writeFailed("NSCocoaErrorDomain 513")
        ]
        for error in errors {
            let message = error.localizedDescription
            XCTAssertFalse(message.isEmpty)
            XCTAssertFalse(message.contains("/"), "message leaks a path: \(message)")
            XCTAssertFalse(message.contains("NSCocoaErrorDomain"), "message leaks a code: \(message)")
        }
    }
}
