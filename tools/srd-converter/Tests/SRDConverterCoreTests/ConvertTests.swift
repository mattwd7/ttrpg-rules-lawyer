import RulesContent
import Testing
@testable import SRDConverterCore

struct ConvertTests {
    @Test func spellHasSubtitleFactsAndHigherLevels() throws {
        let entry = Convert.spell(try decode(Fixtures.fireball))
        #expect(entry.id == "spell.fireball")
        #expect(entry.subtitle == "3rd-level evocation")
        #expect(entry.facts == [
            Fact(label: "Casting time", value: "1 action"),
            Fact(label: "Range", value: "150 feet"),
            Fact(label: "Components", value: "V, S, M (a tiny ball of bat guano and sulfur)"),
            Fact(label: "Duration", value: "Instantaneous"),
            Fact(label: "Classes", value: "Sorcerer, Wizard"),
        ])
        #expect(entry.body == "A bright streak.\n\nThe fire spreads.\n\n**At Higher Levels.** The damage increases by 1d6.")
    }

    @Test func cantripSubtitleNamesTheSchool() throws {
        let entry = Convert.spell(try decode(Fixtures.light))
        #expect(entry.subtitle == "Evocation cantrip")
        #expect(entry.body == "You touch one object.")
    }

    @Test func ritualAndConcentrationAreShown() throws {
        let entry = Convert.spell(try decode(Fixtures.detectMagic))
        #expect(entry.subtitle == "1st-level divination (ritual)")
        #expect(entry.facts.first { $0.label == "Duration" }?.value == "Concentration, up to 10 minutes")
        #expect(entry.facts.first { $0.label == "Components" }?.value == "V, S")
    }

    static let properties: [String: SourceDescribed] = {
        let list: [SourceDescribed] = [
            try! decode(Fixtures.versatile), try! decode(Fixtures.thrown), try! decode(Fixtures.special),
        ]
        return Dictionary(uniqueKeysWithValues: list.map { ($0.index, $0) })
    }()

    @Test func weaponShowsDamageAndVersatileDice() throws {
        let entry = Convert.weapon(try decode(Fixtures.longsword), properties: Self.properties)
        #expect(entry.id == "weapon.longsword")
        #expect(entry.subtitle == "Martial melee weapon")
        #expect(entry.facts == [
            Fact(label: "Damage", value: "1d8 slashing"),
            Fact(label: "Properties", value: "Versatile (1d10)"),
            Fact(label: "Cost", value: "15 gp"),
            Fact(label: "Weight", value: "3 lb."),
        ])
        #expect(entry.body == "- **Versatile.** This weapon can be used with one or two hands.")
    }

    @Test func thrownWeaponShowsItsRange() throws {
        let entry = Convert.weapon(try decode(Fixtures.dagger), properties: Self.properties)
        #expect(entry.facts.first { $0.label == "Properties" }?.value == "Thrown (range 20/60)")
    }

    @Test func specialWeaponPutsItsRulesFirst() throws {
        let entry = Convert.weapon(try decode(Fixtures.net), properties: Self.properties)
        #expect(entry.subtitle == "Martial ranged weapon")
        #expect(entry.facts.first?.label == "Properties")
        #expect(entry.body == """
        A Large or smaller creature hit by a net is restrained.

        - **Thrown.** You can throw the weapon.
        - **Special.** Unusual rules apply.
        """)
    }

    @Test func weaponWithoutPropertiesStillHasABody() throws {
        let entry = Convert.weapon(try decode(Fixtures.club), properties: Self.properties)
        #expect(entry.facts.first { $0.label == "Properties" }?.value == "None")
        #expect(entry.body == "A simple melee weapon with no special properties.")
    }

    @Test func heavyArmorListsStrengthAndStealth() throws {
        let entry = Convert.armor(try decode(Fixtures.chainMail))
        #expect(entry.id == "armor.chain-mail")
        #expect(entry.subtitle == "Heavy armor")
        #expect(entry.facts == [
            Fact(label: "Armor class", value: "16"),
            Fact(label: "Strength", value: "Str 13"),
            Fact(label: "Stealth", value: "Disadvantage"),
            Fact(label: "Cost", value: "75 gp"),
            Fact(label: "Weight", value: "55 lb."),
        ])
        #expect(entry.body.contains("If your Strength score is lower than 13"))
    }

    @Test func lightMediumAndShieldArmorClass() throws {
        let leather = Convert.armor(try decode(Fixtures.leather))
        let hide = Convert.armor(try decode(Fixtures.hide))
        let shield = Convert.armor(try decode(Fixtures.shield))
        #expect(leather.facts.first?.value == "11 + Dex modifier")
        #expect(hide.facts.first?.value == "12 + Dex modifier (max 2)")
        #expect(hide.subtitle == "Medium armor")
        #expect(shield.facts.first?.value == "+2")
        #expect(shield.subtitle == "Shield")
    }

    @Test func magicItemUsesTypeLineAsSubtitleAndVariantsAsAliases() throws {
        let entry = Convert.magicItem(try decode(Fixtures.potion))
        #expect(entry.subtitle == "Potion, varies")
        #expect(entry.body == "You regain hit points.\n\n| a | b |\n|---|---|")
        #expect(entry.aliases == ["Potion of Greater Healing"])
    }

    @Test func magicItemWithOneLineUsesRarity() throws {
        let entry = Convert.magicItem(try decode(Fixtures.plainItem))
        #expect(entry.subtitle == "Uncommon")
        #expect(entry.body == "This small sphere glows.")
    }

    @Test func conditionFeatAndProperty() throws {
        let condition = Convert.condition(try decode(Fixtures.blinded))
        #expect(condition.subtitle == "Condition")
        #expect(condition.body == "- Can't see.\n- Attacks have disadvantage.")

        let feat = Convert.feat(try decode(Fixtures.grappler))
        #expect(feat.facts == [Fact(label: "Prerequisite", value: "Strength 13")])
        #expect(feat.body == "You hold your own.\n\n- You have advantage.\n- You can pin.")

        let property = Convert.weaponProperty(try decode(Fixtures.versatile))
        #expect(property.id == "weaponProperty.versatile")
        #expect(property.subtitle == "Weapon property")
    }
}
