import RulesContent

public struct MatchableTerm: Equatable, Sendable {
    public let key: TermKey
    public let displaySize: DisplaySize
    /// Every phrase that matches exactly: names and aliases, then derivatives and exact-only phrases.
    public let phrases: [String]
    /// Names and aliases only. These are the only phrases eligible as fuzzy targets.
    public let fuzzyPhrases: [String]

    /// `derivatives` and `exactOnly` match only exactly. Exact-only phrases are corrections: a correction is already
    /// a mishearing, so fuzzing it would catch more mishearings of the mishearing ("gravel" would catch "grovel").
    public init(key: TermKey, displaySize: DisplaySize, phrases: [String], derivatives: [String] = [], exactOnly: [String] = []) {
        self.key = key
        self.displaySize = displaySize
        var seen = Set<String>()
        let names = phrases.map(Normalizer.normalize).filter { !$0.isEmpty && seen.insert($0).inserted }
        let derived = (derivatives + exactOnly).map(Normalizer.normalize).filter { !$0.isEmpty && seen.insert($0).inserted }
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

    /// The same term with more phrases that match only exactly, such as corrections.
    public func adding(exactOnly extra: [String]) -> MatchableTerm {
        MatchableTerm(key: key, displaySize: displaySize, phrases: fuzzyPhrases, exactOnly: Array(phrases.dropFirst(fuzzyPhrases.count)) + extra)
    }
}
