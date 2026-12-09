import Foundation

public enum Markdown {
    public static func join(_ lines: [String]) -> String {
        var result = ""
        var previousWasBlockLine = false
        for raw in lines {
            var line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            if let text = headingText(line) { line = "**\(text)**" }
            let isBlockLine = isListOrTableLine(line)
            if !result.isEmpty {
                result += isBlockLine && previousWasBlockLine ? "\n" : "\n\n"
            }
            result += line
            previousWasBlockLine = isBlockLine
        }
        return result
    }

    public static func section(_ markdown: String, heading: String) -> String? {
        let lines = markdown.components(separatedBy: "\n")
        guard let start = lines.firstIndex(where: { headingText($0) == heading }), let level = headingLevel(lines[start]) else {
            return nil
        }
        var body: [String] = []
        var continuesParagraph = false
        for raw in lines[(start + 1)...] {
            if let next = headingLevel(raw), next <= level { break }
            let line = raw.trimmingCharacters(in: .whitespaces)
            if let text = headingText(line) {
                body.append("**\(text)**")
                continuesParagraph = false
            } else if line.isEmpty {
                continuesParagraph = false
            } else if continuesParagraph, !isListOrTableLine(line), let last = body.popLast() {
                body.append(last + " " + line)
            } else {
                body.append(line)
                continuesParagraph = !isListOrTableLine(line)
            }
        }
        let text = join(body)
        return text.isEmpty ? nil : text
    }

    static func isListOrTableLine(_ line: String) -> Bool {
        line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("|")
    }

    static func headingLevel(_ line: String) -> Int? {
        let hashes = line.prefix { $0 == "#" }.count
        guard hashes > 0, line.dropFirst(hashes).first == " " else { return nil }
        return hashes
    }

    static func headingText(_ line: String) -> String? {
        guard let level = headingLevel(line) else { return nil }
        return line.dropFirst(level).trimmingCharacters(in: .whitespaces)
    }
}
