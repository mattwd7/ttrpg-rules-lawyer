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
    private let sourcesByKey: [TermKey: [SourcedEntry]]

    /// Packs in priority order: when two packs share a term key, the first one's entry is used.
    public init(packs: [Pack]) {
        var sources: [TermKey: [SourcedEntry]] = [:]
        for pack in packs {
            for entry in pack.entries where !(sources[entry.termKey]?.contains { $0.packID == pack.id } ?? false) {
                sources[entry.termKey, default: []].append(SourcedEntry(packID: pack.id, packName: pack.name, entry: entry))
            }
        }
        let resolver = DisplaySizeResolver(everydayWords: [])
        self.packs = packs
        self.sourcesByKey = sources
        self.index = PhraseIndex(terms: sources.values.map { MatchableTerm.from($0[0].entry, displaySize: resolver.resolve($0[0].entry)) })
    }

    public static func bundled(at url: URL) throws -> ContentLibrary {
        let pack = try PackValidator.validate(Data(contentsOf: url)).get()
        return ContentLibrary(packs: [pack])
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
}
