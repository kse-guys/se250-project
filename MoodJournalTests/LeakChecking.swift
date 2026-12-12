import XCTest

extension XCTestCase {
    /// Fails if the object made by `make` is still alive after every reference to it is dropped.
    ///
    /// This is the automated deallocation proof for the leak check (milestone 9). Use it once
    /// per view model and once per pushed or presented view controller:
    ///
    /// ```swift
    /// func testViewModelIsDeallocated() {
    ///     assertDeallocated({ LogMoodViewModel(repository: MockMoodRepository()) }) { viewModel in
    ///         viewModel.save()           // exercise the bindings that could form a cycle
    ///     }
    /// }
    ///
    /// func testViewControllerIsDeallocated() {
    ///     assertDeallocated({ HistoryViewController(viewModel: …) }) { $0.loadViewIfNeeded() }
    /// }
    /// ```
    ///
    /// Work scheduled on the main queue (for example a Combine delivery) may hold the object
    /// for a moment, so the main run loop is given up to `timeout` to let it go.
    func assertDeallocated<Object: AnyObject>(
        _ make: () -> Object,
        after use: (Object) -> Void = { _ in },
        timeout: TimeInterval = 1,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        weak var weakObject: Object?
        autoreleasepool {
            let object = make()
            weakObject = object
            use(object)
        }

        let deadline = Date().addingTimeInterval(timeout)
        while weakObject != nil && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }

        XCTAssertNil(
            weakObject,
            "\(Object.self) was not deallocated. Look for a retain cycle: a closure capturing self "
                + "without [weak self], assign(to:on: self), or a strong delegate.",
            file: file,
            line: line
        )
    }
}
