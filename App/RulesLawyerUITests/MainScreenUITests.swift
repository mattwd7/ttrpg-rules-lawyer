import XCTest

final class MainScreenUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launchListening(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-resetPreferences"] + extraArguments
        app.launch()
        app.buttons["listeningButton"].tap()
        return app
    }

    @MainActor
    func testTouchingTheReaderHoldsTheFeedUntilNewIsTapped() {
        let app = launchListening()
        XCTAssertTrue(app.buttons["feedRow.Longsword"].waitForExistence(timeout: 20))

        let indicator = app.buttons["listeningIndicator"]
        XCTAssertEqual(indicator.value as? String, "Listening")
        app.descendants(matching: .any)["reader"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        XCTAssertEqual(indicator.value as? String, "Listening, feed held")

        let newTerms = app.buttons["newTermsButton"]
        XCTAssertTrue(newTerms.waitForExistence(timeout: 20))
        newTerms.tap()
        XCTAssertEqual(indicator.value as? String, "Listening")
    }

    @MainActor
    func testMutingFromTheListCanBeUndone() {
        let app = launchListening()
        let row = app.buttons["feedRow.Fireball"]
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        app.buttons["listeningButton"].tap()

        row.swipeLeft()
        app.collectionViews.buttons["Mute"].tap()
        XCTAssertTrue(app.staticTexts["Muted Fireball (spell) for automatic detection."].waitForExistence(timeout: 2))
        XCTAssertFalse(row.exists)

        app.buttons["undoMuteButton"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 2))
    }

    @MainActor
    func testPinsSurviveARelaunch() {
        let app = launchListening()
        let row = app.buttons["feedRow.Fireball"]
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        app.buttons["listeningButton"].tap()

        row.swipeRight()
        app.collectionViews.buttons["Pin"].tap()
        XCTAssertTrue(waitForPinned(row))

        app.terminate()
        app.launchArguments = ["-demo"]
        app.launch()
        XCTAssertTrue(waitForPinned(app.buttons["feedRow.Fireball"]))
        XCTAssertEqual(app.buttons["listeningButton"].label, "Start listening")
    }

    /// Pinned rows show a pin icon labeled "Pinned", which becomes part of the row's label.
    @MainActor
    private func waitForPinned(_ row: XCUIElement) -> Bool {
        let pinned = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS 'Pinned'"), object: row)
        return XCTWaiter().wait(for: [pinned], timeout: 5) == .completed
    }
}
