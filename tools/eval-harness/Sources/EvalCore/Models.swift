import Foundation

public struct TranscriptSegment: Codable, Equatable, Sendable {
    public let start: Double
    public let end: Double
    public let text: String

    public init(start: Double, end: Double, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }
}

public enum TermKind: String, Codable, Sendable {
    case card, chip, wake
}

public struct TermSpec: Codable, Equatable, Sendable {
    public let name: String
    public let kind: TermKind
    public let aliases: [String]?

    public init(name: String, kind: TermKind, aliases: [String]? = nil) {
        self.name = name
        self.kind = kind
        self.aliases = aliases
    }

    public var phrases: [String] { [name] + (aliases ?? []) }
}

public struct LabeledMention: Codable, Equatable, Sendable {
    public let time: Double
    public let term: String

    public init(time: Double, term: String) {
        self.time = time
        self.term = term
    }
}

public struct Labels: Codable, Equatable, Sendable {
    public let windowStart: Double
    public let windowEnd: Double
    public let mentions: [LabeledMention]

    public init(windowStart: Double, windowEnd: Double, mentions: [LabeledMention]) {
        self.windowStart = windowStart
        self.windowEnd = windowEnd
        self.mentions = mentions
    }
}
