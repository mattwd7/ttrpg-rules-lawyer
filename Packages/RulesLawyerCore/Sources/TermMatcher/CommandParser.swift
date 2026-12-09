import RulesContent

public struct CommandRequest: Equatable, Sendable {
    public let tokens: [String]
    public let category: TermCategory?
    public let fullTokens: [String]
    public let offset: Int
    public let fullOffset: Int

    public init(tokens: [String], category: TermCategory?, fullTokens: [String], offset: Int, fullOffset: Int) {
        self.tokens = tokens
        self.category = category
        self.fullTokens = fullTokens
        self.offset = offset
        self.fullOffset = fullOffset
    }

    public var isEmpty: Bool { fullTokens.isEmpty }
}

public struct CommandParser: Sendable {
    public static let defaultWakePhrases = [
        "rules lawyer", "rule lawyer", "rules lawyers", "rules liar", "rule liar", "rules layer", "rule slayer",
    ]

    private let wakePhrases: [[String]]

    public init(wakePhrases: [String] = CommandParser.defaultWakePhrases) {
        self.wakePhrases = wakePhrases.map(Normalizer.tokens).filter { !$0.isEmpty }.sorted { $0.count > $1.count }
    }

    public func findWake(in tokens: [String]) -> Range<Int>? {
        for start in tokens.indices {
            for phrase in wakePhrases where start + phrase.count <= tokens.count {
                if Array(tokens[start..<(start + phrase.count)]) == phrase {
                    return start..<(start + phrase.count)
                }
            }
        }
        return nil
    }

    public func parseRequest(_ tokens: [String]) -> CommandRequest {
        var full = tokens
        var fullOffset = 0
        while let filler = Self.leadingFillers.first(where: { full.starts(with: $0) }) {
            full.removeFirst(filler.count)
            fullOffset += filler.count
        }
        while let filler = Self.trailingFillers.first(where: { full.hasSuffix($0) }) {
            full.removeLast(filler.count)
        }

        var stripped = full
        var offset = fullOffset
        var category: TermCategory?
        if let last = stripped.last, let found = Self.categoryWords[last] {
            category = found
            stripped.removeLast()
            if let qualifier = Self.categoryQualifiers[found], stripped.last == qualifier { stripped.removeLast() }
        } else if let first = stripped.first, let found = Self.categoryWords[first] {
            category = found
            stripped.removeFirst()
            offset += 1
        }
        return CommandRequest(tokens: stripped, category: category, fullTokens: full, offset: offset, fullOffset: fullOffset)
    }

    private static let leadingFillers: [[String]] = [
        ["tell", "me", "about"], ["look", "up"], ["lookup"], ["show", "me"], ["pull", "up"],
        ["what", "is"], ["what", "does"], ["what", "are"], ["whats"], ["how", "does"],
        ["what"], ["the"], ["a"], ["an"], ["about"], ["please"],
        ["um"], ["uh"], ["uhm"], ["er"], ["hmm"],
    ]

    private static let trailingFillers: [[String]] = [["mean"], ["do"], ["does"], ["work"], ["please"]]

    private static let categoryWords: [String: TermCategory] = [
        "spell": .spell, "spells": .spell, "cantrip": .spell, "condition": .condition, "action": .action,
        "feat": .feat, "item": .magicItem, "weapon": .weapon, "property": .weaponProperty, "rule": .rule,
        "feature": .classFeature, "trait": .speciesTrait, "armor": .armor,
    ]

    private static let categoryQualifiers: [TermCategory: String] = [
        .magicItem: "magic", .weaponProperty: "weapon", .classFeature: "class", .speciesTrait: "species",
    ]
}

private extension Array where Element: Equatable {
    func hasSuffix(_ suffix: [Element]) -> Bool {
        count >= suffix.count && Array(self[(count - suffix.count)...]) == suffix
    }
}
