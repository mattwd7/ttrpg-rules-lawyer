import Foundation
import RulesContent
import TermMatcher

/// What the correction picker says before saving a phrase as a correction for a term.
/// Warnings can be overridden with "Save anyway". Blocks can't.
public struct CorrectionCheck: Equatable, Sendable {
    public enum Block: Equatable, Sendable {
        /// Nothing is left once punctuation is removed.
        case empty
        /// The phrase contains the wake phrase or one of its accepted mishearings.
        case wakePhrase
        /// The phrase already finds this term.
        case alreadyFinds
    }

    public enum Warning: Hashable, Sendable {
        /// Every word is an everyday word.
        case commonWords
        /// The whole phrase already matches these other terms exactly.
        case alreadyMatches([TermKey])
    }

    /// The normalized phrase that would be saved.
    public let phrase: String
    public let term: TermKey
    public let block: Block?
    public let warnings: [Warning]

    public var canSave: Bool { block == nil }

    /// The blocks that apply whichever term is chosen. The picker shows these before listing terms.
    public static func phraseBlock(_ text: String, parser: CommandParser = CommandParser()) -> Block? {
        let tokens = Normalizer.tokens(text)
        if tokens.isEmpty { return .empty }
        if parser.findWake(in: tokens) != nil { return .wakePhrase }
        return nil
    }

    public init(text: String, term: TermKey, library: ContentLibrary, everyday: EverydayWords, parser: CommandParser = CommandParser()) {
        let tokens = Normalizer.tokens(text)
        phrase = tokens.joined(separator: " ")
        self.term = term
        let matched = Set(library.index.matches(in: tokens, fuzzy: .none)
            .filter { $0.tokenRange == 0..<tokens.count }
            .flatMap(\.keys))
        if let block = Self.phraseBlock(text, parser: parser) {
            self.block = block
        } else if matched.contains(term) {
            block = .alreadyFinds
        } else {
            block = nil
        }
        var warnings: [Warning] = []
        if !tokens.isEmpty, tokens.allSatisfy(everyday.contains) {
            warnings.append(.commonWords)
        }
        let others = matched.subtracting([term])
        if !others.isEmpty {
            warnings.append(.alreadyMatches(others.sorted()))
        }
        self.warnings = block == nil ? warnings : []
    }

    // MARK: Messages

    /// The message for a block that applies whichever term is chosen.
    public static func message(for block: Block) -> String {
        switch block {
        case .empty:
            "Select at least one word."
        case .wakePhrase:
            "A correction can't include “Rules Lawyer” or the ways it gets misheard, because those start a voice command."
        case .alreadyFinds:
            "This phrase already finds that term."
        }
    }

    public func blockMessage(library: ContentLibrary) -> String? {
        guard let block else { return nil }
        if block == .alreadyFinds {
            return "“\(phrase)” already finds \(library.label(for: term))."
        }
        return Self.message(for: block)
    }

    public func message(for warning: Warning, library: ContentLibrary) -> String {
        switch warning {
        case .commonWords:
            let what = phrase.contains(" ") ? "is made of common words" : "is a common word"
            return "“\(phrase)” \(what). Expect false alarms when it's said for other reasons."
        case .alreadyMatches(let terms):
            let names = ListFormatter.localizedString(byJoining: terms.map { library.label(for: $0) })
            return "“\(phrase)” already matches \(names). Both will show."
        }
    }
}
