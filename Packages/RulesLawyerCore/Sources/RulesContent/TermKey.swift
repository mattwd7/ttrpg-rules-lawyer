public struct TermKey: Hashable, Codable, Comparable, Sendable, CustomStringConvertible {
    public let category: TermCategory
    public let normalizedName: String

    public init(category: TermCategory, name: String) {
        self.category = category
        self.normalizedName = Normalizer.normalize(name)
    }

    public static func < (lhs: TermKey, rhs: TermKey) -> Bool {
        (lhs.category.rawValue, lhs.normalizedName) < (rhs.category.rawValue, rhs.normalizedName)
    }

    public var description: String { "\(category.rawValue):\(normalizedName)" }
}
