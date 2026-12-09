import RulesContent

public enum ConversionError: Error, Equatable, CustomStringConvertible {
    case missingSourceItem(kind: String, index: String)
    case missingSection(section: String, heading: String)
    case unknownOverlayID(String)
    case duplicateTerms([String])
    case invalidPack([String])

    public var description: String {
        switch self {
        case .missingSourceItem(let kind, let index): "The overlay selects \(kind) \"\(index)\", which isn't in the source data."
        case .missingSection(let section, let heading): "Section \"\(section)\" has no heading \"\(heading)\"."
        case .unknownOverlayID(let id): "The overlay mentions \"\(id)\", which isn't an entry ID in the pack."
        case .duplicateTerms(let keys): "More than one entry has the same category and name: \(keys.joined(separator: ", "))."
        case .invalidPack(let issues): "The generated pack is invalid:\n" + issues.joined(separator: "\n")
        }
    }
}

public enum Curated {
    public static func classFeatures(_ selections: [Overlay.Selection], from source: [SourceFeature]) throws -> [Entry] {
        let byIndex = Dictionary(source.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })
        var groups: [(name: String, features: [SourceFeature])] = []
        for selection in selections {
            guard let feature = byIndex[selection.index] else {
                throw ConversionError.missingSourceItem(kind: "feature", index: selection.index)
            }
            let name = selection.name ?? feature.name
            if let position = groups.firstIndex(where: { $0.name == name }) {
                groups[position].features.append(feature)
            } else {
                groups.append((name, [feature]))
            }
        }

        return groups.map { group in
            let labels = group.features.map { "\($0.class.name) (level \($0.level))" }
            let body = group.features.count == 1
                ? Markdown.join(group.features[0].desc)
                : group.features.map { "**\($0.class.name) (level \($0.level))**\n\n" + Markdown.join($0.desc) }.joined(separator: "\n\n")
            return Entry(
                id: Convert.id(.classFeature, slug(group.name)),
                name: group.name,
                category: .classFeature,
                body: body,
                subtitle: "Class feature: " + labels.joined(separator: ", ")
            )
        }
    }

    public static func traits(_ selections: [Overlay.Selection], from source: [SourceTrait]) throws -> [Entry] {
        let byIndex = Dictionary(source.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })
        return try selections.map { selection in
            guard let trait = byIndex[selection.index] else {
                throw ConversionError.missingSourceItem(kind: "trait", index: selection.index)
            }
            return Entry(
                id: Convert.id(.speciesTrait, trait.index),
                name: selection.name ?? trait.name,
                category: .speciesTrait,
                body: Markdown.join(trait.desc),
                subtitle: "Species trait: " + trait.races.map(\.name).joined(separator: ", ")
            )
        }
    }

    public static func sections(_ entries: [Overlay.SectionEntry], from source: [SourceRuleSection]) throws -> [Entry] {
        let byIndex = Dictionary(source.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })
        return try entries.map { entry in
            guard let section = byIndex[entry.section] else {
                throw ConversionError.missingSourceItem(kind: "rule section", index: entry.section)
            }
            guard let body = Markdown.section(section.desc, heading: entry.heading) else {
                throw ConversionError.missingSection(section: entry.section, heading: entry.heading)
            }
            return Entry(id: entry.id, name: entry.name, category: entry.category, body: body, subtitle: entry.subtitle)
        }
    }

    static func slug(_ name: String) -> String {
        Normalizer.tokens(name).joined(separator: "-")
    }
}
