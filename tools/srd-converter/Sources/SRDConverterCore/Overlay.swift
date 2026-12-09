import RulesContent

public struct Overlay: Decodable, Sendable {
    public struct Selection: Decodable, Sendable {
        public let index: String
        public let name: String?

        public init(index: String, name: String? = nil) {
            self.index = index
            self.name = name
        }
    }

    public struct SectionEntry: Decodable, Sendable {
        public let id: String
        public let name: String
        public let category: TermCategory
        public let section: String
        public let heading: String
        public let subtitle: String?

        public init(id: String, name: String, category: TermCategory, section: String, heading: String, subtitle: String? = nil) {
            self.id = id
            self.name = name
            self.category = category
            self.section = section
            self.heading = heading
            self.subtitle = subtitle
        }
    }

    public var everydayWords: [String]
    public var displaySize: [String: DisplaySize]
    public var aliases: [String: [String]]
    public var exclude: [String]
    public var features: [Selection]
    public var traits: [Selection]
    public var sections: [SectionEntry]

    public init(
        everydayWords: [String] = [],
        displaySize: [String: DisplaySize] = [:],
        aliases: [String: [String]] = [:],
        exclude: [String] = [],
        features: [Selection] = [],
        traits: [Selection] = [],
        sections: [SectionEntry] = []
    ) {
        self.everydayWords = everydayWords
        self.displaySize = displaySize
        self.aliases = aliases
        self.exclude = exclude
        self.features = features
        self.traits = traits
        self.sections = sections
    }

    enum CodingKeys: String, CodingKey {
        case everydayWords, displaySize, aliases, exclude, features, traits, sections
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            everydayWords: try container.decodeIfPresent([String].self, forKey: .everydayWords) ?? [],
            displaySize: try container.decodeIfPresent([String: DisplaySize].self, forKey: .displaySize) ?? [:],
            aliases: try container.decodeIfPresent([String: [String]].self, forKey: .aliases) ?? [:],
            exclude: try container.decodeIfPresent([String].self, forKey: .exclude) ?? [],
            features: try container.decodeIfPresent([Selection].self, forKey: .features) ?? [],
            traits: try container.decodeIfPresent([Selection].self, forKey: .traits) ?? [],
            sections: try container.decodeIfPresent([SectionEntry].self, forKey: .sections) ?? []
        )
    }
}
