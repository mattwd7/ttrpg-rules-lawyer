public struct Entry: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let category: TermCategory
    public let body: String
    public let subtitle: String?
    public let aliases: [String]
    public let displaySize: DisplaySize?
    public let facts: [Fact]
    public let source: String?

    public init(
        id: String,
        name: String,
        category: TermCategory,
        body: String,
        subtitle: String? = nil,
        aliases: [String] = [],
        displaySize: DisplaySize? = nil,
        facts: [Fact] = [],
        source: String? = nil
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.body = body
        self.subtitle = subtitle
        self.aliases = aliases
        self.displaySize = displaySize
        self.facts = facts
        self.source = source
    }

    public var termKey: TermKey { TermKey(category: category, name: name) }
}
