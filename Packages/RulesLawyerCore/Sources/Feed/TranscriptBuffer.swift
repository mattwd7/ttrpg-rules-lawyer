import Foundation
import TermMatcher

/// What the live transcript strip shows: recent finalized lines, then the in-progress line.
/// It lives in memory only and is never saved.
public struct TranscriptBuffer: Sendable {
    public struct Line: Equatable, Sendable {
        /// Unique within the buffer and increasing, so a selection in the strip can refer to its line.
        public let id: Int
        public let segment: ProcessedSegment
        public let at: Date
    }

    /// Seconds of speech to keep, counted back from the newest line, so nothing disappears during silence.
    public var window: TimeInterval
    public private(set) var lines: [Line] = []
    /// The in-progress text, with highlights on any of it that has already matched.
    public private(set) var volatile: ProcessedSegment?
    private var nextLineID = 0

    public init(window: TimeInterval = 180) {
        self.window = window
    }

    public mutating func append(_ segment: ProcessedSegment, at now: Date) {
        lines.append(Line(id: nextLineID, segment: segment, at: now))
        nextLineID += 1
        volatile = nil
        lines.removeAll { now.timeIntervalSince($0.at) > window }
    }

    public func line(id: Int) -> Line? {
        lines.first { $0.id == id }
    }

    /// Recomputes the term highlights of every kept line after the content changes, so words that match now
    /// light up. Wake-phrase and asked highlights stay as they were, and new term highlights that overlap them
    /// are dropped. Detections don't change, so nothing re-enters the feed.
    public mutating func rehighlight(_ highlights: (String) -> [Highlight]) {
        lines = lines.map { line in
            let kept = line.segment.highlights.filter { $0.kind == .wake || $0.kind == .asked }
            let fresh = highlights(line.segment.text).filter { highlight in
                (highlight.kind == .card || highlight.kind == .chip) && !kept.contains { $0.range.overlaps(highlight.range) }
            }
            let segment = ProcessedSegment(
                text: line.segment.text,
                detections: line.segment.detections,
                highlights: (kept + fresh).sorted { $0.range.lowerBound < $1.range.lowerBound }
            )
            return Line(id: line.id, segment: segment, at: line.at)
        }
    }

    /// Replaces the in-progress text, without highlights. Blank text clears it.
    public mutating func setVolatile(_ text: String?) {
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            volatile = nil
            return
        }
        volatile = ProcessedSegment(text: text, detections: [], highlights: [])
    }

    /// Shows a preview's highlights on the in-progress text. Ignored if that text has changed since.
    public mutating func showPreview(_ preview: ProcessedSegment) {
        guard preview.text == volatile?.text, preview != volatile else { return }
        volatile = preview
    }
}
