import Foundation

/// The block structure of an entry body. Inline bold and italic stay in the strings; the views render them.
public enum MarkdownBlock: Equatable, Sendable {
    case paragraph(String)
    case bullets([String])
    case numbered([String])
    case table(header: [String], rows: [[String]])
}

public enum MarkdownBlocks {
    /// Parses the pack Markdown subset. Blank lines separate blocks. Consecutive lines of the same list or
    /// table kind form one block; consecutive plain lines join into one paragraph.
    public static func parse(_ body: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var pending: [String] = []
        var pendingKind: LineKind?

        func flush() {
            defer { pending = []; pendingKind = nil }
            guard let kind = pendingKind, !pending.isEmpty else { return }
            switch kind {
            case .text: blocks.append(.paragraph(pending.joined(separator: " ")))
            case .bullet: blocks.append(.bullets(pending))
            case .numbered: blocks.append(.numbered(pending))
            case .table: blocks.append(table(pending))
            }
        }

        for rawLine in body.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else {
                flush()
                continue
            }
            let (kind, content) = classify(line)
            if kind != pendingKind { flush() }
            pendingKind = kind
            pending.append(content)
        }
        flush()
        return blocks
    }

    private enum LineKind {
        case text, bullet, numbered, table
    }

    private static func classify(_ line: String) -> (LineKind, String) {
        if line.hasPrefix("- ") || line.hasPrefix("* ") {
            return (.bullet, String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces))
        }
        if let match = line.firstMatch(of: /^\d+\.\s+/) {
            return (.numbered, String(line[match.range.upperBound...]))
        }
        if line.hasPrefix("|") {
            return (.table, line)
        }
        return (.text, line)
    }

    private static func table(_ lines: [String]) -> MarkdownBlock {
        let rows = lines.map(cells).filter { !isSeparator($0) }
        guard let header = rows.first else { return .table(header: [], rows: []) }
        return .table(header: header, rows: Array(rows.dropFirst()))
    }

    private static func cells(_ line: String) -> [String] {
        var trimmed = Substring(line)
        if trimmed.hasPrefix("|") { trimmed = trimmed.dropFirst() }
        if trimmed.hasSuffix("|") { trimmed = trimmed.dropLast() }
        return trimmed.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func isSeparator(_ cells: [String]) -> Bool {
        cells.allSatisfy { $0.wholeMatch(of: /:?-+:?/) != nil }
    }
}
