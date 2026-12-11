/// Words selected in the strip's finalized lines, to save as a correction. A selection can span lines,
/// because the transcriber often ends a line at a pause, not at the end of a sentence.
public struct StripSelection: Equatable, Sendable {
    /// The first and last selected words, in strip order.
    public private(set) var first: StripWord.Source
    public private(set) var last: StripWord.Source

    public init(word: StripWord.Source) {
        first = word
        last = word
    }

    public func contains(_ source: StripWord.Source) -> Bool {
        first <= source && source <= last
    }

    /// Tapping another word. A word before the selection becomes its first word, a word after it
    /// becomes its last, and a word inside it becomes the new last word.
    public mutating func extend(to word: StripWord.Source) {
        if word < first {
            first = word
        } else {
            last = word
        }
    }

    /// Dragging the start handle. It can't pass the last word.
    public mutating func moveStart(to word: StripWord.Source) {
        first = min(word, last)
    }

    /// Dragging the end handle. It can't pass the first word.
    public mutating func moveEnd(to word: StripWord.Source) {
        last = max(word, first)
    }
}
