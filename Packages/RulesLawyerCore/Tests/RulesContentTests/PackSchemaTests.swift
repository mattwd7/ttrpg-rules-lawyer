import Foundation
import Testing
@testable import RulesContent

@Suite struct PackSchemaTests {
    @Test func publishedSchemaMatchesValidatorConstants() throws {
        let data = try Data(contentsOf: repoRoot.appendingPathComponent("schema/pack.schema.json"))
        let schema = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let properties = try #require(schema["properties"] as? [String: Any])
        let ruleset = try #require(properties["ruleset"] as? [String: Any])
        let defs = try #require(schema["$defs"] as? [String: Any])
        let entry = try #require(defs["entry"] as? [String: Any])
        let entryProperties = try #require(entry["properties"] as? [String: Any])
        let category = try #require(entryProperties["category"] as? [String: Any])

        #expect(ruleset["enum"] as? [String] == Pack.supportedRulesets)
        #expect(category["enum"] as? [String] == TermCategory.allCases.map(\.rawValue))
    }
}
