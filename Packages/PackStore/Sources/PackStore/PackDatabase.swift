import CryptoKit
import Foundation
import GRDB
import RulesContent

/// A pack as the Content packs screen lists it.
public struct InstalledPack: Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let author: String?
    public let version: Int
    public let license: String?
    public let isBuiltIn: Bool
    public let isEnabled: Bool
    public let entryCount: Int
}

/// What importing a pack would do, given what's installed.
public enum ImportCheck: Equatable, Sendable {
    case new
    case upgrade(from: Int)
    /// The installed copy has the same or a higher version. The user is asked before it's replaced.
    case replacesSameOrNewer(installed: Int)
    /// The pack uses the built-in pack's id. Imports never replace the built-in pack.
    case builtInID
}

public enum PackStoreError: Error, Equatable {
    /// The built-in pack can't be deleted or replaced by an import.
    case builtInPack(id: String)
}

/// Packs, their entries, and the user's pins, mutes, and corrections, in one SQLite database.
/// Priority is a number per pack: lower comes first, and the first pack wins when two share a term.
public final class PackDatabase: Sendable {
    let queue: DatabaseQueue

    /// Opens the database file, creating it and its folder if needed.
    public convenience init(url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try self.init(queue: DatabaseQueue(path: url.path))
    }

    /// A private database that disappears with this object. For tests and previews.
    public static func inMemory() throws -> PackDatabase {
        try PackDatabase(queue: DatabaseQueue())
    }

    private init(queue: DatabaseQueue) throws {
        self.queue = queue
        try Self.migrator.migrate(queue)
    }

    // MARK: Reading

    /// Every installed pack, in priority order.
    public func installedPacks() throws -> [InstalledPack] {
        try queue.read { db in
            try Row.fetchAll(db, sql: """
                SELECT pack.*, (SELECT COUNT(*) FROM entry WHERE entry.packID = pack.id) AS entryCount
                FROM pack ORDER BY priority
                """).map { row in
                InstalledPack(
                    id: row["id"],
                    name: row["name"],
                    author: row["author"],
                    version: row["version"],
                    license: row["license"],
                    isBuiltIn: row["isBuiltIn"],
                    isEnabled: row["isEnabled"],
                    entryCount: row["entryCount"]
                )
            }
        }
    }

