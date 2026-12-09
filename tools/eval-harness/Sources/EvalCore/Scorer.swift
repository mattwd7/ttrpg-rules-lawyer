public struct Miss: Equatable, Sendable {
    public let mention: LabeledMention
    public let kind: TermKind
    public let nearbyText: String
}

public struct ScoreReport: Equatable, Sendable {
    public let cardMentions: Int
    public let cardHits: Int
    public let cardDetections: Int
    public let cardTruePositives: Int
    public let chipDetections: Int
    public let wakeMentions: Int
    public let wakeHits: Int
    public let misses: [Miss]
    public let falseAlarms: [TermDetection]

    public var cardRecall: Double? { ratio(cardHits, cardMentions) }
    public var cardPrecision: Double? { ratio(cardTruePositives, cardDetections) }
    public var wakeRecall: Double? { ratio(wakeHits, wakeMentions) }
    public var passes: Bool { (cardRecall ?? 0) >= Scorer.cardRecallTarget && (wakeRecall ?? 0) >= Scorer.wakeRecallTarget }

    private func ratio(_ numerator: Int, _ denominator: Int) -> Double? {
        denominator == 0 ? nil : Double(numerator) / Double(denominator)
    }
}

public enum Scorer {
    public static let tolerance: Double = 10
    public static let cardRecallTarget: Double = 0.8
    public static let wakeRecallTarget: Double = 0.9

    public static func mentionsOutsideWindow(labels: Labels) -> [LabeledMention] {
        labels.mentions.filter { $0.time < labels.windowStart || $0.time > labels.windowEnd }
    }

    public static func duplicateTerms(in terms: [TermSpec]) -> [String] {
        var seen = Set<String>()
        var reported = Set<String>()
        return terms.map(\.name).filter { name in
            let key = Normalizer.normalize(name)
            return !seen.insert(key).inserted && reported.insert(key).inserted
        }
    }

    public static func unknownTerms(labels: Labels, terms: [TermSpec]) -> [String] {
        let known = Set(terms.map { Normalizer.normalize($0.name) })
        var seen = Set<String>()
        return labels.mentions
            .map(\.term)
            .filter { !known.contains(Normalizer.normalize($0)) && seen.insert($0).inserted }
    }

    public static func score(segments: [TranscriptSegment], detections: [TermDetection], labels: Labels, terms: [TermSpec]) -> ScoreReport {
        let kinds = Dictionary(terms.map { (Normalizer.normalize($0.name), $0.kind) }, uniquingKeysWith: { first, _ in first })
        let inWindow = detections.filter { $0.end >= labels.windowStart && $0.start <= labels.windowEnd }
        var used = Set<Int>()
        var cardMentions = 0, cardHits = 0, wakeMentions = 0, wakeHits = 0
        var misses: [Miss] = []

        for mention in labels.mentions.sorted(by: { $0.time < $1.time }) {
            let name = Normalizer.normalize(mention.term)
            guard let kind = kinds[name], kind != .chip else { continue }
            let match = inWindow.indices.first { i in
                !used.contains(i)
                    && Normalizer.normalize(inWindow[i].term) == name
                    && mention.time >= inWindow[i].start - tolerance
                    && mention.time <= inWindow[i].end + tolerance
            }
            if kind == .card { cardMentions += 1 } else { wakeMentions += 1 }
            if let match {
                used.insert(match)
                if kind == .card { cardHits += 1 } else { wakeHits += 1 }
            } else {
                misses.append(Miss(mention: mention, kind: kind, nearbyText: nearbyText(at: mention.time, in: segments)))
            }
        }

        let cardIndices = inWindow.indices.filter { inWindow[$0].kind == .card }
        let falseAlarms = cardIndices.filter { !used.contains($0) }.map { inWindow[$0] }
        return ScoreReport(
            cardMentions: cardMentions,
            cardHits: cardHits,
            cardDetections: cardIndices.count,
            cardTruePositives: cardIndices.count - falseAlarms.count,
            chipDetections: inWindow.filter { $0.kind == .chip }.count,
            wakeMentions: wakeMentions,
            wakeHits: wakeHits,
            misses: misses,
            falseAlarms: falseAlarms
        )
    }

    static func nearbyText(at time: Double, in segments: [TranscriptSegment]) -> String {
        segments
            .filter { $0.end >= time - tolerance && $0.start <= time + tolerance }
            .map(\.text)
            .joined(separator: " ")
    }
}
