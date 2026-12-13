import Combine
import UIKit
import XCTest
@testable import MoodJournal

@MainActor
final class AppearanceStoreTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var sut: UserDefaultsAppearanceStore!
    private var cancellables = Set<AnyCancellable>()

    override func setUpWithError() throws {
        suiteName = "AppearanceStoreTests-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        sut = UserDefaultsAppearanceStore(defaults: defaults)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
        cancellables.removeAll()
        sut = nil
        defaults = nil
        suiteName = nil
    }

    func testDefaultsToSystemWhenNothingIsStored() {
        XCTAssertEqual(sut.mode, .system)
    }

    func testModePersistsAcrossInstances() {
        sut.mode = .dark

        let second = UserDefaultsAppearanceStore(defaults: defaults)

        XCTAssertEqual(second.mode, .dark)
    }

    func testUnknownStoredValueFallsBackToSystem() {
        defaults.set("sepia", forKey: "appearanceMode")

        XCTAssertEqual(UserDefaultsAppearanceStore(defaults: defaults).mode, .system)
    }

    func testChangesEmitsEachNewMode() {
        var received: [AppearanceMode] = []
        sut.changes.sink { received.append($0) }.store(in: &cancellables)

        sut.mode = .light
        sut.mode = .dark

        XCTAssertEqual(received, [.light, .dark])
    }

    func testChangesDoesNotReplayTheCurrentMode() {
        sut.mode = .dark
        var received: [AppearanceMode] = []
        sut.changes.sink { received.append($0) }.store(in: &cancellables)

        XCTAssertTrue(received.isEmpty)
    }

    func testModesMapToInterfaceStylesAndTitles() {
        XCTAssertEqual(AppearanceMode.allCases.map(\.title), ["System", "Light", "Dark"])
        XCTAssertEqual(
            AppearanceMode.allCases.map(\.userInterfaceStyle),
            [.unspecified, .light, .dark]
        )
    }
}
