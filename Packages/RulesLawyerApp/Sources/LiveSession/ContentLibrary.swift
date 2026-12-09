import Foundation
import RulesContent
import TermMatcher

/// The enabled content and the phrase index built from it. Until pack storage exists, it's just the bundled pack.
public struct ContentLibrary: Sendable {
    public let packs: [Pack]
    public let index: PhraseIndex
    private let entriesByKey: [TermKey: Entry]

    /// Packs in priority order: when two packs share a term key, the first one's entry is used.
    public init(packs: [Pack]) {
        var entries: [TermKey: Entry] = [:]
        for pack in packs {
            for entry in pack.entries where entries[entry.termKey] == nil {
                entries[entry.termKey] = entry
            }
        }
        let resolver = DisplaySizeResolver(everydayWords: [])
        self.packs = packs
        self.entriesByKey = entries
        self.index = PhraseIndex(terms: entries.values.map { MatchableTerm.from($0, displaySize: resolver.resolve($0)) })
    }

    public static func bundled(at url: URL) throws -> ContentLibrary {
        let pack = try PackValidator.validate(Data(contentsOf: url)).get()
        return ContentLibrary(packs: [pack])
    }

    public func entry(for key: TermKey) -> Entry? {
        entriesByKey[key]
    }

    /// Entries for every term in a feed item, sorted by category and name.
    public func entries(for keys: Set<TermKey>) -> [Entry] {
        keys.sorted().compactMap { entriesByKey[$0] }
    }
}
