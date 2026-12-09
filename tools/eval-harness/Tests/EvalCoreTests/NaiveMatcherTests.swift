import Testing
@testable import EvalCore

@Suite struct NaiveMatcherTests {
    let terms = [
        TermSpec(name: "Cure Wounds", kind: .card),
        TermSpec(name: "Mass Cure Wounds", kind: .card),
        TermSpec(name: "Blinded", kind: .card, aliases: ["blind"]),
        TermSpec(name: "Light", kind: .chip),
        TermSpec(name: "Rules Lawyer", kind: .wake, aliases: ["rule lawyer"]),
    ]

    func names(_ text: String) -> [String] {
        NaiveMatcher(terms: terms)
            .detections(in: [TranscriptSegment(start: 0, end: 5, text: text)])
            .map(\.term)
    }

    @Test func longerPhraseClaimsWordsFirst() {
        #expect(names("I cast mass cure wounds, then cure wounds") == ["Mass Cure Wounds", "Cure Wounds"])
    }

    @Test func aliasReportsCanonicalName() {
        #expect(names("he's blind now") == ["Blinded"])
    }

    @Test func matchesAcrossTranscriberPunctuation() {
        #expect(names("Rules, lawyer, look up the light spell.") == ["Rules Lawyer", "Light"])
    }

    @Test func requiresWholeWords() {
        #expect(names("a highlight reel") == [])
    }

    @Test func carriesSegmentTimingAndText() {
        let detections = NaiveMatcher(terms: terms).detections(in: [
            TranscriptSegment(start: 12, end: 15.5, text: "She's blinded."),
        ])
        #expect(detections == [TermDetection(term: "Blinded", kind: .card, start: 12, end: 15.5, segmentText: "She's blinded.")])
    }
}
