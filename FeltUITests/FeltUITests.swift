import XCTest

final class FeltUITests: XCTestCase {
    #if os(iOS)
    @MainActor
    func testAnActivityInTheLogAdvancesAGoalStreak() {
        let app = launchWithEmptyJournal(arguments: ["-felt.today.habits", "YES"])
        let walking = starterID(.activity, 301)
        createGoal("Daily walk", linkedToWalking: walking, in: app)
        XCTAssertEqual(element("grow.goal", in: app).value as? String, "Outstanding")

        saveActivity(walking, in: app)
        // Saving in Log should refresh both Grow and the dashboard without a manual check-off.
        XCTAssertEqual(element("grow.goal", in: app).value as? String, "Completed from log")
        XCTAssertTrue(element("grow.currentStreak", in: app).label.contains("1 day"))
        XCTAssertTrue(element("grow.bestStreak", in: app).label.contains("1 day"))
        attachScreen("Goal completed by a logged activity")

        activate(element("navigation.today", in: app))
        let dashboard = element("today.goalProgress", in: app)
        reveal(dashboard, in: app)
        XCTAssertEqual(dashboard.label, "1 of 1 completed")
    }

    @MainActor
    func testLoggingAnActivityUnticksACheckedGoal() {
        let app = launchWithEmptyJournal(arguments: ["-felt.today.habits", "YES"])
        let walking = starterID(.activity, 301)
        createGoal("Rest day", linkedToWalking: walking, untickIfLogged: true, in: app)
        let goal = element("grow.goal", in: app)
        XCTAssertEqual(goal.value as? String, "Outstanding")
        activate(goal)
        XCTAssertEqual(goal.value as? String, "Completed")

        // The saved activity cancels the same day's check-off in both views.
        saveActivity(walking, in: app)
        XCTAssertEqual(goal.value as? String, "Incomplete from log")
        XCTAssertTrue(element("grow.currentStreak", in: app).label.contains("0 days"))
        attachScreen("Goal unticked by a logged activity")

        activate(element("navigation.today", in: app))
        let dashboard = element("today.goalProgress", in: app)
        reveal(dashboard, in: app)
        XCTAssertEqual(dashboard.label, "0 of 1 completed")
    }

    @MainActor
    func testGoalCanReconnectAnUnavailableLogItem() {
        let app = launchWithEmptyJournal()
        let walking = starterID(.activity, 301)
        let running = starterID(.activity, 302)
        createGoal("Daily movement", linkedToWalking: walking, in: app)

        // Archive the linked item so the goal editor offers a replacement.
        activate(element("navigation.log", in: app))
        let search = element("composer.search", in: app)
        activate(search)
        search.typeText("Walking")
        search.typeText("\n")
        let walkingTile = element("composer.activity.items.\(walking)", in: app)
        XCTAssertTrue(walkingTile.waitForExistence(timeout: 8))
        walkingTile.press(forDuration: 1.1)
        activate(app.buttons["Edit Walking"].firstMatch)
        let archive = app.switches["Archived"].firstMatch
        reveal(archive, in: app)
        archive.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
        XCTAssertEqual(archive.value as? String, "1")
        activate(element("tracking.definition.save", in: app))
        activate(element("composer.close", in: app))

        activate(app.buttons["Manage Daily movement"].firstMatch)
        activate(app.buttons["Edit goal"].firstMatch)
        activate(element("grow.chooseLogItems", in: app))
        activate(element("grow.unavailableLogItem.\(walking)", in: app))
        activate(app.buttons["Choose replacement"].firstMatch)
        let findReplacement = app.searchFields["Find a log item"].firstMatch
        activate(findReplacement)
        findReplacement.typeText("Running")
        activate(element("grow.logItem.\(running)", in: app))
        activate(element("grow.finishLogItems", in: app))
        activate(element("grow.saveGoal", in: app))

        // Future logs now complete the goal from the replacement item.
        saveActivity(running, in: app)
        XCTAssertEqual(element("grow.goal", in: app).value as? String, "Completed from log")
    }

