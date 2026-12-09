public enum TermCategory: String, Codable, CaseIterable, Sendable {
    case condition, spell, action, rule, classFeature, speciesTrait, weapon, weaponProperty, armor, magicItem, feat, other
}

public enum DisplaySize: String, Codable, CaseIterable, Sendable {
    case card, chip
}

public struct Fact: Codable, Hashable, Sendable {
    public let label: String
    public let value: String

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}
