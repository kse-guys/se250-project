import Combine
import XCTest
@testable import MoodJournal

@MainActor
final class LogMoodViewModelTests: XCTestCase {
    private var repository: MockMoodRepository!
    private var weather: FakeWeatherProvider!
    private var finishCount: Int!
    private var cancellables: Set<AnyCancellable>!
    private var sut: LogMoodViewModel!

    override func setUpWithError() throws {
        repository = MockMoodRepository()
        weather = FakeWeatherProvider()
        finishCount = 0
        cancellables = []
    }

    private func makeSUT(mode: EntryFormMode = .new(nil)) {
        sut = LogMoodViewModel(
            mode: mode, repository: repository, weatherProvider: weather, now: { Fixtures.referenceDate }
        )
        sut.didFinish.sink { [weak self] in self?.finishCount += 1 }.store(in: &cancellables)
    }

    private let snapshot = WeatherSnapshot(condition: .rain, temperatureC: 7.5)

    // MARK: New entry

    func testNewModeWithoutMoodCannotSave() {
        makeSUT()
        XCTAssertFalse(sut.state.canSave)
        XCTAssertEqual(sut.state.title, "New entry")
    }

    func testNewModeWithPreselectedMoodCanSave() {
        makeSUT(mode: .new(.good))
        XCTAssertEqual(sut.state.mood, .good)
        XCTAssertTrue(sut.state.canSave)
        XCTAssertFalse(sut.state.hasChanges)
    }

    func testSaveNewSendsAllFieldsWithWeather() {
        weather.result = snapshot
        makeSUT()
        sut.selectMood(.great)
        sut.toggleTag(.sport)
        sut.toggleTag(.friends)
        sut.updateNote("  Great run  ")
        sut.save()

        let added = repository.added.first
        XCTAssertEqual(repository.added.count, 1)
        XCTAssertEqual(added?.mood, .great)
        XCTAssertEqual(added?.tags, [.sport, .friends])
        XCTAssertEqual(added?.note, "Great run")
        XCTAssertEqual(added?.date, Fixtures.referenceDate)
        XCTAssertEqual(added?.weather, weather.result)
    }

    func testSaveNewWithoutWeatherStillSaves() {
        weather.result = nil
        makeSUT(mode: .new(.okay))
        sut.save()

        XCTAssertEqual(repository.added.count, 1)
        XCTAssertNil(repository.added.first?.weather)
    }

    func testSaveSuccessEmitsDidFinish() {
        makeSUT(mode: .new(.okay))
        sut.save()
        XCTAssertEqual(finishCount, 1)
    }

    func testDoubleSaveWhileWeatherPendingAddsOnce() {
        let pending = PassthroughSubject<WeatherSnapshot?, Never>()
        weather.pending = pending
        makeSUT(mode: .new(.okay))

        sut.save()
        sut.save()
        XCTAssertTrue(sut.state.isSaving)
        XCTAssertFalse(sut.state.canSave)
        pending.send(snapshot)

        XCTAssertEqual(repository.added.count, 1)
        XCTAssertEqual(weather.fetchCount, 1)
        XCTAssertEqual(finishCount, 1)
    }

    func testRetryAfterFailureReusesDraftId() {
        makeSUT(mode: .new(.okay))
        repository.nextResult = .failure(.writeFailed("disk full"))
        sut.save()
        repository.nextResult = .success(())
        sut.save()

        XCTAssertEqual(repository.added.count, 2)
        XCTAssertEqual(repository.added[0].id, repository.added[1].id)
        XCTAssertEqual(finishCount, 1)
    }

    func testSaveFailureShowsMessageAndKeepsInputs() {
        makeSUT()
        sut.selectMood(.bad)
        sut.toggleTag(.work)
        sut.updateNote("Long day")
        repository.nextResult = .failure(.writeFailed("disk full"))
        sut.save()

        XCTAssertEqual(sut.state.errorMessage, "The entry could not be saved. Please try again.")
        XCTAssertFalse(sut.state.isSaving)
        XCTAssertEqual(sut.state.mood, .bad)
        XCTAssertEqual(sut.state.tags, [.work])
        XCTAssertEqual(sut.state.note, "Long day")
        XCTAssertEqual(finishCount, 0)
    }

    func testSaveClearsPreviousError() {
        makeSUT(mode: .new(.okay))
        repository.nextResult = .failure(.writeFailed("disk full"))
        sut.save()
        repository.nextResult = .success(())
        sut.save()

        XCTAssertNil(sut.state.errorMessage)
    }

    func testDismissErrorClearsMessage() {
        makeSUT(mode: .new(.okay))
        repository.nextResult = .failure(.writeFailed("disk full"))
        sut.save()
        sut.dismissError()

        XCTAssertNil(sut.state.errorMessage)
    }

