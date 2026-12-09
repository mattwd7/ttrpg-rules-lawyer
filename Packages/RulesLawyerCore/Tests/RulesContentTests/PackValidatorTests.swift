import Foundation
import Testing
@testable import RulesContent

let repoRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()

@Suite struct PackValidatorTests {
    func issues(_ json: String) -> [PackIssue] {
        switch PackValidator.validate(Data(json.utf8)) {
        case .success: []
        case .failure(let error): error.issues
        }
    }

    @Test func examplePackInRepoIsValid() throws {
        let data = try Data(contentsOf: repoRoot.appendingPathComponent("schema/example-pack.json"))
        let pack = try PackValidator.validate(data).get()

        #expect(pack.id == "com.example.homebrew")
        #expect(pack.ruleset == "any")
        #expect(pack.entries.map(\.name) == ["Ember Leap", "Steady Hands"])
        #expect(pack.entries[0].facts.first == Fact(label: "Casting time", value: "1 bonus action"))
        #expect(pack.entries[0].termKey == TermKey(category: .spell, name: "Ember Leap"))
        #expect(pack.entries[1].displaySize == .card)
        #expect(pack.entries[1].aliases == [])
    }

    @Test func reportsPackLevelProblemsInOrder() {
        #expect(issues(#"{"schemaVersion": 2, "id": " ", "version": 0, "ruleset": "pf2e"}"#) == [
            PackIssue(field: "format", message: "must be \"rules-lawyer-pack\""),
            PackIssue(field: "schemaVersion", message: "must be 1"),
            PackIssue(field: "id", message: "is required"),
            PackIssue(field: "name", message: "is required"),
            PackIssue(field: "version", message: "must be a whole number of at least 1"),
            PackIssue(field: "ruleset", message: "must be one of: 5e-2014, any"),
            PackIssue(field: "entries", message: "is required"),
        ])
    }

    @Test func reportsEntryProblemsByEntryID() {
        let json = """
        {"format": "rules-lawyer-pack", "schemaVersion": 1, "id": "p", "name": "P", "version": 1, "ruleset": "any",
         "entries": [
           {"id": "a", "name": "A", "category": "spell", "body": "ok"},
           {"id": "a", "name": "A2", "category": "potion", "body": "ok"},
           {"name": "No ID", "category": "feat", "body": " ", "displaySize": "huge"}
         ]}
        """
        #expect(issues(json) == [
            PackIssue(entryID: "a", field: "id", message: "is used by more than one entry"),
            PackIssue(entryID: "a", field: "category", message: "must be one of: condition, spell, action, rule, classFeature, speciesTrait, weapon, weaponProperty, armor, magicItem, feat, other"),
            PackIssue(entryID: "#3", field: "id", message: "is required"),
            PackIssue(entryID: "#3", field: "body", message: "is required"),
            PackIssue(entryID: "#3", field: "displaySize", message: "must be \"card\" or \"chip\""),
        ])
    }

    @Test func reportsWrongTypesAndMissingNestedKeysWithPaths() {
        #expect(issues(#"{"format": "rules-lawyer-pack", "version": "3"}"#) == [
            PackIssue(field: "version", message: "has the wrong type"),
        ])
        #expect(issues(#"{"entries": [{"facts": [{"label": "Range"}]}]}"#) == [
            PackIssue(field: "entries[0].facts[0].value", message: "is required"),
        ])
    }

    @Test func rejectsNonJSON() {
        #expect(issues("not json") == [PackIssue(field: "file", message: "is not valid JSON")])
    }

    @Test func trimsTextAndDropsBlankOptionalValues() throws {
        let json = """
        {"format": "rules-lawyer-pack", "schemaVersion": 1, "id": " p ", "name": "P", "version": 2, "ruleset": "5e-2014",
         "author": "  ", "extraField": true,
         "entries": [{"id": "x", "name": " Toll the Dead ", "category": "spell", "body": "Text.", "aliases": ["toll", " "], "subtitle": ""}]}
        """
        let pack = try PackValidator.validate(Data(json.utf8)).get()

        #expect(pack.id == "p")
        #expect(pack.author == nil)
        #expect(pack.entries[0].name == "Toll the Dead")
        #expect(pack.entries[0].aliases == ["toll"])
        #expect(pack.entries[0].subtitle == nil)
    }

    @Test func describesIssuesForDisplay() {
        #expect(PackIssue(entryID: "a", field: "body", message: "is required").description == "Entry \"a\": body is required")
        #expect(PackIssue(field: "ruleset", message: "must be one of: 5e-2014, any").description == "ruleset must be one of: 5e-2014, any")
    }
}
