public struct Pack: Codable, Equatable, Sendable {
    public static let formatIdentifier = "rules-lawyer-pack"
    public static let currentSchemaVersion = 1
    public static let supportedRulesets = ["5e-2014", "any"]

    public let format: String
    public let schemaVersion: Int
    public let id: String
    public let name: String
    public let author: String?
    public let version: Int
    public let ruleset: String
    public let license: String?
    public let entries: [Entry]

    public init(id: String, name: String, author: String? = nil, version: Int, ruleset: String, license: String? = nil, entries: [Entry]) {
        self.format = Pack.formatIdentifier
        self.schemaVersion = Pack.currentSchemaVersion
        self.id = id
        self.name = name
        self.author = author
        self.version = version
        self.ruleset = ruleset
        self.license = license
        self.entries = entries
    }
}
