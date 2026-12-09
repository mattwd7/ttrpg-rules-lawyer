import Foundation
import RulesContent

public enum Convert {
    public static func id(_ category: TermCategory, _ index: String) -> String {
        "\(category.rawValue).\(index)"
    }

    public static func condition(_ source: SourceDescribed) -> Entry {
        Entry(id: id(.condition, source.index), name: source.name, category: .condition, body: Markdown.join(source.desc), subtitle: "Condition")
    }

    public static func weaponProperty(_ source: SourceDescribed) -> Entry {
        Entry(id: id(.weaponProperty, source.index), name: source.name, category: .weaponProperty, body: Markdown.join(source.desc), subtitle: "Weapon property")
    }

    public static func feat(_ source: SourceFeat) -> Entry {
        let prerequisites = source.prerequisites.map { "\(abilityName($0.abilityScore.name)) \($0.minimumScore)" }
        return Entry(
            id: id(.feat, source.index),
            name: source.name,
            category: .feat,
            body: Markdown.join(source.desc),
            subtitle: "Feat",
            facts: prerequisites.isEmpty ? [] : [Fact(label: "Prerequisite", value: prerequisites.joined(separator: ", "))]
        )
    }

    public static func spell(_ source: SourceSpell) -> Entry {
        var subtitle = source.level == 0
            ? "\(source.school.name) cantrip"
            : "\(ordinal(source.level))-level \(source.school.name.lowercased())"
        if source.ritual { subtitle += " (ritual)" }

        var components = source.components.joined(separator: ", ")
        if let material = source.material?.trimmingCharacters(in: .whitespaces), !material.isEmpty {
            components += " (\(lowercasedFirst(material.hasSuffix(".") ? String(material.dropLast()) : material)))"
        }
        let duration = source.concentration ? "Concentration, \(lowercasedFirst(source.duration))" : source.duration

        var body = Markdown.join(source.desc)
        if let higher = source.higherLevel, !higher.isEmpty {
            body += "\n\n**At Higher Levels.** " + higher.joined(separator: " ")
        }
        return Entry(
            id: id(.spell, source.index),
            name: source.name,
            category: .spell,
            body: body,
            subtitle: subtitle,
            facts: [
                Fact(label: "Casting time", value: source.castingTime),
                Fact(label: "Range", value: source.range),
                Fact(label: "Components", value: components),
                Fact(label: "Duration", value: duration),
                Fact(label: "Classes", value: source.classes.map(\.name).joined(separator: ", ")),
            ]
        )
    }

    public static func weapon(_ source: SourceEquipment, properties: [String: SourceDescribed]) -> Entry {
        let subtitle = "\(source.weaponCategory ?? "Simple") \((source.weaponRange ?? "melee").lowercased()) weapon"
        let propertyLabels = (source.properties ?? []).map { property -> String in
            switch property.index {
            case "versatile": source.twoHandedDamage.map { "\(property.name) (\($0.damageDice))" } ?? property.name
            case "thrown": source.throwRange.map { "\(property.name) (range \(distance($0)))" } ?? property.name
            case "ammunition": source.range.map { "\(property.name) (range \(distance($0)))" } ?? property.name
            default: property.name
            }
        }

        var facts: [Fact] = []
        if let damage = source.damage {
            facts.append(Fact(label: "Damage", value: "\(damage.damageDice) \(damage.damageType.name.lowercased())"))
        }
        facts.append(Fact(label: "Properties", value: propertyLabels.isEmpty ? "None" : propertyLabels.joined(separator: ", ")))
        facts += costAndWeight(source)

        var paragraphs: [String] = []
        if let special = source.special, !special.isEmpty { paragraphs.append(Markdown.join(special)) }
        let definitions = (source.properties ?? []).compactMap { property -> String? in
            guard let first = properties[property.index]?.desc.first else { return nil }
            return "- **\(property.name).** \(first)"
        }
        if !definitions.isEmpty { paragraphs.append(definitions.joined(separator: "\n")) }
        if paragraphs.isEmpty { paragraphs.append("A \(subtitle.lowercased()) with no special properties.") }

        return Entry(id: id(.weapon, source.index), name: source.name, category: .weapon, body: paragraphs.joined(separator: "\n\n"), subtitle: subtitle, facts: facts)
    }

