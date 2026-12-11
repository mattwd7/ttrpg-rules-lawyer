import Foundation
import GRDB
import RulesContent

/// Corrections, keyed by phrase and term. Like mutes and pins, they don't belong to a pack, so updating,
/// disabling, or deleting packs never removes them.
extension PackDatabase {
    /// Every saved correction, by phrase, then term.
    public func corrections() throws -> [Correction] {
        try queue.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM correction ORDER BY phrase, category, normalizedName").compactMap { row in
                TermCategory(rawValue: row["category"]).map { category in
                    Correction(
                        phrase: row["phrase"],
                        term: TermKey(category: category, name: row["normalizedName"]),
                        createdAt: Date(timeIntervalSinceReferenceDate: row["createdAt"])
                    )
                }
            }
        }
    }

    /// Saves a correction. Saving the same phrase and term again keeps the first one. An empty phrase is ignored.
    public func add(_ correction: Correction) throws {
        guard !correction.phrase.isEmpty else { return }
        try queue.write { db in
            try db.execute(
                sql: "INSERT OR IGNORE INTO correction (phrase, category, normalizedName, createdAt) VALUES (?, ?, ?, ?)",
                arguments: [correction.phrase, correction.term.category.rawValue, correction.term.normalizedName, correction.createdAt.timeIntervalSinceReferenceDate]
            )
        }
    }

    public func delete(_ correction: Correction) throws {
        try queue.write { db in
            try db.execute(
                sql: "DELETE FROM correction WHERE phrase = ? AND category = ? AND normalizedName = ?",
                arguments: [correction.phrase, correction.term.category.rawValue, correction.term.normalizedName]
            )
        }
    }
}
