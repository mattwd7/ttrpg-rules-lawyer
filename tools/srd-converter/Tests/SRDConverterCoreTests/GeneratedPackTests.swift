import Foundation
import RulesContent
import Testing

struct GeneratedPackTests {
    static let packURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("../../../../content/srd-5.1.json")
        .standardizedFileURL

    static func pack() throws -> Pack {
        try PackValidator.validate(Data(contentsOf: packURL)).get()
    }

    func entry(_ pack: Pack, _ id: String) throws -> Entry {
        try #require(pack.entries.first { $0.id == id })
    }

    @Test func generatedPackValidatesWithExpectedCounts() throws {
        let pack = try Self.pack()
        let counts = Dictionary(pack.entries.map { ($0.category, 1) }, uniquingKeysWith: +)
        #expect(counts == [
            .condition: 15, .spell: 319, .action: 12, .rule: 29, .classFeature: 47, .speciesTrait: 18,
            .weapon: 37, .weaponProperty: 10, .armor: 13, .magicItem: 239, .feat: 1,
        ])
        #expect(pack.id == "srd-5.1")
    }

    @Test func spotChecks() throws {
        let pack = try Self.pack()
        let fireball = try entry(pack, "spell.fireball")
        #expect(fireball.subtitle == "3rd-level evocation")
        #expect(fireball.facts.first { $0.label == "Range" }?.value == "150 feet")
        #expect(fireball.aliases.contains("fire ball"))

        #expect(try entry(pack, "spell.light").displaySize == .card)
        #expect(try entry(pack, "spell.guidance").displaySize == .card)
        #expect(try entry(pack, "spell.bless").displaySize == .card)
        #expect(try entry(pack, "weaponProperty.light").displaySize == .chip)
        #expect(try entry(pack, "spell.bane").displaySize == .card)
        #expect(try entry(pack, "condition.grappled").displaySize == .card)
        #expect(try entry(pack, "weapon.crossbow-hand").aliases.contains("hand crossbow"))
        #expect(try entry(pack, "weapon.dagger").displaySize == .card)

        let dash = try entry(pack, "action.dash")
        #expect(dash.displaySize == .chip)
        #expect(dash.aliases == ["sprint"])

        let grapple = try entry(pack, "action.grapple")
        #expect(grapple.body.contains("contested by your Strength (Athletics) check"))

        let channel = try entry(pack, "classFeature.channel-divinity")
        #expect(channel.subtitle == "Class feature: Cleric (level 2), Paladin (level 3)")

        #expect(try entry(pack, "rule.opportunity-attack").aliases.contains("attack of opportunity"))
        #expect(pack.entries.contains { $0.id == "weaponProperty.monk" } == false)
    }
}
