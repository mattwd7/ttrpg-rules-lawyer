import Foundation
import RulesContent
import Testing
@testable import SRDConverterCore

struct PackBuilderTests {
    static let overlay = Overlay(
        everydayWords: ["light", "shield", "blinded"],
        displaySize: ["spell.fireball": .chip],
        aliases: ["spell.fireball": ["fire ball", "Fireball", "FIRE BALL"]],
        exclude: ["weaponProperty.monk"],
        features: [.init(index: "rage")],
        traits: [.init(index: "darkvision")],
        sections: [.init(id: "action.dash", name: "Dash", category: .action, section: "actions-in-combat", heading: "Dash", subtitle: "Action")]
    )

    func entry(_ pack: Pack, _ id: String) throws -> Entry {
        try #require(pack.entries.first { $0.id == id })
    }

    @Test func buildsEntriesSortedByCategoryThenName() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        #expect(pack.entries.map(\.id) == [
            "condition.blinded",
            "spell.fireball", "spell.light",
            "action.dash",
            "classFeature.rage",
            "speciesTrait.darkvision",
            "weapon.crossbow-hand", "weapon.dagger", "weapon.longsword",
            "weaponProperty.thrown", "weaponProperty.versatile",
            "armor.chain-mail", "armor.shield",
            "magicItem.potion-of-healing",
            "feat.grappler",
        ])
    }

    @Test func packMetadataAndLicense() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay, version: 3)
        #expect(pack.id == "srd-5.1")
        #expect(pack.name == "SRD 5.1")
        #expect(pack.version == 3)
        #expect(pack.ruleset == "5e-2014")
        #expect(pack.license?.contains("Creative Commons Attribution 4.0") == true)
        #expect(pack.license?.contains("5e-database") == true)
        #expect(pack.entries.allSatisfy { $0.source == "SRD 5.1" })
    }

    @Test func overlayAliasesAreAddedOnceWithoutTheName() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        #expect(try entry(pack, "spell.fireball").aliases == ["fire ball"])
    }

    @Test func commaNamesGetAReversedAlias() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        #expect(try entry(pack, "weapon.crossbow-hand").aliases == ["hand crossbow"])
    }

    @Test func displaySizesComeFromOverlayThenConditionsThenEverydayWords() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        #expect(try entry(pack, "spell.fireball").displaySize == .chip)
        #expect(try entry(pack, "condition.blinded").displaySize == .card)
        #expect(try entry(pack, "spell.light").displaySize == .chip)
        #expect(try entry(pack, "armor.shield").displaySize == .chip)
        #expect(try entry(pack, "weapon.longsword").displaySize == .card)
    }

    @Test func unknownOverlayIDThrows() throws {
        var overlay = Self.overlay
        overlay.aliases["spell.nope"] = ["nope"]
        #expect(throws: ConversionError.unknownOverlayID("spell.nope")) {
            try PackBuilder.build(source: try Fixtures.source(), overlay: overlay)
        }
    }

    @Test func duplicateTermsThrow() throws {
        var overlay = Self.overlay
        overlay.sections.append(.init(id: "action.dash-again", name: "Dash", category: .action, section: "actions-in-combat", heading: "Dodge"))
        #expect(throws: ConversionError.duplicateTerms(["action:dash"])) {
            try PackBuilder.build(source: try Fixtures.source(), overlay: overlay)
        }
    }

    @Test func encodedPackPassesTheValidator() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        let data = try PackBuilder.encode(pack)
        let decoded = try PackValidator.validate(data).get()
        #expect(decoded == pack)
        #expect(String(decoding: data, as: UTF8.self).contains("https://creativecommons.org/licenses/by/4.0/legalcode"))
    }
}
