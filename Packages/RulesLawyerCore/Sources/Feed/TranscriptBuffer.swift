import Foundation
import TermMatcher

/// What the live transcript strip shows: recent finalized lines, then the in-progress line.
/// It lives in memory only and is never saved.
public struct TranscriptBuffer: Sendable {
    public struct Line: Equatable, Sendable {
        public let segment: ProcessedSegment
        public let at: Date
    }

    /// Seconds of speech to keep, counted back from the newest line, so nothing disappears during silence.
    public var window: TimeInterval
    public private(set) var lines: [Line] = []
    /// The in-progress text, with highlights on any of it that has already matched.
    public private(set) var volatile: ProcessedSegment?

    public init(window: TimeInterval = 180) {
        self.window = window
    }

    public mutating func append(_ segment: ProcessedSegment, at now: Date) {
        lines.append(Line(segment: segment, at: now))
        volatile = nil
        lines.removeAll { now.timeIntervalSince($0.at) > window }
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
