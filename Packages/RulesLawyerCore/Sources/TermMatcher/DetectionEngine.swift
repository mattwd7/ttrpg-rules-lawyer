import Foundation
import RulesContent

public enum Detection: Equatable, Sendable {
    case heard(keys: Set<TermKey>, displaySize: DisplaySize)
    case asked(keys: Set<TermKey>)
    case notFound(query: String)
}

public struct Highlight: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case card, chip, wake, asked
    }

    public let range: Range<String.Index>
    public let kind: Kind
    public let keys: Set<TermKey>

    public init(range: Range<String.Index>, kind: Kind, keys: Set<TermKey>) {
        self.range = range
        self.kind = kind
        self.keys = keys
    }
}

public struct ProcessedSegment: Equatable, Sendable {
    public let text: String
    public let detections: [Detection]
    public let highlights: [Highlight]

    public init(text: String, detections: [Detection], highlights: [Highlight]) {
        self.text = text
        self.detections = detections
        self.highlights = highlights
    }
}

public struct DetectionEngine: Sendable {
    public var index: PhraseIndex
    public var muted: Set<TermKey>
    public var commandsEnabled: Bool
    public var followUpWindow: TimeInterval
    public let parser: CommandParser
    private var awaitingRequestSince: Date?

    public init(
        index: PhraseIndex,
        muted: Set<TermKey> = [],
        commandsEnabled: Bool = true,
        followUpWindow: TimeInterval = 4,
        parser: CommandParser = CommandParser()
    ) {
        self.index = index
        self.muted = muted
        self.commandsEnabled = commandsEnabled
        self.followUpWindow = followUpWindow
        self.parser = parser
    }

    public mutating func process(_ segment: String, at now: Date) -> ProcessedSegment {
        var output = Output(tokens: Normalizer.tokenize(segment))
        let words = output.tokens.map(\.text)

        if let since = awaitingRequestSince {
            awaitingRequestSince = nil
            if commandsEnabled, now.timeIntervalSince(since) <= followUpWindow, !words.isEmpty {
                let request = parser.parseRequest(words)
                if !request.isEmpty {
                    resolve(request, startingAt: 0, into: &output)
                    return output.segment(segment)
                }
            }
        }

        guard commandsEnabled, let wake = parser.findWake(in: words) else {
            ambient(words, into: &output)
            return output.segment(segment)
        }
        ambient(Array(words[..<wake.lowerBound]), into: &output)
        let request = parser.parseRequest(Array(words[wake.upperBound...]))
        if !request.isEmpty {
            output.highlight(wake, .wake, [])
            resolve(request, startingAt: wake.upperBound, into: &output)
        } else if wake.lowerBound == 0 {
            output.highlight(wake, .wake, [])
            awaitingRequestSince = now
        }
        return output.segment(segment)
    }

    /// Matches the settled start of in-progress text, without changing the engine's state.
    ///
    /// Only the first `settledTokens` tokens are matched. Until every token is settled, a match waits while more
    /// words could still make it a longer term ("shield" before "of faith"), and a voice command waits for a word
    /// after the requested name, which may be a category word ("light" before "spell"). "Couldn't find" and
    /// follow-up requests after a bare wake phrase wait for the finalized text.
    public func preview(_ text: String, settledTokens: Int) -> ProcessedSegment {
        let tokens = Normalizer.tokenize(text)
        let count = min(max(settledTokens, 0), tokens.count)
        var output = Output(tokens: tokens)
        guard count > 0, awaitingRequestSince == nil else { return output.segment(text) }
        let words = tokens[..<count].map(\.text)
        let isComplete = count == tokens.count
        let ready: (Range<Int>) -> Bool = { range in isComplete || !index.couldExtend(range, in: words) }

        guard commandsEnabled, let wake = parser.findWake(in: words) else {
            ambient(words, into: &output, where: ready)
            return output.segment(text)
        }
        ambient(Array(words[..<wake.lowerBound]), into: &output, where: ready)
        let request = parser.parseRequest(Array(words[wake.upperBound...]))
        if !request.isEmpty, let match = requestMatch(request) {
            let range = match.range.shifted(by: wake.upperBound)
            if isComplete || (range.upperBound < count && ready(range)) {
                output.highlight(wake, .wake, [])
                output.detections.append(.asked(keys: match.keys))
                output.highlight(range, .asked, match.keys)
            }
        }
        return output.segment(text)
    }

    private func ambient(_ words: [String], into output: inout Output, where accept: (Range<Int>) -> Bool = { _ in true }) {
        for match in index.matches(in: words, fuzzy: .cardsOnly) where accept(match.tokenRange) {
            let keys = match.keys.subtracting(muted)
            guard !keys.isEmpty else { continue }
            let size: DisplaySize = keys.contains { index.terms[$0]?.displaySize == .card } ? .card : .chip
            output.detections.append(.heard(keys: keys, displaySize: size))
            output.highlight(match.tokenRange, size == .card ? .card : .chip, keys)
        }
    }

    private func resolve(_ request: CommandRequest, startingAt start: Int, into output: inout Output) {
        if let match = requestMatch(request) {
            output.detections.append(.asked(keys: match.keys))
            output.highlight(match.range.shifted(by: start), .asked, match.keys)
        } else {
            output.detections.append(.notFound(query: request.fullTokens.joined(separator: " ")))
        }
    }

    /// The requested term and its range within the request's words, if anything matches.
    private func requestMatch(_ request: CommandRequest) -> (range: Range<Int>, keys: Set<TermKey>)? {
        if let best = bestMatch(request.tokens, category: request.category) {
            return (best.range.shifted(by: request.offset), best.keys)
        }
        if request.category != nil, let best = bestMatch(request.fullTokens, category: nil) {
            return (best.range.shifted(by: request.fullOffset), best.keys)
        }
        return nil
    }

    private func bestMatch(_ words: [String], category: TermCategory?) -> (range: Range<Int>, keys: Set<TermKey>)? {
        let candidates: [(range: Range<Int>, keys: Set<TermKey>)] = index.matches(in: words, fuzzy: .all).compactMap { match in
            let keys = category.map { wanted in match.keys.filter { $0.category == wanted } } ?? match.keys
            return keys.isEmpty ? nil : (match.tokenRange, keys)
        }
        return candidates.max { $0.range.count < $1.range.count }
    }

    private struct Output {
        let tokens: [Token]
        var detections: [Detection] = []
        var highlights: [Highlight] = []

        mutating func highlight(_ tokenRange: Range<Int>, _ kind: Highlight.Kind, _ keys: Set<TermKey>) {
            let range = tokens[tokenRange.lowerBound].range.lowerBound..<tokens[tokenRange.upperBound - 1].range.upperBound
            highlights.append(Highlight(range: range, kind: kind, keys: keys))
        }

        func segment(_ text: String) -> ProcessedSegment {
            ProcessedSegment(text: text, detections: detections, highlights: highlights.sorted { $0.range.lowerBound < $1.range.lowerBound })
        }
    }
}

private extension Range where Bound == Int {
    func shifted(by offset: Int) -> Range<Int> {
        (lowerBound + offset)..<(upperBound + offset)
    }
}
