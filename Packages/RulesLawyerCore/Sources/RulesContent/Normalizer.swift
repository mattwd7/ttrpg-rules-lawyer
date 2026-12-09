import Foundation

public struct Token: Equatable, Sendable {
    public let text: String
    public let range: Range<String.Index>

    public init(text: String, range: Range<String.Index>) {
        self.text = text
        self.range = range
    }
}

public enum Normalizer {
    public static func normalize(_ text: String) -> String {
        tokens(text).joined(separator: " ")
    }

    public static func tokens(_ text: String) -> [String] {
        tokenize(text).map(\.text)
    }

    public static func tokenize(_ text: String) -> [Token] {
        var result: [Token] = []
        var current = String.UnicodeScalarView()
        var start: String.Index?
        var end = text.startIndex

        func finishToken() {
            if let start, !current.isEmpty {
                result.append(Token(text: String(current), range: start..<end))
            }
            current = String.UnicodeScalarView()
            start = nil
        }

        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(after: index)
            let folded = String(text[index]).lowercased().folding(options: .diacriticInsensitive, locale: posix)
            if folded.unicodeScalars.allSatisfy(apostrophes.contains) {
                index = next
                continue
            }
            if !folded.isEmpty, folded.unicodeScalars.allSatisfy(CharacterSet.alphanumerics.contains) {
                if start == nil { start = index }
                current.append(contentsOf: folded.unicodeScalars)
                end = next
            } else {
                finishToken()
            }
            index = next
        }
        finishToken()
        return result
    }

    private static let posix = Locale(identifier: "en_US_POSIX")
    private static let apostrophes: Set<Unicode.Scalar> = ["'", "\u{2018}", "\u{2019}"]
}
