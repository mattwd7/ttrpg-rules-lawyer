import GRDB
import RulesContent

extension PackDatabase {
    /// Full-text search of names, aliases, and body text in the enabled packs. Every word matches as a prefix,
    /// so results appear while typing. One result per term, best first: an exact name or alias, then names
    /// and aliases that start with the query, then everything else by relevance.
    public func search(_ text: String, limit: Int = 50) throws -> [TermKey] {
        let words = Normalizer.tokens(text)
        guard !words.isEmpty else { return [] }
        let query = words.joined(separator: " ")
        let pattern = words.map { "\"\($0)\"*" }.joined(separator: " ")
        // Stemmed matches (related word forms) first, then unstemmed prefix matches.
        let rows = try queue.read { db in
            try ["entrySearch", "entryPrefix"].flatMap { table in
                try Row.fetchAll(db, sql: """
                    SELECT entry.category, entry.normalizedName, entry.normalizedAliases
                    FROM \(table)
                    JOIN entry ON entry.id = \(table).rowid
                    JOIN pack ON pack.id = entry.packID
                    WHERE \(table) MATCH ? AND pack.isEnabled
                    ORDER BY bm25(\(table), 10.0, 5.0, 1.0)
                    """, arguments: [pattern])
            }
        }

        var best: [TermKey: (tier: Int, rank: Int)] = [:]
        for (rank, row) in rows.enumerated() {
            guard let category = TermCategory(rawValue: row["category"]) else { continue }
            let name: String = row["normalizedName"]
            let aliases: String = row["normalizedAliases"]
            let phrases = [name] + aliases.split(separator: "\n").map(String.init)
            let tier = phrases.contains(query) ? 0 : phrases.contains { $0.hasPrefix(query) } ? 1 : 2
            let key = TermKey(category: category, name: name)
            if let current = best[key], (current.tier, current.rank) <= (tier, rank) { continue }
            best[key] = (tier, rank)
        }
        return best.sorted { ($0.value.tier, $0.value.rank) < ($1.value.tier, $1.value.rank) }.prefix(limit).map(\.key)
    }
}
