import Feed
import Foundation
import RulesContent
import TermMatcher

public enum StripStyle: Equatable, Sendable {
    case plain
    case card(TermCategory)
    case chip
    case wake
    case asked
    case volatile
}

public struct StripRun: Equatable, Sendable {
    public let text: String
    public let style: StripStyle
    /// The highlighted item's terms. Empty for plain, wake, and volatile text.
    public let keys: Set<TermKey>

    public init(_ text: String, _ style: StripStyle = .plain, keys: Set<TermKey> = []) {
        self.text = text
        self.style = style
        self.keys = keys
    }
}

/// One whitespace-separated word. It's split into runs where a highlight starts or ends inside it,
/// so "fireball," underlines "fireball" but not the comma.
public struct StripWord: Equatable, Identifiable, Sendable {
    /// Where a finalized word sits, so it can be selected. In-progress words have none and can't be selected.
    /// Sources sort in strip order: by line, then by position in the line.
    public struct Source: Hashable, Comparable, Sendable {
        public let lineID: Int
        /// The word's position in its line, from 0.
        public let index: Int

        public init(lineID: Int, index: Int) {
            self.lineID = lineID
            self.index = index
        }

        public static func < (lhs: Source, rhs: Source) -> Bool {
            (lhs.lineID, lhs.index) < (rhs.lineID, rhs.index)
        }
    }

    public let id: String
    public let runs: [StripRun]
    public let source: Source?

    public init(id: String, runs: [StripRun], source: Source? = nil) {
        self.id = id
        self.runs = runs
        self.source = source
    }

    public var text: String { runs.map(\.text).joined() }

    /// True for a word of the in-progress line.
    public var isInProgress: Bool { id.hasPrefix("volatile/") }
}

public enum StripWords {
    /// Finalized lines in order, then the in-progress line, as a flat list of words for the strip to wrap.
    /// In-progress words are dimmed, except where they have already matched.
    public static func build(lines: [TranscriptBuffer.Line], volatile: ProcessedSegment?) -> [StripWord] {
        var words: [StripWord] = []
        var previousAt: Date?
        var sameTimeCount = 0
        for line in lines {
            sameTimeCount = line.at == previousAt ? sameTimeCount + 1 : 0
            previousAt = line.at
            let prefix = "\(line.at.timeIntervalSinceReferenceDate)/\(sameTimeCount)"
            for (index, runs) in wordRuns(in: line.segment).enumerated() {
                words.append(StripWord(id: "\(prefix)/\(index)", runs: runs, source: StripWord.Source(lineID: line.id, index: index)))
            }
        }
        if let volatile {
            for (index, runs) in wordRuns(in: volatile).enumerated() {
                let dimmed = runs.map { $0.style == .plain ? StripRun($0.text, .volatile) : $0 }
                words.append(StripWord(id: "volatile/\(index)", runs: dimmed))
            }
        }
        return words
    }

    static func wordRuns(in segment: ProcessedSegment) -> [[StripRun]] {
        wordRanges(in: segment.text).map { runs(in: $0, of: segment) }
    }

    /// The whitespace-separated words of a line, as the strip shows them.
    public static func wordRanges(in text: String) -> [Range<String.Index>] {
        var result: [Range<String.Index>] = []
        var start: String.Index?
        var index = text.startIndex
        while index <= text.endIndex {
            let atBreak = index == text.endIndex || text[index].isWhitespace
            if atBreak, let wordStart = start {
                result.append(wordStart..<index)
                start = nil
            } else if !atBreak, start == nil {
                start = index
            }
            guard index < text.endIndex else { break }
            index = text.index(after: index)
        }
        return result
    }

    private static func runs(in word: Range<String.Index>, of segment: ProcessedSegment) -> [StripRun] {
        var cuts = Set([word.lowerBound, word.upperBound])
        for highlight in segment.highlights {
            for bound in [highlight.range.lowerBound, highlight.range.upperBound] where word.contains(bound) {
                cuts.insert(bound)
            }
        }
        let sorted = cuts.sorted()
        return zip(sorted, sorted.dropFirst()).map { lower, upper in
            let text = String(segment.text[lower..<upper])
            guard let highlight = segment.highlights.first(where: { $0.range.contains(lower) }) else {
                return StripRun(text)
            }
            return StripRun(text, style(for: highlight), keys: highlight.keys)
        }
    }

    private static func style(for highlight: Highlight) -> StripStyle {
        switch highlight.kind {
        case .card: .card(highlight.keys.min()?.category ?? .other)
        case .chip: .chip
        case .wake: .wake
        case .asked: .asked
        }
    }
}
