import Testing
@testable import EvalCore

@Suite struct ReportFormatterTests {
    @Test func formatsMetricsMissesAndFalseAlarms() {
        let report = ScoreReport(
            cardMentions: 4, cardHits: 3,
            cardDetections: 4, cardTruePositives: 3,
            chipDetections: 7,
            wakeMentions: 2, wakeHits: 2,
            misses: [Miss(mention: LabeledMention(time: 192, term: "Eldritch Blast"), kind: .card, nearbyText: "I cast Eldridge blast")],
            falseAlarms: [TermDetection(term: "Shield", kind: .card, start: 340, end: 344, segmentText: "hold up your shield")]
        )

        let text = ReportFormatter.format(report, labels: Labels(windowStart: 0, windowEnd: 900, mentions: []))

        #expect(text == """
        Phase 0 results (window 0:00–15:00)
        Card terms caught: 3/4 (75%)  [target ≥ 80%]
        Card precision: 3/4 (75%)
        Chip detections: 7
        Wake phrase recognized: 2/2 (100%)  [target ≥ 90%]
        Result: FAIL
        Missed mentions:
          [3:12] Eldritch Blast (card): "I cast Eldridge blast"
        False alarms:
          [5:40] Shield: "hold up your shield"
        """)
    }

    @Test func showsNotApplicableWhenNothingWasLabeled() {
        let empty = ScoreReport(cardMentions: 0, cardHits: 0, cardDetections: 0, cardTruePositives: 0, chipDetections: 0, wakeMentions: 0, wakeHits: 0, misses: [], falseAlarms: [])

        let text = ReportFormatter.format(empty, labels: Labels(windowStart: 60, windowEnd: 125, mentions: []))

        #expect(text.contains("Card terms caught: 0/0 (n/a)"))
        #expect(text.contains("(window 1:00–2:05)"))
        #expect(text.contains("Result: FAIL"))
    }

    @Test func printsPassWhenBothTargetsAreMet() {
        let report = ScoreReport(cardMentions: 5, cardHits: 4, cardDetections: 4, cardTruePositives: 4, chipDetections: 0, wakeMentions: 10, wakeHits: 9, misses: [], falseAlarms: [])

        let text = ReportFormatter.format(report, labels: Labels(windowStart: 0, windowEnd: 60, mentions: []))

        #expect(text.contains("Result: PASS"))
    }

    @Test func printsTheTargetsTheScorerUses() {
        let report = ScoreReport(cardMentions: 1, cardHits: 1, cardDetections: 1, cardTruePositives: 1, chipDetections: 0, wakeMentions: 1, wakeHits: 1, misses: [], falseAlarms: [])

        let text = ReportFormatter.format(report, labels: Labels(windowStart: 0, windowEnd: 60, mentions: []))

        #expect(text.contains("[target ≥ \(Int(Scorer.cardRecallTarget * 100))%]"))
        #expect(text.contains("[target ≥ \(Int(Scorer.wakeRecallTarget * 100))%]"))
    }
}
