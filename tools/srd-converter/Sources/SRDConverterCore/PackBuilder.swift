import Foundation
import RulesContent

public enum PackBuilder {
    public static let packID = "srd-5.1"
    public static let packName = "SRD 5.1"

    public static let license = """
    This work includes material taken from the System Reference Document 5.1 ("SRD 5.1") by Wizards of the Coast LLC and available at https://dnd.wizards.com/resources/systems-reference-document. The SRD 5.1 is licensed under the Creative Commons Attribution 4.0 International License available at https://creativecommons.org/licenses/by/4.0/legalcode.

    Changes: the text was converted to this pack format, reformatted, and some entries were assembled from sections of the SRD.

    The source data comes from the 5e-database project (https://github.com/5e-bits/5e-database), MIT License, Copyright (c) 2018-2020 Adrian Padua, Christopher Ward.
    """

    public static func build(source: SRDSource, overlay: Overlay, version: Int = 1) throws -> Pack {
        let properties = Dictionary(source.weaponProperties.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })
        var entries: [Entry] = []
        entries += source.conditions.map(Convert.condition)
        entries += source.spells.map(Convert.spell)
        entries += source.equipment.filter { $0.equipmentCategory.index == "weapon" }.map { Convert.weapon($0, properties: properties) }
        entries += source.equipment.filter { $0.equipmentCategory.index == "armor" }.map(Convert.armor)
        entries += source.magicItems.filter { !$0.variant }.map(Convert.magicItem)
        entries += source.weaponProperties.map(Convert.weaponProperty)
        entries += source.feats.map(Convert.feat)
        entries += try Curated.classFeatures(overlay.features, from: source.features)
        entries += try Curated.traits(overlay.traits, from: source.traits)
        entries += try Curated.sections(overlay.sections, from: source.ruleSections)

        let ids = Set(entries.map(\.id))
        let mentioned = Set(overlay.exclude).union(overlay.aliases.keys).union(overlay.displaySize.keys)
        if let unknown = mentioned.subtracting(ids).sorted().first {
            throw ConversionError.unknownOverlayID(unknown)
        }

        let excluded = Set(overlay.exclude)
        let resolver = DisplaySizeResolver(everydayWords: Set(overlay.everydayWords))
        entries = entries.filter { !excluded.contains($0.id) }.map { entry in
            var aliases = entry.aliases + commaAliases(entry.name) + (overlay.aliases[entry.id] ?? [])
            var seen = Set<String>()
            aliases = aliases.filter { seen.insert(Normalizer.normalize($0)).inserted && Normalizer.normalize($0) != Normalizer.normalize(entry.name) }
            let size = overlay.displaySize[entry.id] ?? (entry.category == .condition ? .card : resolver.resolve(entry))
            return Entry(
                id: entry.id,
                name: entry.name,
                category: entry.category,
                body: entry.body,
                subtitle: entry.subtitle,
                aliases: aliases,
                displaySize: size,
                facts: entry.facts,
                source: entry.source ?? "SRD 5.1"
            )
        }

        let counts = Dictionary(entries.map { ($0.termKey, 1) }, uniquingKeysWith: +)
        let duplicates = counts.filter { $0.value > 1 }.keys.sorted().map(\.description)
        if !duplicates.isEmpty { throw ConversionError.duplicateTerms(duplicates) }

        let order = Dictionary(uniqueKeysWithValues: TermCategory.allCases.enumerated().map { ($1, $0) })
        entries.sort { lhs, rhs in
            if lhs.category != rhs.category { return order[lhs.category, default: 0] < order[rhs.category, default: 0] }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }

        let pack = Pack(id: packID, name: packName, author: "System Reference Document 5.1", version: version, ruleset: "5e-2014", license: license, entries: entries)
        switch PackValidator.validate(try encode(pack)) {
        case .success: return pack
        case .failure(let error): throw ConversionError.invalidPack(error.issues.map(\.description))
        }
    }

    public static func encode(_ pack: Pack) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(pack)
    }

    static func commaAliases(_ name: String) -> [String] {
        let parts = name.components(separatedBy: ", ")
        guard parts.count == 2, parts.allSatisfy({ $0.allSatisfy { $0.isLetter || $0 == " " } }) else { return [] }
        return ["\(parts[1]) \(parts[0])".lowercased()]
    }
}