    public static func armor(_ source: SourceEquipment) -> Entry {
        let category = source.armorCategory ?? "Light"
        let isShield = category == "Shield"
        var facts: [Fact] = []
        if let armorClass = source.armorClass {
            let value: String
            if isShield {
                value = "+\(armorClass.base)"
            } else if !armorClass.dexBonus {
                value = "\(armorClass.base)"
            } else if let max = armorClass.maxBonus {
                value = "\(armorClass.base) + Dex modifier (max \(max))"
            } else {
                value = "\(armorClass.base) + Dex modifier"
            }
            facts.append(Fact(label: "Armor class", value: value))
        }
        if let strength = source.strMinimum, strength > 0 {
            facts.append(Fact(label: "Strength", value: "Str \(strength)"))
        }
        if source.stealthDisadvantage == true {
            facts.append(Fact(label: "Stealth", value: "Disadvantage"))
        }
        facts += costAndWeight(source)

        var sentences: [String] = []
        switch category {
        case "Shield": sentences.append("Wielding a shield increases your Armor Class by 2. You can benefit from only one shield at a time.")
        case "Heavy": sentences.append("Heavy armor. Your Dexterity modifier doesn't affect your Armor Class.")
        case "Medium": sentences.append("Medium armor. Add your Dexterity modifier, to a maximum of +\(source.armorClass?.maxBonus ?? 2), to your Armor Class.")
        default: sentences.append("Light armor. Add your full Dexterity modifier to your Armor Class.")
        }
        if let strength = source.strMinimum, strength > 0 {
            sentences.append("If your Strength score is lower than \(strength), your speed is reduced by 10 feet.")
        }
        if source.stealthDisadvantage == true {
            sentences.append("You have disadvantage on Dexterity (Stealth) checks while wearing it.")
        }
        return Entry(
            id: id(.armor, source.index),
            name: source.name,
            category: .armor,
            body: sentences.joined(separator: " "),
            subtitle: isShield ? "Shield" : "\(category) armor",
            facts: facts
        )
    }

    public static func magicItem(_ source: SourceMagicItem) -> Entry {
        let hasTypeLine = source.desc.count > 1
        let aliases = source.variants.map(\.name).filter { !$0.contains("+") && !$0.contains(",") }
        return Entry(
            id: id(.magicItem, source.index),
            name: source.name,
            category: .magicItem,
            body: Markdown.join(hasTypeLine ? Array(source.desc.dropFirst()) : source.desc),
            subtitle: hasTypeLine ? source.desc[0] : source.rarity.name,
            aliases: aliases
        )
    }

    static func costAndWeight(_ source: SourceEquipment) -> [Fact] {
        var facts = [Fact(label: "Cost", value: "\(source.cost.quantity) \(source.cost.unit)")]
        if let weight = source.weight, weight > 0 {
            let text = weight == weight.rounded() ? String(Int(weight)) : String(weight)
            facts.append(Fact(label: "Weight", value: "\(text) lb."))
        }
        return facts
    }

    static func distance(_ distance: SourceEquipment.Distance) -> String {
        distance.long.map { "\(distance.normal)/\($0)" } ?? "\(distance.normal)"
    }

    static func ordinal(_ number: Int) -> String {
        switch number {
        case 1: "1st"
        case 2: "2nd"
        case 3: "3rd"
        default: "\(number)th"
        }
    }

    static func lowercasedFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.lowercased() + text.dropFirst()
    }

    static func abilityName(_ abbreviation: String) -> String {
        [
            "STR": "Strength", "DEX": "Dexterity", "CON": "Constitution",
            "INT": "Intelligence", "WIS": "Wisdom", "CHA": "Charisma",
        ][abbreviation.uppercased()] ?? abbreviation
    }
}
