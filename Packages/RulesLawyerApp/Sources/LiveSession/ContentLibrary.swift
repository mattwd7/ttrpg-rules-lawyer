import Foundation
import RulesContent
import TermMatcher

/// One pack's version of a term, for the reader's pack switcher.
public struct SourcedEntry: Equatable, Identifiable, Sendable {
    public let packID: String
    public let packName: String
    public let entry: Entry

    public var id: String { packID }
}

/// The enabled content and the phrase index built from it.
public struct ContentLibrary: Sendable {
    public let packs: [Pack]
    public let index: PhraseIndex
    /// Every saved correction, including inactive ones whose term isn't in any enabled pack.
    public let corrections: [Correction]
    private let sourcesByKey: [TermKey: [SourcedEntry]]

    /// Packs in priority order: when two packs share a term key, the first one's entry is used.
    /// Each correction becomes an exact-only phrase of its term, if an enabled pack has that term.
    public init(packs: [Pack], corrections: [Correction]) {
        var sources: [TermKey: [SourcedEntry]] = [:]
        for pack in packs {
            for entry in pack.entries where !(sources[entry.termKey]?.contains { $0.packID == pack.id } ?? false) {
                sources[entry.termKey, default: []].append(SourcedEntry(packID: pack.id, packName: pack.name, entry: entry))
            }
        }
        let resolver = DisplaySizeResolver(everydayWords: [])
        let corrected = Dictionary(grouping: corrections, by: \.term).mapValues { $0.map(\.phrase) }
        self.packs = packs
        self.corrections = corrections
        self.sourcesByKey = sources
        self.index = PhraseIndex(terms: sources.values.map { sources in
            let entry = sources[0].entry
            return MatchableTerm.from(entry, displaySize: resolver.resolve(entry)).adding(exactOnly: corrected[entry.termKey] ?? [])
        })
    }

    public static func bundled(at url: URL) throws -> ContentLibrary {
        let pack = try PackValidator.validate(Data(contentsOf: url)).get()
        return ContentLibrary(packs: [pack], corrections: [])
    }

    /// The highest-priority pack's entry for a term.
    public func entry(for key: TermKey) -> Entry? {
        sourcesByKey[key]?.first?.entry
    }

    /// Every enabled pack's entry for a term, highest priority first.
    public func sources(for key: TermKey) -> [SourcedEntry] {
        sourcesByKey[key] ?? []
    }

    /// Entries for every term in a feed item, sorted by category and name.
    public func entries(for keys: Set<TermKey>) -> [Entry] {
        keys.sorted().compactMap { entry(for: $0) }
    }

    /// The reader's order for an ambiguous item: card terms first, then by category and name.
    public func readerEntries(for keys: Set<TermKey>) -> [Entry] {
        entries(for: keys).sorted { lhs, rhs in
            let lhsCard = displaySize(for: lhs.termKey) == .card
            let rhsCard = displaySize(for: rhs.termKey) == .card
            return lhsCard != rhsCard ? lhsCard : lhs.termKey < rhs.termKey
        }
    }

    public func displaySize(for key: TermKey) -> DisplaySize {
        index.terms[key]?.displaySize ?? .card
    }

    /// A feed item is a card if any of its terms is.
    public func displaySize(for keys: Set<TermKey>) -> DisplaySize {
        keys.contains { displaySize(for: $0) == .card } ? .card : .chip
    }

    /// A correction matches only while an enabled pack has its term.
    public func isActive(_ correction: Correction) -> Bool {
        entry(for: correction.term) != nil
    }

    /// "Grappled (condition)", or the saved name when no enabled pack has the term.
    public func label(for key: TermKey) -> String {
        entry(for: key)?.labelWithCategory ?? "\(key.normalizedName) (\(key.category.displayName.lowercased()))"
    }
}
