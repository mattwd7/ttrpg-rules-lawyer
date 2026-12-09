import Foundation
import TermMatcher

public struct TranscriptBuffer: Sendable {
    public struct Line: Equatable, Sendable {
        public let segment: ProcessedSegment
        public let at: Date
    }

    public var window: TimeInterval
    public private(set) var lines: [Line] = []
    public private(set) var volatile: String?

    public init(window: TimeInterval = 60) {
        self.window = window
    }

    public mutating func append(_ segment: ProcessedSegment, at now: Date) {
        lines.append(Line(segment: segment, at: now))
        volatile = nil
        prune(now: now)
    }

    public mutating func setVolatile(_ text: String?) {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        volatile = trimmed.isEmpty ? nil : text
    }

    public mutating func prune(now: Date) {
        lines.removeAll { now.timeIntervalSince($0.at) > window }
    }
}
