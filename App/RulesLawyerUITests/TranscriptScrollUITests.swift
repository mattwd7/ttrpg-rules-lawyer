import XCTest

final class TranscriptScrollUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Starts the fast demo and waits for its second pass through the script, when the strip holds more lines than it shows.
    @MainActor
    private func launchWithHistory() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-resetDemoData", "-showLiveTranscript", "YES", "-transcriptStripCollapsed", "NO"]
        app.launch()
        app.buttons["listeningButton"].tap()
        XCTAssertTrue(app.buttons.matching(identifier: "fireball,").element(boundBy: 1).waitForExistence(timeout: 40))
        return app
    }

    @MainActor
    func testScrollingBackHoldsTheFeedUntilJumpingToLatest() {
        let app = launchWithHistory()
        let strip = app.scrollViews["transcriptStrip"]
        XCTAssertFalse(app.buttons["jumpToLatestButton"].exists)

        strip.swipeDown()
        let jump = app.buttons["jumpToLatestButton"]
        XCTAssertTrue(jump.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["listeningIndicator"].value as? String, "Listening, feed held")

        jump.tap()
        XCTAssertTrue(jump.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testTheStripReturnsToLatestWhenTheFeedResumes() {
        let app = launchWithHistory()
        app.scrollViews["transcriptStrip"].swipeDown()
        let jump = app.buttons["jumpToLatestButton"]
        XCTAssertTrue(jump.waitForExistence(timeout: 5))

        let newTerms = app.buttons["newTermsButton"]
        XCTAssertTrue(newTerms.waitForExistence(timeout: 20))
        newTerms.tap()
        XCTAssertTrue(jump.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["listeningIndicator"].value as? String, "Listening")
    }
}
