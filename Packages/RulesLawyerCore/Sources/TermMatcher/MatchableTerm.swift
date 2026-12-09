import RulesContent

public struct MatchableTerm: Equatable, Sendable {
    public let key: TermKey
    public let displaySize: DisplaySize
    /// Every phrase that matches exactly: names and aliases, then derivatives.
    public let phrases: [String]
    /// Names and aliases only. These are the only phrases eligible as fuzzy targets.
    public let fuzzyPhrases: [String]

    public init(key: TermKey, displaySize: DisplaySize, phrases: [String], derivatives: [String] = []) {
        self.key = key
        self.displaySize = displaySize
        var seen = Set<String>()
        let names = phrases.map(Normalizer.normalize).filter { !$0.isEmpty && seen.insert($0).inserted }
        let derived = derivatives.map(Normalizer.normalize).filter { !$0.isEmpty && seen.insert($0).inserted }
        self.fuzzyPhrases = names
        self.phrases = names + derived
    }

    public static func from(_ entry: Entry, displaySize: DisplaySize) -> MatchableTerm {
        MatchableTerm(
            key: entry.termKey,
            displaySize: displaySize,
            phrases: [entry.name] + entry.aliases,
            derivatives: Derivatives.forms(of: entry.name)
        )
    }
}
