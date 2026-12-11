import RulesContent

public enum FuzzyScope: Sendable {
    case none, cardsOnly, all
}

public struct PhraseMatch: Equatable, Sendable {
    public let keys: Set<TermKey>
    public let tokenRange: Range<Int>
    public let isFuzzy: Bool

    public init(keys: Set<TermKey>, tokenRange: Range<Int>, isFuzzy: Bool) {
        self.keys = keys
        self.tokenRange = tokenRange
        self.isFuzzy = isFuzzy
    }
}

public struct PhraseIndex: Sendable {
    public let terms: [TermKey: MatchableTerm]
    private let keysByPhrase: [String: Set<TermKey>]
    private let fuzzyPhrases: [IndexedPhrase]
    private let longestPhrase: Int
    /// Every proper start of an exact phrase: "shield" and "shield of" for "shield of faith".
    private let phraseStarts: Set<String>

    private struct IndexedPhrase: Sendable {
        let tokens: [String]
        let keys: Set<TermKey>
    }

    public init(terms: [MatchableTerm]) {
        var byKey: [TermKey: MatchableTerm] = [:]
        var byPhrase: [String: Set<TermKey>] = [:]
        var fuzzyByPhrase: [String: Set<TermKey>] = [:]
        for term in terms {
            if byKey[term.key] == nil { byKey[term.key] = term }
            for phrase in term.phrases { byPhrase[phrase, default: []].insert(term.key) }
            for phrase in term.fuzzyPhrases { fuzzyByPhrase[phrase, default: []].insert(term.key) }
        }
        self.terms = byKey
        self.keysByPhrase = byPhrase
        self.fuzzyPhrases = fuzzyByPhrase.keys.sorted().map { IndexedPhrase(tokens: $0.split(separator: " ").map(String.init), keys: fuzzyByPhrase[$0] ?? []) }
        self.longestPhrase = byPhrase.keys.map { $0.split(separator: " ").count }.max() ?? 0
        var starts: Set<String> = []
        for phrase in byPhrase.keys {
            let words = phrase.split(separator: " ")
            for length in 1..<max(words.count, 1) {
                starts.insert(words[..<length].joined(separator: " "))
            }
        }
        self.phraseStarts = starts
    }

    /// Whether more words could still turn a match into a longer phrase: some phrase starts with the tokens
    /// from `range`, or from a little before it, through the end of `tokens`. "shield" at the end of the
    /// tokens could become "shield of faith".
    public func couldExtend(_ range: Range<Int>, in tokens: [String]) -> Bool {
        let earliest = max(0, tokens.count - longestPhrase + 1)
        guard earliest <= range.lowerBound, range.lowerBound < tokens.count else { return false }
        return (earliest...range.lowerBound).contains { phraseStarts.contains(tokens[$0...].joined(separator: " ")) }
    }

    /// Card terms whose names or aliases are closest to `phrase` by edit distance, nearest first, ties by key.
    /// The correction picker suggests these for a misheard selection.
    public func closestCardTerms(to phrase: String, limit: Int) -> [TermKey] {
        let target = Normalizer.normalize(phrase)
        guard !target.isEmpty, limit > 0 else { return [] }
        let ranked: [(distance: Int, key: TermKey)] = terms.values.compactMap { term in
            guard term.displaySize == .card,
                  let distance = term.fuzzyPhrases.map({ Fuzzy.editDistance(target, $0) }).min() else { return nil }
            return (distance, term.key)
        }
        return ranked.sorted { ($0.distance, $0.key) < ($1.distance, $1.key) }.prefix(limit).map(\.key)
    }

    public func matches(in tokens: [String], fuzzy scope: FuzzyScope) -> [PhraseMatch] {
        var candidates: [PhraseMatch] = []
        for start in tokens.indices {
            let longest = min(longestPhrase, tokens.count - start)
            for length in stride(from: longest, through: 1, by: -1) {
                if let keys = keysByPhrase[tokens[start..<(start + length)].joined(separator: " ")] {
                    candidates.append(PhraseMatch(keys: keys, tokenRange: start..<(start + length), isFuzzy: false))
                }
            }
        }
        if scope != .none {
            for phrase in fuzzyPhrases where phrase.tokens.count <= tokens.count {
                let keys = scope == .all ? phrase.keys : phrase.keys.filter { terms[$0]?.displaySize == .card }
                guard !keys.isEmpty else { continue }
                for start in 0...(tokens.count - phrase.tokens.count) {
                    let range = start..<(start + phrase.tokens.count)
                    if Fuzzy.matches(heard: Array(tokens[range]), phrase: phrase.tokens) {
                        candidates.append(PhraseMatch(keys: keys, tokenRange: range, isFuzzy: true))
                    }
                }
            }
        }
        return Self.resolveOverlaps(candidates)
    }

    static func resolveOverlaps(_ candidates: [PhraseMatch]) -> [PhraseMatch] {
        let ranked = candidates.sorted { a, b in
            if a.tokenRange.count != b.tokenRange.count { return a.tokenRange.count > b.tokenRange.count }
            if a.isFuzzy != b.isFuzzy { return !a.isFuzzy }
            if a.tokenRange.lowerBound != b.tokenRange.lowerBound { return a.tokenRange.lowerBound < b.tokenRange.lowerBound }
            return (a.keys.min().map(\.description) ?? "") < (b.keys.min().map(\.description) ?? "")
        }
        var chosen: [PhraseMatch] = []
        for candidate in ranked where !chosen.contains(where: { $0.tokenRange.overlaps(candidate.tokenRange) }) {
            chosen.append(candidate)
        }
        return chosen.sorted { $0.tokenRange.lowerBound < $1.tokenRange.lowerBound }
    }
}
