import Testing
@testable import EvalCore

@Suite struct ScorerTests {
    let terms = [
        TermSpec(name: "Blinded", kind: .card),
        TermSpec(name: "Fireball", kind: .card),
        TermSpec(name: "Eldritch Blast", kind: .card),
        TermSpec(name: "Shield", kind: .card),
        TermSpec(name: "Light", kind: .chip),
        TermSpec(name: "Help", kind: .chip),
        TermSpec(name: "Dash", kind: .chip),
        TermSpec(name: "Rules Lawyer", kind: .wake),
    ]

    let segments = [
        TranscriptSegment(start: 0, end: 5, text: "The goblin is blinded."),
        TranscriptSegment(start: 5, end: 9, text: "Rules, lawyer, look up the light spell."),
        TranscriptSegment(start: 180, end: 186, text: "I cast Eldridge blast."),
        TranscriptSegment(start: 300, end: 305, text: "I cast fireball."),
        TranscriptSegment(start: 400, end: 404, text: "I help him and dash."),
        TranscriptSegment(start: 450, end: 452, text: "Hold up your shield."),
        TranscriptSegment(start: 900, end: 903, text: "Another fireball, outside the window."),
    ]

    let labels = Labels(windowStart: 0, windowEnd: 600, mentions: [
        LabeledMention(time: 3, term: "Blinded"),
        LabeledMention(time: 6, term: "Rules Lawyer"),
        LabeledMention(time: 183, term: "Eldritch Blast"),
        LabeledMention(time: 302, term: "Fireball"),
        LabeledMention(time: 401, term: "Help"),
    ])

    func report() -> ScoreReport {
        let detections = NaiveMatcher(terms: terms).detections(in: segments)
        return Scorer.score(segments: segments, detections: detections, labels: labels, terms: terms)
    }

    @Test func countsCardRecallAndMisses() {
        let r = report()
        #expect(r.cardMentions == 3)
        #expect(r.cardHits == 2)
        #expect(r.cardRecall == 2.0 / 3.0)
        #expect(r.misses == [Miss(mention: LabeledMention(time: 183, term: "Eldritch Blast"), kind: .card, nearbyText: "I cast Eldridge blast.")])
    }

    @Test func countsPrecisionAndFalseAlarmsInsideWindowOnly() {
        let r = report()
        #expect(r.cardDetections == 3)
        #expect(r.cardTruePositives == 2)
        #expect(r.falseAlarms.map(\.term) == ["Shield"])
    }

    @Test func countsChipDetectionsWithoutScoringChipMentions() {
        #expect(report().chipDetections == 3)
    }

    @Test func scoresWakePhrase() {
        let r = report()
        #expect(r.wakeMentions == 1)
        #expect(r.wakeHits == 1)
        #expect(r.wakeRecall == 1.0)
    }

    @Test func failsWhenCardRecallBelowEightyPercent() {
        #expect(report().passes == false)
    }

    @Test func passesWhenBothBarsAreMet() {
        let passing = Labels(windowStart: 0, windowEnd: 600, mentions: [
            LabeledMention(time: 3, term: "Blinded"),
            LabeledMention(time: 6, term: "Rules Lawyer"),
            LabeledMention(time: 302, term: "Fireball"),
        ])
        let detections = NaiveMatcher(terms: terms).detections(in: segments)
        #expect(Scorer.score(segments: segments, detections: detections, labels: passing, terms: terms).passes)
    }

    @Test func mentionOutsideToleranceIsMissed() {
        let late = Labels(windowStart: 0, windowEnd: 600, mentions: [LabeledMention(time: 320, term: "Fireball")])
        let detections = NaiveMatcher(terms: terms).detections(in: segments)
        #expect(Scorer.score(segments: segments, detections: detections, labels: late, terms: terms).cardHits == 0)
    }

    @Test func reportsLabeledTermsMissingFromTermList() {
        let bad = Labels(windowStart: 0, windowEnd: 60, mentions: [
            LabeledMention(time: 1, term: "Toll the Dead"),
            LabeledMention(time: 2, term: "Fireball"),
            LabeledMention(time: 3, term: "Toll the Dead"),
        ])
        #expect(Scorer.unknownTerms(labels: bad, terms: terms) == ["Toll the Dead"])
    }

    // MARK: thresholds, boundaries, and validation