    func testNoteIsTrimmedOnSave() {
        makeSUT(mode: .new(.okay))
        sut.updateNote("\n  hello world \n")
        sut.save()

        XCTAssertEqual(repository.added.first?.note, "hello world")
    }

    func testWhitespaceOnlyNoteIsSavedEmpty() {
        makeSUT(mode: .new(.okay))
        sut.updateNote("   \n  ")
        sut.save()

        XCTAssertEqual(repository.added.first?.note, "")
    }

    func testNoteIsCappedAt500CharactersWithoutSplittingEmoji() {
        makeSUT(mode: .new(.okay))
        let family = "👨‍👩‍👧‍👦"  // one Character, many unicode scalars
        sut.updateNote(String(repeating: "a", count: 499) + family + "tail")

        XCTAssertEqual(sut.state.note.count, 500)
        XCTAssertTrue(sut.state.note.hasSuffix(family))
        XCTAssertFalse(sut.state.note.hasSuffix("tail"))
    }

    func testOnAppearRequestsPermissionOnlyInNewMode() {
        makeSUT(mode: .new(nil))
        sut.onAppear()
        XCTAssertEqual(weather.requestCount, 1)

        makeSUT(mode: .edit(Fixtures.entry()))
        sut.onAppear()
        XCTAssertEqual(weather.requestCount, 1)
    }

    func testHasChangesInNewModeTracksInput() {
        makeSUT(mode: .new(.good))
        sut.selectMood(.bad)
        XCTAssertTrue(sut.state.hasChanges)
        sut.selectMood(.good)
        XCTAssertFalse(sut.state.hasChanges)
        sut.updateNote("  ")
        XCTAssertFalse(sut.state.hasChanges)
        sut.toggleTag(.study)
        XCTAssertTrue(sut.state.hasChanges)
    }

    // MARK: Edit

    func testEditPreloadsFieldsAndTitle() {
        let entry = Fixtures.entry(mood: .bad, tags: [.sleep], note: "Tired")
        makeSUT(mode: .edit(entry))

        XCTAssertEqual(sut.state.mood, .bad)
        XCTAssertEqual(sut.state.tags, [.sleep])
        XCTAssertEqual(sut.state.note, "Tired")
        XCTAssertEqual(sut.state.title, "Edit entry")
    }

    func testEditCannotSaveUntilChanged() {
        makeSUT(mode: .edit(Fixtures.entry(mood: .bad)))
        XCTAssertFalse(sut.state.canSave)
        XCTAssertFalse(sut.state.hasChanges)

        sut.selectMood(.good)
        XCTAssertTrue(sut.state.canSave)
        XCTAssertTrue(sut.state.hasChanges)
    }

    func testEditSaveKeepsIdDateWeatherAndCallsUpdate() {
        var entry = Fixtures.entry(daysAgo: 3, mood: .bad, tags: [.work], note: "Old")
        entry.weather = snapshot
        makeSUT(mode: .edit(entry))
        sut.selectMood(.great)
        sut.updateNote(" New ")
        sut.save()

        XCTAssertTrue(repository.added.isEmpty)
        let updated = repository.updated.first
        XCTAssertEqual(updated?.id, entry.id)
        XCTAssertEqual(updated?.date, entry.date)
        XCTAssertEqual(updated?.weather, snapshot)
        XCTAssertEqual(updated?.mood, .great)
        XCTAssertEqual(updated?.note, "New")
        XCTAssertEqual(finishCount, 1)
    }

    func testEditNeverFetchesWeather() {
        makeSUT(mode: .edit(Fixtures.entry(mood: .bad)))
        sut.selectMood(.good)
        sut.save()

        XCTAssertEqual(weather.fetchCount, 0)
        XCTAssertEqual(weather.requestCount, 0)
    }

    func testEditOfDeletedEntryShowsNotFound() {
        let entry = Fixtures.entry(mood: .bad)
        makeSUT(mode: .edit(entry))
        sut.selectMood(.good)
        repository.nextResult = .failure(.notFound(entry.id))
        sut.save()

        XCTAssertEqual(sut.state.errorMessage, "This entry no longer exists.")
        XCTAssertFalse(sut.state.isSaving)
        XCTAssertEqual(finishCount, 0)
    }

    // MARK: Lifecycle

    func testViewModelIsDeallocatedAfterSave() {
        let repository = repository!
        let weather = weather!
        assertDeallocated({
            LogMoodViewModel(mode: .new(.good), repository: repository, weatherProvider: weather)
        }, after: { viewModel in
            viewModel.onAppear()
            viewModel.save()
        })
    }
}
