public struct DisplaySizeResolver: Sendable {
    private let everydayWords: Set<String>

    public init(everydayWords: Set<String>) {
        self.everydayWords = Set(everydayWords.map(Normalizer.normalize))
    }

    public func resolve(_ entry: Entry) -> DisplaySize {
        if let explicit = entry.displaySize { return explicit }
        let tokens = Normalizer.tokens(entry.name)
        return tokens.count == 1 && everydayWords.contains(tokens[0]) ? .chip : .card
    }
}
