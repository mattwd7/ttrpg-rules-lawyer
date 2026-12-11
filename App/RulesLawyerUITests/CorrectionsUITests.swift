import XCTest

final class CorrectionsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testDraggingAHandleExtendsTheSelection() {
        let app = launchAndPause(once: "dash")
        let vein = app.staticTexts["vein"]
        vein.press(forDuration: 1)
        XCTAssertTrue(app.buttons["treatAsButton"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["selectedPhrase"].label, "“vein”")

        let veinFrame = app.buttons["vein"].frame
        let on = wordOnTheSameRow(app, "on", after: veinFrame)
        XCTAssertNotNil(on)
        guard let on else { return }
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let handle = origin.withOffset(CGVector(dx: veinFrame.maxX + 2, dy: veinFrame.midY))
        let target = origin.withOffset(CGVector(dx: on.frame.midX, dy: on.frame.midY))
        handle.press(forDuration: 0.2, thenDragTo: target)
        XCTAssertEqual(app.staticTexts["selectedPhrase"].label, "“vein on”")
    }

    @MainActor
    func testASelectionCanSpanLines() {
        let app = launchAndPause(once: "concentrating")
        let vein = app.staticTexts["vein"]
        vein.press(forDuration: 1)
        XCTAssertTrue(app.buttons["treatAsButton"].waitForExistence(timeout: 5))

        let veinFrame = app.buttons["vein"].frame
        let what = app.buttons["what"]
        XCTAssertTrue(what.exists)
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let handle = origin.withOffset(CGVector(dx: veinFrame.maxX + 2, dy: veinFrame.midY))
        let target = origin.withOffset(CGVector(dx: what.frame.midX, dy: what.frame.midY))
        handle.press(forDuration: 0.2, thenDragTo: target)
        XCTAssertEqual(app.staticTexts["selectedPhrase"].label, "“vein on the rug. Rules lawyer, what”")

        app.buttons["does"].tap()
        XCTAssertEqual(app.staticTexts["selectedPhrase"].label, "“vein on the rug. Rules lawyer, what does”")
    }

    /// In portrait the demo wraps onto a fourth row, so the strip's top row has a hidden row above it.
    @MainActor
    func testDraggingAHandlePastTheStripStopsAtItsEdge() {
        let orientation = XCUIDevice.shared.orientation
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = orientation }
        XCUIDevice.shared.orientation = .portrait
        let app = launchAndPause(once: "concentrating")
        app.staticTexts["vein"].press(forDuration: 1)
        XCTAssertTrue(app.buttons["treatAsButton"].waitForExistence(timeout: 5))

        let strip = app.descendants(matching: .any)["transcriptStrip"].firstMatch.frame
        let veinFrame = app.buttons["vein"].frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let handle = origin.withOffset(CGVector(dx: veinFrame.minX - 2, dy: veinFrame.midY))
        let target = origin.withOffset(CGVector(dx: veinFrame.minX, dy: strip.minY - 150))
        handle.press(forDuration: 0.2, thenDragTo: target)

        let selected = app.buttons.matching(NSPredicate(format: "selected == true")).allElementsBoundByIndex
        XCTAssertGreaterThan(selected.count, 1)
        for word in selected {
            XCTAssertGreaterThanOrEqual(word.frame.midY, strip.minY, word.label)
        }
    }

    @MainActor
    func testACorrectionFromTheStripFindsItsTermAndCanBeDeleted() {
        let app = launchAndPause(once: "dash")
        let vein = app.staticTexts["vein"]

        vein.press(forDuration: 1)
        XCTAssertTrue(app.buttons["treatAsButton"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["selectedPhrase"].label, "“vein”")
        let veinFrame = app.buttons["vein"].frame
        let on = wordOnTheSameRow(app, "on", after: veinFrame)
        XCTAssertNotNil(on)
        on?.tap()
        XCTAssertEqual(app.staticTexts["selectedPhrase"].label, "“vein on”")

        app.buttons["treatAsButton"].tap()
        let search = app.searchFields["Search terms"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("bane")
        let bane = app.buttons["correctionTerm.Bane"]
        XCTAssertTrue(bane.waitForExistence(timeout: 5))
        bane.tap()

        let save = app.buttons["saveCorrectionButton"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertEqual(save.label, "Save")
        save.tap()

        XCTAssertTrue(app.buttons["feedRow.Bane"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["vein"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["treatAsButton"].exists)

        app.buttons["settingsButton"].tap()
        app.buttons["correctionsLink"].tap()
        let row = app.descendants(matching: .any)["correction.vein on"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(row.label, "vein on → Bane (spell)")
        row.swipeLeft()
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["No corrections"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["Settings"].tap()
        app.buttons["Done"].tap()

        XCTAssertTrue(app.staticTexts["vein"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["vein"].exists)
    }

    /// Listens to the demo until `word` appears, then pauses. Pausing clears the line in progress, so `word` should
    /// come from the demo line after the last one the test needs.
    @MainActor
    private func launchAndPause(once word: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-resetDemoData", "-showLiveTranscript", "YES", "-transcriptStripCollapsed", "NO"]
        app.launch()

        app.buttons["listeningButton"].tap()
        XCTAssertTrue(app.staticTexts["vein"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.descendants(matching: .any)[word].waitForExistence(timeout: 30))
        app.buttons["listeningButton"].tap()
        return app
    }

    @MainActor
    private func wordOnTheSameRow(_ app: XCUIApplication, _ word: String, after frame: CGRect) -> XCUIElement? {
        app.buttons.matching(identifier: word).allElementsBoundByIndex.first {
            abs($0.frame.midY - frame.midY) < 2 && $0.frame.minX > frame.maxX
        }
    }
}
