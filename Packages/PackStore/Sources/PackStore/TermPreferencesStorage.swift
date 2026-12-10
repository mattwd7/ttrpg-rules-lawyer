import Foundation
import GRDB
import RulesContent

/// Muted terms and pinned items, keyed by term rather than by pack entry, so they survive pack updates,
/// disabling, and deletion.
extension PackDatabase {
    public func mutedTerms() throws -> Set<TermKey> {
        try queue.read { db in
            Set(try Row.fetchAll(db, sql: "SELECT category, normalizedName FROM mute").compactMap { row in
                TermCategory(rawValue: row["category"]).map { TermKey(category: $0, name: row["normalizedName"]) }
            })
        }
    }

    /// Pinned items in the order they were pinned. Each is the set of terms in one feed item.
    public func pinnedItems() throws -> [Set<TermKey>] {
        let decoder = JSONDecoder()
        return try queue.read { db in
            try String.fetchAll(db, sql: "SELECT terms FROM pin ORDER BY position").map { terms in
                Set(try decoder.decode([TermKey].self, from: Data(terms.utf8)))
            }
        }
    }

    /// Replaces all saved mutes and pins at once.
    public func savePreferences(muted: Set<TermKey>, pinned: [Set<TermKey>]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try queue.write { db in
            try db.execute(sql: "DELETE FROM mute")
            try db.execute(sql: "DELETE FROM pin")
            for key in muted {
                try db.execute(sql: "INSERT INTO mute (category, normalizedName) VALUES (?, ?)", arguments: [key.category.rawValue, key.normalizedName])
            }
            for (position, keys) in pinned.enumerated() {
                let terms = String(decoding: try encoder.encode(keys.sorted()), as: UTF8.self)
                try db.execute(sql: "INSERT INTO pin (position, terms) VALUES (?, ?)", arguments: [position, terms])
            }
        }
    }
}