    @MainActor
    private func createGoal(_ name: String, linkedToWalking walking: String, untickIfLogged: Bool = false,
                            in app: XCUIApplication) {
        activate(element("navigation.grow", in: app))
        activate(element("grow.newGoal", in: app))
        let title = element("grow.goalName", in: app)
        activate(title)
        title.typeText(name)
        activate(element("grow.goalSource", in: app))
        activate(app.buttons["Selected log items"].firstMatch)
        activate(element("grow.chooseLogItems", in: app))

        let search = app.searchFields["Find a log item"].firstMatch
        activate(search)
        search.typeText("Walking")
        activate(element("grow.logItem.\(walking)", in: app))
        let finish = element("grow.finishLogItems", in: app)
        if !finish.isHittable {
            // On iOS 26 the active search replaces the navigation bar with a close button.
            let close = app.buttons["close"].firstMatch
            activate(close.exists ? close : app.buttons["Cancel"].firstMatch)
        }
        activate(finish)
        if untickIfLogged {
            let option = app.switches["grow.untickIfLogged"].firstMatch
            reveal(option, in: app)
            XCTAssertTrue(option.waitForExistence(timeout: 8))
            // The accessibility frame includes the label. Tap the switch at the trailing edge.
            option.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
            XCTAssertEqual(option.value as? String, "1")
        }
        let saveGoal = element("grow.saveGoal", in: app)
        activate(saveGoal)
        XCTAssertTrue(saveGoal.waitForNonExistence(timeout: 8))
    }

