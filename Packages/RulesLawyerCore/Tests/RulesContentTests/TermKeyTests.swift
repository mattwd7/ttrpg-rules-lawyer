import Foundation
import Testing
@testable import RulesContent

@Suite struct TermKeyTests {
    @Test func spellingVariantsShareAKey() {
        #expect(TermKey(category: .spell, name: "Melf's Acid-Arrow") == TermKey(category: .spell, name: "melfs acid arrow"))
    }

    @Test func sameNameInDifferentCategoriesIsDistinct() {
        #expect(TermKey(category: .spell, name: "Light") != TermKey(category: .weaponProperty, name: "Light"))
    }

    @Test func roundTripsThroughJSON() throws {
        let key = TermKey(category: .condition, name: "Stunned")
        let data = try JSONEncoder().encode(key)
        #expect(try JSONDecoder().decode(TermKey.self, from: data) == key)
    }

    @Test func ordersByCategoryThenName() {
        let keys = [
            TermKey(category: .spell, name: "Light"),
            TermKey(category: .condition, name: "Stunned"),
            TermKey(category: .spell, name: "Fireball"),
        ]
        #expect(keys.sorted().map(\.description) == ["condition:stunned", "spell:fireball", "spell:light"])
    }
}
