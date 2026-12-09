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
