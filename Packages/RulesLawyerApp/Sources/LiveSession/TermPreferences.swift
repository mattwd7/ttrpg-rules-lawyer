import Foundation
import RulesContent

/// What the app remembers between launches: muted terms and pinned items, keyed by term so they survive pack updates.
public struct TermPreferences: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var muted: Set<TermKey>
    /// Pinned items in the order they were pinned. Each is the set of terms in one feed item.
    public var pinned: [Set<TermKey>]

    public init(muted: Set<TermKey> = [], pinned: [Set<TermKey>] = []) {
        self.muted = muted
        self.pinned = pinned
    }

    private enum CodingKeys: String, CodingKey {
        case version, muted, pinned
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        muted = Set(try container.decode([TermKey].self, forKey: .muted))
        pinned = try container.decode([[TermKey]].self, forKey: .pinned).map(Set.init)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.currentVersion, forKey: .version)
        try container.encode(muted.sorted(), forKey: .muted)
        try container.encode(pinned.map { $0.sorted() }, forKey: .pinned)
    }
}

public protocol TermPreferencesStore: Sendable {
    func load() -> TermPreferences
    func save(_ preferences: TermPreferences)
}

/// Stores preferences as one small JSON file. Builds before the pack database used it; the app now only reads it
/// once, to import it with `DatabasePreferencesStore.importFile`.
public struct FileTermPreferencesStore: TermPreferencesStore {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// `Application Support/RulesLawyer/preferences.json`.
    public static func standard() -> FileTermPreferencesStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return FileTermPreferencesStore(url: base.appending(path: "RulesLawyer/preferences.json"))
    }

    /// A missing file means nothing is saved yet. An unreadable file is moved aside to `preferences.json.unreadable`
    /// rather than overwritten, so it can be recovered by hand.
    public func load() -> TermPreferences {
        guard let data = try? Data(contentsOf: url) else { return TermPreferences() }
        if let preferences = try? JSONDecoder().decode(TermPreferences.self, from: data) {
            return preferences
        }
        let aside = url.appendingPathExtension("unreadable")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return TermPreferences()
    }

    public func save(_ preferences: TermPreferences) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(preferences) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
