import Foundation

public struct PackIssue: Equatable, Sendable, CustomStringConvertible {
    public let entryID: String?
    public let field: String
    public let message: String

    public init(entryID: String? = nil, field: String, message: String) {
        self.entryID = entryID
        self.field = field
        self.message = message
    }

    public var description: String {
        if let entryID { return "Entry \"\(entryID)\": \(field) \(message)" }
        return "\(field) \(message)"
    }
}

public struct PackValidationError: Error, Equatable, Sendable {
    public let issues: [PackIssue]
}

public enum PackValidator {
    public static func validate(_ data: Data) -> Result<Pack, PackValidationError> {
        let raw: RawPack
        do {
            raw = try JSONDecoder().decode(RawPack.self, from: data)
        } catch DecodingError.typeMismatch(_, let context), DecodingError.valueNotFound(_, let context) {
            return failure(PackIssue(field: path(context.codingPath), message: "has the wrong type"))
        } catch DecodingError.keyNotFound(let key, let context) {
            return failure(PackIssue(field: path(context.codingPath + [key]), message: "is required"))
        } catch {
            return failure(PackIssue(field: "file", message: "is not valid JSON"))
        }

        var issues: [PackIssue] = []
        let id = trimmed(raw.id)
        let name = trimmed(raw.name)
        if raw.format != Pack.formatIdentifier {
            issues.append(PackIssue(field: "format", message: "must be \"\(Pack.formatIdentifier)\""))
        }
        if raw.schemaVersion != Pack.currentSchemaVersion {
            issues.append(PackIssue(field: "schemaVersion", message: "must be \(Pack.currentSchemaVersion)"))
        }
        if id == nil { issues.append(PackIssue(field: "id", message: "is required")) }
        if name == nil { issues.append(PackIssue(field: "name", message: "is required")) }
        if (raw.version ?? 0) < 1 {
            issues.append(PackIssue(field: "version", message: "must be a whole number of at least 1"))
        }
        if !Pack.supportedRulesets.contains(raw.ruleset ?? "") {
            issues.append(PackIssue(field: "ruleset", message: "must be one of: \(Pack.supportedRulesets.joined(separator: ", "))"))
        }
        if raw.entries == nil { issues.append(PackIssue(field: "entries", message: "is required")) }

        var entries: [Entry] = []
        var seenIDs = Set<String>()
        for (index, rawEntry) in (raw.entries ?? []).enumerated() {
            let entryID = trimmed(rawEntry.id)
            let label = entryID ?? "#\(index + 1)"
            var entryIssues: [PackIssue] = []
            func add(_ field: String, _ message: String) {
                entryIssues.append(PackIssue(entryID: label, field: field, message: message))
            }

            if let entryID {
                if !seenIDs.insert(entryID).inserted { add("id", "is used by more than one entry") }
            } else {
                add("id", "is required")
            }
            let entryName = trimmed(rawEntry.name)
            if entryName == nil { add("name", "is required") }
            var category: TermCategory?
            if let rawCategory = rawEntry.category {
                category = TermCategory(rawValue: rawCategory)
                if category == nil {
                    add("category", "must be one of: \(TermCategory.allCases.map(\.rawValue).joined(separator: ", "))")
                }
            } else {
                add("category", "is required")
            }
            let body = trimmed(rawEntry.body)
            if body == nil { add("body", "is required") }
            var displaySize: DisplaySize?
            if let rawSize = rawEntry.displaySize {
                displaySize = DisplaySize(rawValue: rawSize)
                if displaySize == nil { add("displaySize", "must be \"card\" or \"chip\"") }
            }

            if entryIssues.isEmpty, let entryID, let entryName, let category, let body {
                entries.append(Entry(
                    id: entryID,
                    name: entryName,
                    category: category,
                    body: body,
                    subtitle: trimmed(rawEntry.subtitle),
                    aliases: (rawEntry.aliases ?? []).compactMap(trimmed),
                    displaySize: displaySize,
                    facts: rawEntry.facts ?? [],
                    source: trimmed(rawEntry.source)
                ))
            }
            issues += entryIssues
        }

        guard issues.isEmpty, let id, let name, let version = raw.version, let ruleset = raw.ruleset else {
            return .failure(PackValidationError(issues: issues))
        }
        return .success(Pack(id: id, name: name, author: trimmed(raw.author), version: version, ruleset: ruleset, license: trimmed(raw.license), entries: entries))
    }

    private static func failure(_ issue: PackIssue) -> Result<Pack, PackValidationError> {
        .failure(PackValidationError(issues: [issue]))
    }

    private static func trimmed(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    private static func path(_ codingPath: [any CodingKey]) -> String {
        guard !codingPath.isEmpty else { return "file" }
        var result = ""
        for key in codingPath {
            if let index = key.intValue {
                result += "[\(index)]"
            } else {
                result += result.isEmpty ? key.stringValue : ".\(key.stringValue)"
            }
        }
        return result
    }
}

private struct RawPack: Decodable {
    let format: String?
    let schemaVersion: Int?
    let id: String?
    let name: String?
    let author: String?
    let version: Int?
    let ruleset: String?
    let license: String?
    let entries: [RawEntry]?
}

private struct RawEntry: Decodable {
    let id: String?
    let name: String?
    let category: String?
    let body: String?
    let subtitle: String?
    let aliases: [String]?
    let displaySize: String?
    let facts: [Fact]?
    let source: String?
}
