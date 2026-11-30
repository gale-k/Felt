import XCTest

final class FeltUITests: XCTestCase {
    @MainActor
    func testQuickCheckInAppearsInTodayAndJournal() {
        let app = launchWithEmptyJournal()
        saveTodayCheckIn(score: 4, in: app)

        // The dashboard and journal should both read the newly saved observation.
        let latestMood = element("today.latestMood", in: app)
        XCTAssertTrue(latestMood.waitForExistence(timeout: 8))
        XCTAssertTrue(latestMood.label.localizedCaseInsensitiveContains("Good"))

        activate(element("navigation.lately", in: app))
        XCTAssertTrue(element("journal.entry", in: app).waitForExistence(timeout: 8))
    }

    @MainActor
    func testEditingMoodUpdatesTheDashboard() {
        let app = launchWithEmptyJournal()
        saveTodayCheckIn(score: 4, in: app)

        activate(element("navigation.lately", in: app))
        activate(element("journal.entry", in: app))
        activate(element("journal.edit", in: app))
        activate(element("composer.mood.2", in: app))
        let save = element("composer.save", in: app)
        activate(save)
        XCTAssertTrue(save.waitForNonExistence(timeout: 8))

        // Updating an entry should leave one journal row and replace today's latest mood.
        activate(element("journal.close", in: app))
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "journal.entry").count, 1)
        activate(element("navigation.today", in: app))
        let latestMood = element("today.latestMood", in: app)
        XCTAssertTrue(latestMood.waitForExistence(timeout: 8))
        XCTAssertTrue(latestMood.label.localizedCaseInsensitiveContains("Bad"))
    }

    @MainActor
    func testStandaloneNoteCanBeSavedAndDeleted() {
        let app = launchWithEmptyJournal()
        activate(element("today.note", in: app))
        let title = element("composer.title", in: app)
        activate(title)
        title.typeText("A quiet morning")
        activate(element("composer.save", in: app))

        // The note saves without a mood. Deletion removes the saved entry from the timeline.
        activate(element("navigation.lately", in: app))
        let entry = element("journal.entry", in: app)
        activate(entry)
        XCTAssertTrue(app.staticTexts["A quiet morning"].waitForExistence(timeout: 8))
        activate(element("journal.actions", in: app))
        activate(element("journal.delete", in: app))
        activate(element("journal.confirmDelete", in: app))
        XCTAssertTrue(entry.waitForNonExistence(timeout: 8))
    }

    @MainActor
    func testUnfinishedMoodResumesFromDraft() {
        let app = launchWithEmptyJournal()
        let log = element("navigation.log", in: app)
        activate(log)
        activate(element("composer.mood.2", in: app))
        activate(element("composer.close", in: app))

        // The log action should offer the local draft with its selected mood intact.
        activate(log)
        activate(app.buttons["Continue Draft"].firstMatch)
        activate(element("composer.save", in: app))
        let latestMood = element("today.latestMood", in: app)
        XCTAssertTrue(latestMood.waitForExistence(timeout: 8))
        XCTAssertTrue(latestMood.label.localizedCaseInsensitiveContains("Bad"))
    }

    @MainActor
    private func launchWithEmptyJournal() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Every launch gets its own store so a failed test cannot change personal data.
        app.launchArguments += ["--uitesting-memory"]
        app.launch()
        return app
    }

    @MainActor
    private func saveTodayCheckIn(score: Int, in app: XCUIApplication) {
        let checkIn = element("today.mood.\(score)", in: app)
        activate(checkIn)
        activate(element("composer.save", in: app))
    }

    @MainActor
    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        // SwiftUI exposes rows as different accessibility element types across platforms.
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func activate(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 8), "Missing control \(element)", file: file, line: line)
        #if os(macOS)
        element.click()
        #else
        element.tap()
        #endif
    }
}