    func hitsAndMisses(term: String, spoken: String, hits: Int, of total: Int) -> (segments: [TranscriptSegment], labels: Labels) {
        let times = (0..<total).map { Double($0) * 100 }
        let segments = times.prefix(hits).map { TranscriptSegment(start: $0, end: $0 + 2, text: spoken) }
        let labels = Labels(windowStart: 0, windowEnd: Double(total) * 100, mentions: times.map { LabeledMention(time: $0 + 1, term: term) })
        return (Array(segments), labels)
    }

    func scoreTerm(_ term: String, spoken: String, hits: Int, of total: Int, plus other: (segments: [TranscriptSegment], labels: Labels)? = nil) -> ScoreReport {
        var (segments, labels) = hitsAndMisses(term: term, spoken: spoken, hits: hits, of: total)
        if let other {
            segments += other.segments
            labels = Labels(windowStart: 0, windowEnd: max(labels.windowEnd, other.labels.windowEnd), mentions: labels.mentions + other.labels.mentions)
        }
        let detections = NaiveMatcher(terms: terms).detections(in: segments)
        return Scorer.score(segments: segments, detections: detections, labels: labels, terms: terms)
    }

    @Test func passesAtExactlyEightyPercentCardRecallAndNinetyPercentWakeRecall() {
        let wake = hitsAndMisses(term: "Rules Lawyer", spoken: "rules lawyer", hits: 9, of: 10)
        let report = scoreTerm("Fireball", spoken: "fireball", hits: 4, of: 5, plus: wake)

        #expect(report.cardRecall == 0.8)
        #expect(report.wakeRecall == 0.9)
        #expect(report.passes)
    }

    @Test func failsJustBelowEitherThreshold() {
        let wakeOk = hitsAndMisses(term: "Rules Lawyer", spoken: "rules lawyer", hits: 9, of: 10)
        let wakeLow = hitsAndMisses(term: "Rules Lawyer", spoken: "rules lawyer", hits: 8, of: 10)

        #expect(scoreTerm("Fireball", spoken: "fireball", hits: 3, of: 5, plus: wakeOk).passes == false)
        #expect(scoreTerm("Fireball", spoken: "fireball", hits: 4, of: 5, plus: wakeLow).passes == false)
    }

    @Test func failsWhenNothingWasLabeled() {
        let empty = Labels(windowStart: 0, windowEnd: 600, mentions: [])
        let detections = NaiveMatcher(terms: terms).detections(in: segments)

        let report = Scorer.score(segments: segments, detections: detections, labels: empty, terms: terms)

        #expect(report.cardRecall == nil)
        #expect(report.passes == false)
    }

    @Test func toleranceBoundaryIsInclusive() {
        let detection = [TranscriptSegment(start: 100, end: 102, text: "fireball")]
        func hits(at time: Double) -> Int {
            let labels = Labels(windowStart: 0, windowEnd: 600, mentions: [LabeledMention(time: time, term: "Fireball")])
            let found = NaiveMatcher(terms: terms).detections(in: detection)
            return Scorer.score(segments: detection, detections: found, labels: labels, terms: terms).cardHits
        }

        #expect(hits(at: 90) == 1)
        #expect(hits(at: 112) == 1)
        #expect(hits(at: 89.9) == 0)
        #expect(hits(at: 112.1) == 0)
    }

    @Test func reportsMentionsOutsideTheWindow() {
        let labels = Labels(windowStart: 100, windowEnd: 200, mentions: [
            LabeledMention(time: 50, term: "Fireball"),
            LabeledMention(time: 150, term: "Fireball"),
            LabeledMention(time: 250, term: "Fireball"),
            LabeledMention(time: 50, term: "Shield"),
        ])

        let outside = Scorer.mentionsOutsideWindow(labels: labels)

        #expect(outside == [
            LabeledMention(time: 50, term: "Fireball"),
            LabeledMention(time: 250, term: "Fireball"),
            LabeledMention(time: 50, term: "Shield"),
        ])
    }

    @Test func reportsDuplicateTermNamesAfterNormalizing() {
        let duplicated = terms + [TermSpec(name: "FIREBALL", kind: .chip)]

        #expect(Scorer.duplicateTerms(in: duplicated) == ["FIREBALL"])
        #expect(Scorer.duplicateTerms(in: terms) == [])
    }
}
