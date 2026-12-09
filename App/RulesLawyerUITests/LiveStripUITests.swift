import XCTest

final class LiveStripUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testDemoTranscriptHighlightsOpenTheReader() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-showLiveTranscript", "YES"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Not listening. Tap Start listening."].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["engineLabel"].label, "Demo transcript")

        app.buttons["listeningButton"].tap()
        XCTAssertEqual(app.buttons["listeningButton"].label, "Pause")

        let fireball = app.buttons["fireball,"]
        XCTAssertTrue(fireball.waitForExistence(timeout: 20))
        app.buttons["listeningButton"].tap()
        fireball.tap()

        XCTAssertTrue(app.staticTexts["Fireball"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Paused"].exists)
    }

    @MainActor
    func testSettingsToggleHidesAndShowsTheLiveTranscript() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"]
        app.launch()

        let strip = app.otherElements["transcriptStrip"]
        let shownAtLaunch = strip.waitForExistence(timeout: 5)

        toggleLiveTranscript(in: app)
        XCTAssertEqual(strip.waitForExistence(timeout: 2), !shownAtLaunch)

        toggleLiveTranscript(in: app)
        XCTAssertEqual(strip.waitForExistence(timeout: 2), shownAtLaunch)
    }

    @MainActor
    private func toggleLiveTranscript(in app: XCUIApplication) {
        app.buttons["settingsButton"].tap()
        let toggle = app.switches["showLiveTranscriptToggle"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.switches.firstMatch.tap()
        app.buttons["Done"].tap()
    }
}
