public struct TermDetection: Equatable, Sendable {
    public let term: String
    public let kind: TermKind
    public let start: Double
    public let end: Double
    public let segmentText: String
}

public struct NaiveMatcher: Sendable {
    private let phrases: [(tokens: [String], spec: TermSpec)]

    public init(terms: [TermSpec]) {
        let all = terms.flatMap { spec in
            spec.phrases.map { (tokens: Normalizer.tokens($0), spec: spec) }
        }
        phrases = all.filter { !$0.tokens.isEmpty }.sorted { $0.tokens.count > $1.tokens.count }
    }

    public func detections(in segments: [TranscriptSegment]) -> [TermDetection] {
        segments.flatMap { segment in
            let tokens = Normalizer.tokens(segment.text)
            var claimed = Array(repeating: false, count: tokens.count)
            var hits: [(position: Int, spec: TermSpec)] = []
            for (phraseTokens, spec) in phrases where phraseTokens.count <= tokens.count {
                for start in 0...(tokens.count - phraseTokens.count) {
                    let range = start..<(start + phraseTokens.count)
                    if !claimed[range].contains(true), Array(tokens[range]) == phraseTokens {
                        range.forEach { claimed[$0] = true }
                        hits.append((start, spec))
                    }
                }
            }
            return hits.sorted { $0.position < $1.position }.map {
                TermDetection(term: $0.spec.name, kind: $0.spec.kind, start: segment.start, end: segment.end, segmentText: segment.text)
            }
        }
    }
}
