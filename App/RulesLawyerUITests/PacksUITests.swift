import XCTest

final class PacksUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// A pack with its own Fireball, which wins over the SRD's because imports go to the top, and a spell the SRD lacks.
    private func writeHomebrewPack() throws -> URL {
        let pack = """
        {
          "format": "rules-lawyer-pack", "schemaVersion": 1, "id": "test.table-homebrew", "name": "Table Homebrew",
          "version": 1, "ruleset": "5e-2014",
          "entries": [
            {"id": "fireball", "name": "Fireball", "category": "spell", "body": "House rule: fireball damage dice are maximized."},
            {"id": "toll-the-dead", "name": "Toll the Dead", "category": "spell", "body": "The sound of a dolorous bell fills the air."}
          ]
        }
        """
        let url = FileManager.default.temporaryDirectory.appending(path: "table-homebrew.json")
        try pack.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @MainActor
    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"] + arguments
        app.launch()
        return app
    }

    @MainActor
    private func search(_ text: String, in app: XCUIApplication) {
        if app.buttons["clearSearchButton"].exists {
            app.buttons["clearSearchButton"].tap()
        }
        let field = app.textFields["searchField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(text)
    }

    @MainActor
    func testSearchOpensAResultInTheReaderAndTheFeed() {
        let app = launch(["-resetDemoData"])
        search("fireb", in: app)
        let result = app.buttons["searchResult.Fireball"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        XCTAssertTrue(app.staticTexts["Casting time"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["readerPinButton"].exists)

        app.buttons["clearSearchButton"].tap()
        XCTAssertTrue(app.buttons["feedRow.Fireball"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testAnImportedPackOverridesTheSRDAndTheReaderCanSwitchPacks() throws {
        let app = launch(["-resetDemoData", "-openPack", try writeHomebrewPack().path])
        let added = app.alerts["Added “Table Homebrew”"]
        XCTAssertTrue(added.waitForExistence(timeout: 5))
        added.buttons["OK"].tap()

        search("fireball", in: app)
        app.buttons["searchResult.Fireball"].tap()
        let houseRule = app.staticTexts["House rule: fireball damage dice are maximized."]
        XCTAssertTrue(houseRule.waitForExistence(timeout: 5))

        app.segmentedControls["packSwitcher"].buttons["SRD 5.1"].tap()
        XCTAssertTrue(app.staticTexts["Casting time"].waitForExistence(timeout: 5))
        XCTAssertFalse(houseRule.exists)

        search("toll", in: app)
        app.buttons["searchResult.Toll the Dead"].tap()
        XCTAssertTrue(app.staticTexts["The sound of a dolorous bell fills the air."].waitForExistence(timeout: 5))
    }

    @MainActor
    func testTurningAPackOffHidesItsTermsAndReimportingAsksFirst() throws {
        let file = try writeHomebrewPack()
        let app = launch(["-resetDemoData", "-openPack", file.path])
        XCTAssertTrue(app.alerts["Added “Table Homebrew”"].waitForExistence(timeout: 5))
        app.alerts.buttons["OK"].tap()

        app.buttons["settingsButton"].tap()
        app.buttons["contentPacksLink"].tap()
        let toggle = app.switches["packToggle.test.table-homebrew"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        app.navigationBars.buttons["Settings"].tap()
        app.buttons["Done"].tap()

        search("toll", in: app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'No Results'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["searchResult.Toll the Dead"].exists)

        app.terminate()
        app.launchArguments = ["-demo", "-openPack", file.path]
        app.launch()
        let replace = app.alerts["Replace “Table Homebrew”?"]
        XCTAssertTrue(replace.waitForExistence(timeout: 5))
        replace.buttons["Replace"].tap()
        let updated = app.alerts["Updated “Table Homebrew”"]
        XCTAssertTrue(updated.waitForExistence(timeout: 5))
        updated.buttons["OK"].tap()
        XCTAssertFalse(updated.waitForExistence(timeout: 1))
    }
}