    /// The enabled packs with their entries, in priority order. This is what the matcher and reader use.
    public func enabledPacks() throws -> [Pack] {
        try queue.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM pack WHERE isEnabled ORDER BY priority").map { row in
                let id: String = row["id"]
                let entries = try Row.fetchAll(db, sql: "SELECT * FROM entry WHERE packID = ? ORDER BY position", arguments: [id])
                    .map(Self.entry(from:))
                return Pack(id: id, name: row["name"], author: row["author"], version: row["version"], ruleset: row["ruleset"], license: row["license"], entries: entries)
            }
        }
    }

    public func check(_ pack: Pack) throws -> ImportCheck {
        try queue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT version, isBuiltIn FROM pack WHERE id = ?", arguments: [pack.id]) else {
                return .new
            }
            if row["isBuiltIn"] { return .builtInID }
            let installed: Int = row["version"]
            return pack.version > installed ? .upgrade(from: installed) : .replacesSameOrNewer(installed: installed)
        }
    }

    // MARK: Changing packs

    /// Adds an imported pack, or replaces the installed pack with the same id. A new pack goes to the top,
    /// so imported content wins over the built-in pack. A replaced pack keeps its place and its enabled state.
    public func install(_ pack: Pack) throws {
        try queue.write { db in
            if try Bool.fetchOne(db, sql: "SELECT isBuiltIn FROM pack WHERE id = ?", arguments: [pack.id]) == true {
                throw PackStoreError.builtInPack(id: pack.id)
            }
            try Self.store(pack, isBuiltIn: false, contentHash: nil, in: db)
        }
    }

    /// Installs the pack bundled with the app, or refreshes it when the bundled file has changed.
    /// The first install puts it below any imported packs; a refresh keeps its place and enabled state.
    /// Returns whether anything changed.
    @discardableResult
    public func installBuiltIn(_ data: Data) throws -> Bool {
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let current = try queue.read { db in
            try Bool.fetchOne(db, sql: "SELECT 1 FROM pack WHERE isBuiltIn AND contentHash = ?", arguments: [hash]) ?? false
        }
        guard !current else { return false }
        let pack = try PackValidator.validate(data).get()
        try queue.write { db in
            try Self.store(pack, isBuiltIn: true, contentHash: hash, in: db)
        }
        return true
    }

    public func setEnabled(_ isEnabled: Bool, packID: String) throws {
        try queue.write { db in
            try db.execute(sql: "UPDATE pack SET isEnabled = ? WHERE id = ?", arguments: [isEnabled, packID])
        }
    }

    /// Sets the priority order. `packIDs` lists every installed pack, first wins.
    public func reorder(_ packIDs: [String]) throws {
        try queue.write { db in
            for (priority, id) in packIDs.enumerated() {
                try db.execute(sql: "UPDATE pack SET priority = ? WHERE id = ?", arguments: [priority, id])
            }
        }
    }

    public func delete(packID: String) throws {
        try queue.write { db in
            if try Bool.fetchOne(db, sql: "SELECT isBuiltIn FROM pack WHERE id = ?", arguments: [packID]) == true {
                throw PackStoreError.builtInPack(id: packID)
            }
            try db.execute(sql: "DELETE FROM entry WHERE packID = ?", arguments: [packID])
            try db.execute(sql: "DELETE FROM pack WHERE id = ?", arguments: [packID])
        }
    }

    // MARK: Storage

    private static func store(_ pack: Pack, isBuiltIn: Bool, contentHash: String?, in db: Database) throws {
        if try Bool.fetchOne(db, sql: "SELECT 1 FROM pack WHERE id = ?", arguments: [pack.id]) == true {
            try db.execute(sql: "DELETE FROM entry WHERE packID = ?", arguments: [pack.id])
            try db.execute(
                sql: "UPDATE pack SET name = ?, author = ?, version = ?, ruleset = ?, license = ?, isBuiltIn = ?, contentHash = ? WHERE id = ?",
                arguments: [pack.name, pack.author, pack.version, pack.ruleset, pack.license, isBuiltIn, contentHash, pack.id]
            )
        } else {
            let edge = isBuiltIn ? "MAX(priority) + 1" : "MIN(priority) - 1"
            let priority = try Int.fetchOne(db, sql: "SELECT \(edge) FROM pack") ?? 0
            try db.execute(
                sql: "INSERT INTO pack (id, name, author, version, ruleset, license, isBuiltIn, isEnabled, priority, contentHash) VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?)",
                arguments: [pack.id, pack.name, pack.author, pack.version, pack.ruleset, pack.license, isBuiltIn, priority, contentHash]
            )
        }
        let insert = try db.cachedStatement(sql: """
            INSERT INTO entry (packID, position, entryID, name, category, normalizedName, normalizedAliases, body, subtitle, aliases, displaySize, facts, source)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """)
        let encoder = JSONEncoder()
        for (position, entry) in pack.entries.enumerated() {
            try insert.execute(arguments: [
                pack.id,
                position,
                entry.id,
                entry.name,
                entry.category.rawValue,
                entry.termKey.normalizedName,
                entry.aliases.map(Normalizer.normalize).joined(separator: "\n"),
                entry.body,
                entry.subtitle,
                String(decoding: try encoder.encode(entry.aliases), as: UTF8.self),
                entry.displaySize?.rawValue,
                String(decoding: try encoder.encode(entry.facts), as: UTF8.self),
                entry.source,
            ])
        }
    }

    private static func entry(from row: Row) throws -> Entry {
        let decoder = JSONDecoder()
        let category: String = row["category"]
        let displaySize: String? = row["displaySize"]
        let aliases: String = row["aliases"]
        let facts: String = row["facts"]
        return Entry(
            id: row["entryID"],
            name: row["name"],
            category: TermCategory(rawValue: category) ?? .other,
            body: row["body"],
            subtitle: row["subtitle"],
            aliases: try decoder.decode([String].self, from: Data(aliases.utf8)),
            displaySize: displaySize.flatMap(DisplaySize.init(rawValue:)),
            facts: try decoder.decode([Fact].self, from: Data(facts.utf8)),
            source: row["source"]
        )
    }

    private static let migrator: DatabaseMigrator = {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.create(table: "pack") { t in
                t.primaryKey("id", .text)
                t.column("name", .text).notNull()
                t.column("author", .text)
                t.column("version", .integer).notNull()
                t.column("ruleset", .text).notNull()
                t.column("license", .text)
                t.column("isBuiltIn", .boolean).notNull()
                t.column("isEnabled", .boolean).notNull()
                t.column("priority", .integer).notNull()
                t.column("contentHash", .text)
            }
            try db.create(table: "entry") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("packID", .text).notNull().references("pack", onDelete: .cascade)
                t.column("position", .integer).notNull()
                t.column("entryID", .text).notNull()
                t.column("name", .text).notNull()
                t.column("category", .text).notNull()
                t.column("normalizedName", .text).notNull()
                t.column("normalizedAliases", .text).notNull()
                t.column("body", .text).notNull()
                t.column("subtitle", .text)
                t.column("aliases", .text).notNull()
                t.column("displaySize", .text)
                t.column("facts", .text).notNull()
                t.column("source", .text)
                t.uniqueKey(["packID", "entryID"])
            }
            try db.create(virtualTable: "entrySearch", using: FTS5()) { t in
                t.synchronize(withTable: "entry")
                t.tokenizer = .porter(wrapping: .unicode61())
                t.column("normalizedName")
                t.column("normalizedAliases")
                t.column("body")
            }
            try db.create(table: "mute") { t in
                t.column("category", .text).notNull()
                t.column("normalizedName", .text).notNull()
                t.primaryKey(["category", "normalizedName"])
            }
            try db.create(table: "pin") { t in
                t.primaryKey("position", .integer)
                t.column("terms", .text).notNull()
            }
        }
        // The stemmed index above also stems the typed prefix, so "concentra" matched nothing. This second,
        // unstemmed index handles prefixes; the stemmed one still matches related word forms.
        migrator.registerMigration("v2-prefix-search") { db in
            try db.create(virtualTable: "entryPrefix", using: FTS5()) { t in
                t.synchronize(withTable: "entry")
                t.tokenizer = .unicode61()
                t.column("normalizedName")
                t.column("normalizedAliases")
                t.column("body")
            }
        }
        // `createdAt` is seconds since 2001, so a saved date reads back exactly.
        migrator.registerMigration("v3-corrections") { db in
            try db.create(table: "correction") { t in
                t.column("phrase", .text).notNull()
                t.column("category", .text).notNull()
                t.column("normalizedName", .text).notNull()
                t.column("createdAt", .double).notNull()
                t.primaryKey(["phrase", "category", "normalizedName"])
            }
        }
        return migrator
    }()
}
