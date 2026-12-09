import RulesContent
import Testing
@testable import SRDConverterCore

struct CuratedTests {
    @Test func featuresWithTheSameNameMerge() throws {
        let features: [SourceFeature] = try decode(Fixtures.features)
        let entries = try Curated.classFeatures(
            [
                .init(index: "channel-divinity-1-rest", name: "Channel Divinity"),
                .init(index: "channel-divinity"),
                .init(index: "rage"),
            ],
            from: features
        )
        #expect(entries.map(\.id) == ["classFeature.channel-divinity", "classFeature.rage"])

        let channel = entries[0]
        #expect(channel.name == "Channel Divinity")
        #expect(channel.subtitle == "Class feature: Cleric (level 2), Paladin (level 3)")
        #expect(channel.body == "**Cleric (level 2)**\n\nCleric channels.\n\n**Paladin (level 3)**\n\nPaladin channels.")

        let rage = entries[1]
        #expect(rage.subtitle == "Class feature: Barbarian (level 1)")
        #expect(rage.body == "You rage.\n\nTwice.")
    }

    @Test func unknownFeatureThrows() throws {
        let features: [SourceFeature] = try decode(Fixtures.features)
        #expect(throws: ConversionError.missingSourceItem(kind: "feature", index: "nope")) {
            try Curated.classFeatures([.init(index: "nope")], from: features)
        }
    }

    @Test func traitsListTheirSpecies() throws {
        let traits: [SourceTrait] = try decode(Fixtures.traits)
        let entries = try Curated.traits([.init(index: "darkvision")], from: traits)
        #expect(entries.map(\.id) == ["speciesTrait.darkvision"])
        #expect(entries[0].subtitle == "Species trait: Dwarf, Elf")
        #expect(entries[0].category == .speciesTrait)
    }

    @Test func sectionsBecomeEntries() throws {
        let sections: [SourceRuleSection] = try decode(Fixtures.ruleSections)
        let entries = try Curated.sections(
            [.init(id: "action.dash", name: "Dash", category: .action, section: "actions-in-combat", heading: "Dash", subtitle: "Action")],
            from: sections
        )
        #expect(entries == [Entry(id: "action.dash", name: "Dash", category: .action, body: "You move more.", subtitle: "Action")])
    }

    @Test func missingHeadingThrows() throws {
        let sections: [SourceRuleSection] = try decode(Fixtures.ruleSections)
        #expect(throws: ConversionError.missingSection(section: "actions-in-combat", heading: "Hide")) {
            try Curated.sections(
                [.init(id: "action.hide", name: "Hide", category: .action, section: "actions-in-combat", heading: "Hide")],
                from: sections
            )
        }
    }
}