    @MainActor
    private func saveActivity(_ id: String, in app: XCUIApplication) {
        activate(element("navigation.log", in: app))
        let activity = element("composer.activity.items.\(id)", in: app)
        reveal(activity, in: app)
        activate(activity)
        let saveEntry = element("composer.save", in: app)
        activate(saveEntry)
        XCTAssertTrue(saveEntry.waitForNonExistence(timeout: 8))
    }
    #endif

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
    func testInlineSearchAndSummaryEditOneDraft() {
        let app = launchWithEmptyJournal(arguments: ["-felt.appearance", "light"])
        let happy = starterID(.emotion, 0)
        let focused = starterID(.emotion, 109)
        let walking = starterID(.activity, 301)
        let television = starterID(.activity, 902)

        activate(element("navigation.log", in: app))
        let quickHappy = element("composer.emotion.items.\(happy)", in: app)
        activate(quickHappy)
        XCTAssertTrue(quickHappy.isSelected)
        attachScreen("Grouped composer")

        let search = element("composer.search", in: app)
        activate(search)
        search.typeText("Focused")
        let found = element("composer.emotion.items.\(focused)", in: app)
        activate(found)
        XCTAssertTrue(found.isSelected)
        activate(element("composer.search.clear", in: app))

        let emotions = element("composer.group.heading.emotions", in: app)
        activate(emotions)
        activate(element("composer.emotion.summary.\(happy)", in: app))
        XCTAssertTrue(element("composer.emotion.summary.\(focused)", in: app).exists)
        activate(emotions)

        let quickWalk = element("composer.activity.items.\(walking)", in: app)
        reveal(quickWalk, in: app)
        activate(quickWalk)
        XCTAssertTrue(quickWalk.isSelected)
        attachScreen("Inline activity groups")

        #if os(iOS)
        for _ in 0..<5 {
            if search.isHittable { break }
            app.swipeDown()
        }
        #endif
        activate(search)
        search.typeText("Watching TV")
        let foundTV = element("composer.activity.items.\(television)", in: app)
        activate(foundTV)
        XCTAssertTrue(foundTV.isSelected)
        attachScreen("In-place alias search")

        activate(element("composer.save", in: app))
        activate(element("navigation.lately", in: app))
        activate(element("journal.entry", in: app))
        XCTAssertTrue(app.staticTexts["Focused"].firstMatch.waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Walking")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Television")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts["Happy"].firstMatch.exists)
    }

    @MainActor
    func testTodayEditsTheLatestCheckInInPlace() {
        let app = launchWithEmptyJournal()
        saveTodayCheckIn(score: 4, in: app)
        activate(element("today.edit.checkIn", in: app))
        activate(element("composer.mood.2", in: app))
        activate(element("composer.save", in: app))
        XCTAssertTrue(element("today.latestMood", in: app).label.contains("Bad"))
        let lately = element("navigation.lately", in: app)
        // The iPad sidebar exposes the identifier on the decorative image.
        // Tapping its visible row label selects the same destination.
        activate(lately.elementType == .image ? app.staticTexts["lately."].firstMatch : lately)
        XCTAssertTrue(element("journal.entry", in: app).waitForExistence(timeout: 8))
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "journal.entry").count, 1)
    }

    @MainActor
    func testCloudSyncSettingsKeepLocalOnlyBuildUsable() {
        let app = launchWithEmptyJournal()
        activate(element("navigation.settings", in: app))
        let settings = element("settings.cloudSync", in: app)
        reveal(settings, in: app)
        activate(settings)
        let toggle = element("cloudSync.enabled", in: app)
        XCTAssertTrue(toggle.waitForExistence(timeout: 8))
        // In-memory UI fixtures must never connect to a real Apple Account.
        XCTAssertFalse(toggle.isEnabled)
    }

    @MainActor
    func testICloudBackupOpensTheSystemSavePicker() {
        let app = launchWithEmptyJournal()
        activate(element("navigation.settings", in: app))
        let settings = element("settings.backup", in: app)
        reveal(settings, in: app)
        activate(settings)
        let save = element("backup.save", in: app)
        XCTAssertTrue(save.waitForExistence(timeout: 8))
        XCTAssertFalse(save.isEnabled)
        // Exercise the default password-protected path through to Files.
        for label in ["Backup password", "Confirm password"] {
            let field = app.secureTextFields[label].firstMatch
            activate(field)
            field.typeText("test archive password")
        }
        XCTAssertTrue(save.isEnabled)
        activate(save)
        let picker = app.buttons["Save"].firstMatch
        if !picker.waitForExistence(timeout: 8) {
            attachScreen("Backup save picker")
            XCTFail(app.debugDescription)
        }
    }

    @MainActor
    func testThemedIconPickerBrowsesSearchesAndSavesChoices() {
        let app = launchWithEmptyJournal(arguments: ["-felt.appearance", "light"])
        activate(element("navigation.settings", in: app))
        let library = app.buttons["Tracking library"].firstMatch
        reveal(library, in: app)
        activate(library)
        activate(app.buttons["Activities"].firstMatch)
        let definition = app.buttons.containing(NSPredicate(format: "label BEGINSWITH %@", "Friends")).firstMatch
        activate(definition)

        let iconField = element("tracking.icon.field", in: app)
        activate(iconField)
        let moon = element("tracking.icon.collection.Moon & Stars", in: app)
        XCTAssertTrue(moon.waitForExistence(timeout: 8))
        attachScreen("Themed symbol collections")
        activate(moon)
        let crescentID = "tracking.icon.moonphase.waxing.crescent"
        activate(element(crescentID, in: app))
        XCTAssertTrue(iconField.waitForExistence(timeout: 8))
        XCTAssertEqual(iconField.value as? String, "moonphase.waxing.crescent")

        // Search spans every collection and accepts exact names outside the curated list.
        activate(iconField)
        let search = element("tracking.symbol.search", in: app)
        activate(search)
        search.typeText("waxing crescent")
        XCTAssertTrue(element(crescentID, in: app).waitForExistence(timeout: 8))
        XCTAssertTrue(element(crescentID, in: app).isSelected)
        activate(app.buttons["Clear search"])
        search.typeText("paperplane.fill")
        XCTAssertTrue(element("tracking.icon.paperplane.fill", in: app).waitForExistence(timeout: 8))
        activate(app.buttons["Cancel"].firstMatch)

        activate(iconField)
        activate(app.buttons["Emoji"].firstMatch)
        activate(element("tracking.icon.collection.Botanicals", in: app))
        activate(element("tracking.icon.🍄", in: app))
        XCTAssertTrue(iconField.waitForExistence(timeout: 8))
        XCTAssertEqual(iconField.value as? String, "🍄")
        activate(app.buttons["Save"].firstMatch)

        // Reopen the saved definition in the library to check the chosen value.
        activate(definition)
        XCTAssertTrue(iconField.waitForExistence(timeout: 8))
        XCTAssertEqual(iconField.value as? String, "🍄")
    }

    @MainActor
    func testEditingAnExistingActivityInLogUpdatesTheCurrentDraft() {
        let app = launchWithEmptyJournal()
        activate(element("navigation.log", in: app))
        let search = element("composer.search", in: app)
        activate(search)
        search.typeText("Walking")
        search.typeText("\n")
        let walkingID = starterID(.activity, 301)
        let walking = element("composer.activity.items.\(walkingID)", in: app)
        activate(walking)
        XCTAssertTrue(walking.isSelected)

        // Editing from a long press leaves the activity selected in the draft.
        #if os(iOS)
        walking.press(forDuration: 1.1)
        #else
        walking.rightClick()
        #endif
        activate(app.buttons["Edit Walking"].firstMatch)
        let name = app.textFields["Name"]
        activate(name)
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "Walking".count) + "Evening stroll")
        activate(element("tracking.icon.field", in: app))
        #if os(iOS)
        let allSymbols = element("tracking.icon.allSymbols", in: app)
        activate(allSymbols)
        activate(element("tracking.icon.category.animals", in: app))
        XCTAssertTrue(app.navigationBars["Animals"].waitForExistence(timeout: 8))
        // Return to global search and find a glyph by its keyword.
        activate(app.navigationBars["Animals"].buttons.firstMatch)
        activate(app.navigationBars["All Symbols"].buttons.firstMatch)
        #endif
        let icons = element("tracking.symbol.search", in: app)
        activate(icons)
        icons.typeText("pet friendly")
        activate(element("tracking.icon.teddybear", in: app))
        XCTAssertEqual(element("tracking.icon.field", in: app).value as? String, "teddybear")
        activate(element("tracking.definition.save", in: app))

        let clear = element("composer.search.clear", in: app)
        if clear.exists { activate(clear) }
        activate(element("composer.save", in: app))
        let lately = element("navigation.lately", in: app)
        // In the split view, the row label is the tappable element.
        activate(lately.elementType == .image ? app.staticTexts["lately."].firstMatch : lately)
        activate(element("journal.entry", in: app))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Evening stroll")).firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor
    func testHoldingAndDraggingLogIconsReordersThemAndKeepsEditAvailable() {
        let app = launchWithEmptyJournal(arguments: ["-felt.logging.emotionSubgroups", "NO"])
        activate(element("navigation.log", in: app))
        let happy = element("composer.emotion.items.\(starterID(.emotion, 0))", in: app)
        let calm = element("composer.emotion.items.\(starterID(.emotion, 7))", in: app)
        if !happy.waitForExistence(timeout: 3) {
            activate(element("composer.group.heading.emotions", in: app))
        }
        XCTAssertTrue(calm.waitForExistence(timeout: 8))
        reveal(happy, in: app)
        let previous = happy.frame
        let destination = calm.frame
        func expectMoved() {
            // The tiles animate after the drop. XCTest can return the pre-animation
            // frame even after the touch event has finished.
            let moved = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                let current = happy.frame
                return hypot(current.midX - previous.midX, current.midY - previous.midY) > 12
                    && hypot(current.midX - destination.midX, current.midY - destination.midY) < 12
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 10), .completed)
        }

        #if os(iOS)
        happy.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.55, thenDragTo: calm.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
        #else
        happy.click(forDuration: 0.55, thenDragTo: calm)
        #endif
        expectMoved()
        XCTAssertFalse(happy.isSelected)

        activate(element("composer.close", in: app))
        activate(element("navigation.log", in: app))
        XCTAssertTrue(happy.waitForExistence(timeout: 8))
        expectMoved()
        activate(happy)
        XCTAssertTrue(happy.isSelected)
        activate(happy)
        XCTAssertFalse(happy.isSelected)

        // Holding still opens the edit menu instead of making a selection or moving the tile.
        #if os(iOS)
        happy.press(forDuration: 1)
        #else
        happy.rightClick()
        #endif
        activate(app.buttons["Edit Happy"].firstMatch)
        activate(element("tracking.icon.field", in: app))
        let search = element("tracking.symbol.search", in: app)
        activate(search)
        search.typeText("tongue")
        XCTAssertTrue(element("tracking.icon.felt.tongue", in: app).waitForExistence(timeout: 8))
        XCTAssertTrue(element("tracking.icon.felt.face.tongue", in: app).exists)
        activate(app.buttons["Clear search"])
        search.typeText("coil")
        XCTAssertTrue(element("tracking.icon.felt.iud.hormonal", in: app).waitForExistence(timeout: 8))
        activate(element("tracking.icon.felt.iud.copper", in: app))
        XCTAssertEqual(element("tracking.icon.field", in: app).value as? String, "Copper IUD")
        activate(element("tracking.definition.save", in: app))
    }

    @MainActor
    func testSelectionStylesAreIndependentlyConfigurable() {
        let app = launchWithEmptyJournal(arguments: ["-felt.appearance", "dark"])
        activate(element("navigation.settings", in: app))
        activate(app.buttons["Selection Styles"].firstMatch)
        let styles = app.segmentedControls
        let emotions = styles.element(boundBy: 0)
        let activities = styles.element(boundBy: 1)
        let emotionPills = emotions.buttons["Pills"].firstMatch
        let activityTiles = activities.buttons["Icon tiles"].firstMatch
        XCTAssertTrue(emotions.buttons["Icon tiles"].firstMatch.isSelected)
        XCTAssertTrue(activityTiles.isSelected)
        activate(emotionPills)
        XCTAssertTrue(emotionPills.isSelected)
        XCTAssertTrue(activityTiles.isSelected)
        let preview = element("preview.emotion.\(starterID(.emotion, 0))", in: app)
        activate(preview)
        XCTAssertTrue(preview.isSelected)
        attachScreen("Dark selection style previews")
        let activityCircles = activities.buttons["Circle tiles"].firstMatch
        activate(activityCircles)
        XCTAssertTrue(activityCircles.isSelected)
        XCTAssertTrue(emotionPills.isSelected)
        attachScreen("Circle tiles appearance")
    }

    @MainActor
    func testMeasurementShortcutsStayCompactAndSaveAValue() {
        let app = launchWithEmptyJournal(arguments: ["-felt.appearance", "dark"])
        activate(app.buttons["Measure"].firstMatch)
        XCTAssertTrue(app.buttons["Add Measurement"].firstMatch.waitForExistence(timeout: 8))
        attachScreen("Measurement shortcuts in dark mode")

        // Each starter has a short label. A tall capsule signals that the form
        // squeezed the name into an unusably narrow column.
        for name in ["Energy", "Stress", "Anxiety", "Motivation"] {
            let shortcut = app.buttons[name].firstMatch
            XCTAssertTrue(shortcut.waitForExistence(timeout: 8), "Missing \(name) shortcut")
            XCTAssertLessThanOrEqual(shortcut.frame.height, 60, "\(name) should fit on a compact button")
        }

        activate(app.buttons["Energy"].firstMatch)
        XCTAssertTrue(app.staticTexts["No value"].firstMatch.waitForExistence(timeout: 8))
        activate(element("composer.measurement.exact", in: app))
        let value = element("composer.measurement.value", in: app)
        activate(value)
        value.typeText("7")
        activate(element("composer.measurement.done", in: app))
        activate(element("composer.save", in: app))
        activate(element("navigation.lately", in: app))
        activate(element("journal.entry", in: app))
        XCTAssertTrue(app.staticTexts["Energy · 7"].firstMatch.waitForExistence(timeout: 8))
    }

    @MainActor
    func testSleepQualityChoicesAreIndividuallyLoggable() {
        let app = launchWithEmptyJournal()
        activate(element("navigation.log", in: app))
        let search = element("composer.search", in: app)
        activate(search)
        search.typeText("sleep")
        // Search keeps these categorical choices independent of measurements.
        for label in ["Good sleep", "Medium sleep", "Bad sleep"] {
            let choice = app.buttons[label].firstMatch
            activate(choice)
            XCTAssertTrue(choice.isSelected)
        }
        attachScreen("Three independently selectable sleep choices")
        activate(element("composer.save", in: app))
        activate(element("navigation.lately", in: app))
        activate(element("journal.entry", in: app))
        for label in ["Good sleep", "Medium sleep", "Bad sleep"] {
            XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", label)).firstMatch.exists)
        }
    }

    @MainActor
    func testCatalogueCanDisableAndRestoreAStarterActivity() {
        let app = launchWithEmptyJournal()
        activate(element("navigation.log", in: app))
        let browse = element("composer.catalogue", in: app)
        let sleep = element("catalogue.group.sleep", in: app)
        let save = element("catalogue.add", in: app)

        // Open the same Suggested Groups screen both times so the second pass
        // checks the saved state and can restore the original choice.
        for wasEnabled in [true, false] {
            reveal(browse, in: app, maximumSwipes: 14)
            activate(browse)
            activate(sleep)
            let goodSleep = app.buttons["Good sleep"].firstMatch
            XCTAssertEqual(goodSleep.isSelected, wasEnabled)
            activate(goodSleep)
            XCTAssertEqual(goodSleep.isSelected, !wasEnabled)
            activate(save)
            XCTAssertTrue(save.waitForNonExistence(timeout: 8))
        }
    }

    @MainActor
    func testCatalogueEnablesOnlyTheChosenMoonActivity() {
        let app = launchWithEmptyJournal()
        activate(element("navigation.log", in: app))
        let browse = element("composer.catalogue", in: app)
        #if os(iOS)
        for _ in 0..<14 {
            if browse.isHittable { break }
            app.swipeUp()
        }
        #endif
        activate(browse)
        let search = app.searchFields.firstMatch
        activate(search)
        search.typeText("Full moon")
        activate(element("catalogue.group.moon", in: app))
        let full = app.buttons["Full moon"].firstMatch
        activate(full)
        XCTAssertTrue(full.isSelected)
        XCTAssertFalse(app.buttons["New moon"].firstMatch.isSelected)
        attachScreen("Optional Moon group selection")
        let add = element("catalogue.add", in: app)
        activate(add)
        XCTAssertTrue(add.waitForNonExistence(timeout: 8))

        // The new group appears inline and only the chosen activity is present.
        let fullMoon = app.buttons["Full moon"].firstMatch
        #if os(iOS)
        for _ in 0..<4 {
            if fullMoon.isHittable { break }
            app.swipeUp()
        }
        #endif
        activate(fullMoon)
        XCTAssertTrue(fullMoon.isSelected)
        XCTAssertFalse(app.buttons["New moon"].firstMatch.exists)
        activate(element("composer.save", in: app))
    }

    @MainActor
    func testLockedCatalogueRowDoesNotRevealPrivateEnabledCount() {
        let app = launchWithEmptyJournal(arguments: ["--uitesting-unlock-private"])
        activate(element("navigation.log", in: app))

        func openCatalogueRow() -> XCUIElement {
            let browse = element("composer.catalogue", in: app)
            reveal(browse, in: app, maximumSwipes: 14)
            activate(browse)
            let search = app.searchFields.firstMatch
            activate(search)
            search.typeText("Sexual wellbeing")
            let row = element("catalogue.group.sexual-wellbeing", in: app)
            XCTAssertTrue(row.waitForExistence(timeout: 8))
            return row
        }

        let initial = openCatalogueRow()
        let publicLabel = initial.label
        XCTAssertTrue(publicLabel.contains("Sexual wellbeing"))
        activate(initial)
        activatePrivateAccess(in: app)
        activate(app.buttons["Sex"].firstMatch)
        activate(element("catalogue.add", in: app))

        // Re-lock with the choice committed, then compare the accessible row.
        #if os(iOS)
        for _ in 0..<14 {
            if app.buttons.matching(identifier: "privacy.access").allElementsBoundByIndex.contains(where: \.isHittable) { break }
            app.swipeDown()
        }
        #endif
        activatePrivateAccess(in: app)
        let locked = openCatalogueRow()
        XCTAssertEqual(locked.label, publicLabel)
        XCTAssertFalse(locked.label.localizedCaseInsensitiveContains("enabled"))
    }

    #if os(iOS)
    @MainActor
    func testCancellingGroupPrivacyKeepsHistoryPublicUntilSave() {
        let app = launchWithEmptyJournal(arguments: ["--uitesting-unlock-private"])
        activate(element("navigation.log", in: app))
        let search = element("composer.search", in: app)
        activate(search)
        search.typeText("Friends")
        search.typeText("\n")
        activate(app.buttons["Friends"].firstMatch)
        activate(element("composer.save", in: app))

        activate(element("navigation.settings", in: app))
        let logging = app.buttons["Logging"].firstMatch
        reveal(logging, in: app)
        activate(logging)
        let groups = app.buttons["Manage activities groups"].firstMatch
        reveal(groups, in: app)
        activate(groups)
        activatePrivateAccess(in: app)
        let social = app.buttons["Social"].firstMatch
        reveal(social, in: app)
        activate(social)

        let sensitive = app.switches["Sensitive group"].firstMatch
        reveal(sensitive, in: app)
        XCTAssertEqual(sensitive.value as? String, "0")
        sensitive.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
        XCTAssertEqual(sensitive.value as? String, "1")
        activate(app.buttons["Cancel"].firstMatch)

        // Opening the editor again must read the persisted setting, with no change from Cancel.
        activate(social)
        reveal(sensitive, in: app)
        XCTAssertEqual(sensitive.value as? String, "0")
        sensitive.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.5)).tap()
        activate(app.buttons["Save"].firstMatch)

        activate(app.navigationBars["Activities groups"].buttons.firstMatch)
        activate(app.navigationBars["Logging"].buttons.firstMatch)
        activate(app.buttons["Done"].firstMatch)
        activate(element("navigation.lately", in: app))
        let entry = element("journal.entry", in: app)
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        activatePrivateAccess(in: app)
        XCTAssertTrue(entry.waitForNonExistence(timeout: 8))
    }
    #endif

    @MainActor
    func testSexualWellbeingEntryRequiresUnlockAndStaysOutOfSharing() {
        let app = launchWithEmptyJournal(arguments: ["--uitesting-unlock-private", "-felt.appearance", "dark"])
        activate(element("navigation.log", in: app))
        let browse = element("composer.catalogue", in: app)
        #if os(iOS)
        for _ in 0..<14 {
            if browse.isHittable { break }
            app.swipeUp()
        }
        #endif
        activate(browse)
        let search = app.searchFields.firstMatch
        activate(search)
        search.typeText("Sexual wellbeing")
        activate(element("catalogue.group.sexual-wellbeing", in: app))
        XCTAssertTrue(app.staticTexts["Private records"].firstMatch.waitForExistence(timeout: 8))

        // The simulator-only authentication fixture exercises both sides of the gate.
        activatePrivateAccess(in: app)
        activate(app.buttons["Sex"].firstMatch)
        attachScreen("Private catalogue in an authenticated session")
        activate(element("catalogue.add", in: app))
        let sex = app.buttons["Sex"].firstMatch
        reveal(sex, in: app)
        activate(sex)
        XCTAssertTrue(sex.isSelected)
        activate(element("composer.save", in: app))

        activate(element("navigation.lately", in: app))
        let entry = element("journal.entry", in: app)
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        activatePrivateAccess(in: app)
        XCTAssertTrue(entry.waitForNonExistence(timeout: 8))
        let emptyJournal = app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "Your notes, check-ins and records will appear here.")
        ).firstMatch
        XCTAssertTrue(emptyJournal.exists)
        attachScreen("Locked journal with no public records")
        activatePrivateAccess(in: app)
        activate(entry)
        activate(element("journal.actions", in: app))
        XCTAssertFalse(app.buttons["Share"].firstMatch.exists)
        XCTAssertTrue(element("journal.delete", in: app).exists)
    }

    @MainActor
    private func activatePrivateAccess(in app: XCUIApplication) {
        // On iOS the underlying composer can remain in the accessibility
        // tree while the catalogue's unlock control is presented above it.
        let buttons = app.buttons.matching(identifier: "privacy.access")
        activate(buttons.allElementsBoundByIndex.last(where: \.isHittable) ?? buttons.firstMatch)
    }

    private enum StarterKind: String { case emotion = "02", activity = "03" }

    private func starterID(_ kind: StarterKind, _ index: Int) -> String {
        "FBC8F925-5D54-42F5-B3A7-BF3E39" + kind.rawValue + String(format: "%04X", index)
    }

    @MainActor
    private func reveal(_ control: XCUIElement, in app: XCUIApplication, maximumSwipes: Int = 5) {
        #if os(iOS)
        for _ in 0..<maximumSwipes {
            if control.isHittable { return }
            app.swipeUp()
        }
        #endif
    }

    @MainActor
    private func attachScreen(_ title: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = title
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func launchWithEmptyJournal(arguments: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        // Every launch gets its own store so a failed test cannot change personal data.
        app.launchArguments += ["--uitesting-memory"] + arguments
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
