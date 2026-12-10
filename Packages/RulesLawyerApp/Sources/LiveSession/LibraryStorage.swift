import Foundation
import PackStore
import RulesContent

/// Keeps pins and mutes in the pack database, next to the packs.
public struct DatabasePreferencesStore: TermPreferencesStore {
    public let database: PackDatabase

    public init(database: PackDatabase) {
        self.database = database
    }

    public func load() -> TermPreferences {
        TermPreferences(muted: (try? database.mutedTerms()) ?? [], pinned: (try? database.pinnedItems()) ?? [])
    }

    public func save(_ preferences: TermPreferences) {
        try? database.savePreferences(muted: preferences.muted, pinned: preferences.pinned)
    }

    /// Moves pins and mutes from the `preferences.json` file that earlier builds wrote into the database,
    /// then deletes the file. It merges with what's already saved, so running it again is harmless.
    public func importFile(_ file: FileTermPreferencesStore) throws {
        guard FileManager.default.fileExists(atPath: file.url.path) else { return }
        let old = file.load()
        let pinned = try database.pinnedItems()
        try database.savePreferences(
            muted: try database.mutedTerms().union(old.muted),
            pinned: pinned + old.pinned.filter { !pinned.contains($0) }
        )
        if FileManager.default.fileExists(atPath: file.url.path) {
            try FileManager.default.removeItem(at: file.url)
        }
    }
}

public enum LibraryStorage {
    /// Opens the pack database. A file that can't be opened is moved aside to `<name>.unreadable` and replaced
    /// with a new database, so the app still starts; imported packs, pins, and mutes then need adding again.
    public static func openDatabase(at url: URL) throws -> PackDatabase {
        do {
            return try PackDatabase(url: url)
        } catch {
            let aside = url.appendingPathExtension("unreadable")
            try? FileManager.default.removeItem(at: aside)
            try FileManager.default.moveItem(at: url, to: aside)
            return try PackDatabase(url: url)
        }
    }
}
