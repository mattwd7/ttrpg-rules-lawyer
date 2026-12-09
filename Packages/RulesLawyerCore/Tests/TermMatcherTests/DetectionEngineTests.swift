import Foundation
import Testing
import RulesContent
@testable import TermMatcher

@Suite struct DetectionEngineTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 0)
    func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    func process(_ text: String, muted: Set<TermKey> = [], commandsEnabled: Bool = true) -> ProcessedSegment {
        var engine = DetectionEngine(index: Fixtures.index, muted: muted, commandsEnabled: commandsEnabled)
        return engine.process(text, at: t0)
    }

    func detect(_ text: String, muted: Set<TermKey> = [], commandsEnabled: Bool = true) -> [Detection] {
        process(text, muted: muted, commandsEnabled: commandsEnabled).detections
    }

    func highlights(_ segment: ProcessedSegment) -> [String] {
        segment.highlights.map { "\($0.kind):\(segment.text[$0.range])" }
    }

    func highlights(_ text: String, muted: Set<TermKey> = []) -> [String] {
        highlights(process(text, muted: muted))
    }

    @Test func ambientConditionFromDerivative() {
        #expect(detect("She's blinded.") == [.heard(keys: [Fixtures.blinded], displaySize: .card)])
    }

    @Test func ambientLongestSpellOnly() {
        #expect(detect("I cast mass cure wounds on everyone") == [.heard(keys: [Fixtures.massCureWounds], displaySize: .card)])
    }

    @Test func ambientSharedWordIsOneChip() {
        #expect(detect("the room fills with light") == [.heard(keys: [Fixtures.lightSpell, Fixtures.lightProperty], displaySize: .chip)])
    }

    @Test func ambientCatchesMishearingInSpokenOrder() {
        #expect(detect("Then I cast fireball, an Eldridge blast.") == [
            .heard(keys: [Fixtures.fireball], displaySize: .card),
            .heard(keys: [Fixtures.eldritchBlast], displaySize: .card),
        ])
    }

    @Test func mutedTermsLeaveAmbientButNotCommands() {
        #expect(detect("I help him up", muted: [Fixtures.help]) == [])
        #expect(detect("the room fills with light", muted: [Fixtures.lightSpell]) == [.heard(keys: [Fixtures.lightProperty], displaySize: .chip)])
        #expect(detect("Rules lawyer, help action", muted: [Fixtures.help]) == [.asked(keys: [Fixtures.help])])
    }

    @Test func commandNarrowsByCategory() {
        #expect(detect("Rules, lawyer, look up the light spell.") == [.asked(keys: [Fixtures.lightSpell])])
    }

    @Test func commandFallsBackWhenNameEndsInCategoryWord() {
        #expect(detect("Rules lawyer, spiritual weapon") == [.asked(keys: [Fixtures.spiritualWeapon])])
    }

    @Test func commandStripsQuestionWords() {
        #expect(detect("Rules lawyer, what does stunned do?") == [.asked(keys: [Fixtures.stunned])])
    }

    @Test func ambientBeforeCommandComesFirst() {
        #expect(detect("The goblin is stunned. Rules lawyer, stunned.") == [
            .heard(keys: [Fixtures.stunned], displaySize: .card),
            .asked(keys: [Fixtures.stunned]),
        ])
    }

    @Test func unknownCommandIsNotFound() {
        #expect(detect("Rules lawyer, look up toll the dead") == [.notFound(query: "toll the dead")])
    }

    @Test func casualMentionDoesNothing() {
        var engine = DetectionEngine(index: Fixtures.index)
        #expect(engine.process("Don't be such a rules lawyer.", at: at(0)).detections == [])
        #expect(engine.process("Fireball!", at: at(1)).detections == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func bareWakeWaitsForFollowUpWithinWindow() {
        var engine = DetectionEngine(index: Fixtures.index)
        #expect(engine.process("Rules lawyer.", at: at(0)).detections == [])
        #expect(engine.process("Toll the dead.", at: at(2)).detections == [.notFound(query: "toll the dead")])
    }

    @Test func fillerOnlyFollowUpIsIgnored() {
        var engine = DetectionEngine(index: Fixtures.index)
        _ = engine.process("Rules lawyer.", at: at(0))
        let segment = engine.process("Please.", at: at(1))
        #expect(segment.detections == [])
        #expect(segment.highlights.isEmpty)
    }

    @Test func hesitationFollowUpIsIgnored() {
        var engine = DetectionEngine(index: Fixtures.index)
        _ = engine.process("Rules lawyer.", at: at(0))
        let segment = engine.process("Um.", at: at(1))
        #expect(segment.detections == [])
        #expect(segment.highlights.isEmpty)
    }

    @Test func fillerPlusTermFollowUpIsStillARequest() {
        var engine = DetectionEngine(index: Fixtures.index)
        _ = engine.process("Rules lawyer.", at: at(0))
        #expect(engine.process("Please, fireball.", at: at(1)).detections == [.asked(keys: [Fixtures.fireball])])
    }

    @Test func fillerOnlyFollowUpClearsPendingState() {
        var engine = DetectionEngine(index: Fixtures.index)
        _ = engine.process("Rules lawyer.", at: at(0))
        _ = engine.process("Please.", at: at(1))
        #expect(engine.process("Fireball!", at: at(2)).detections == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func followUpExpiresAfterWindow() {
        var engine = DetectionEngine(index: Fixtures.index)
        #expect(engine.process("Rules lawyer.", at: at(0)).detections == [])
        #expect(engine.process("Fireball.", at: at(10)).detections == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func disabledCommandsTreatEverythingAsAmbient() {
        #expect(detect("Rules lawyer, fireball", commandsEnabled: false) == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func highlightsAmbientMatchesInOriginalText() {
        #expect(highlights("Then I cast Fireball, an Eldridge blast.") == ["card:Fireball", "card:Eldridge blast"])
        #expect(highlights("I help him up") == ["chip:help"])
        #expect(highlights("I cast vein on the rug.") == [])
    }

    @Test func mutedMatchesAreNotHighlighted() {
        #expect(highlights("I help him up", muted: [Fixtures.help]) == [])
    }

    @Test func highlightsWakePhraseAndAskedNameOnly() {
        #expect(highlights("Rules, lawyer, look up the light spell.") == ["wake:Rules, lawyer", "asked:light"])
        #expect(highlights("Rules lawyer, spiritual weapon") == ["wake:Rules lawyer", "asked:spiritual weapon"])
        #expect(highlights("The goblin is stunned. Rules lawyer, stunned.") == ["card:stunned", "wake:Rules lawyer", "asked:stunned"])
        #expect(highlights("Rules lawyer, look up toll the dead") == ["wake:Rules lawyer"])
    }

    @Test func casualWakeMentionIsNotHighlighted() {
        #expect(highlights("Don't be such a rules lawyer.") == [])
    }

    @Test func followUpHighlightsLandInEachSegment() {
        var engine = DetectionEngine(index: Fixtures.index)
        #expect(highlights(engine.process("Rules lawyer.", at: at(0))) == ["wake:Rules lawyer"])
        #expect(highlights(engine.process("The fireball spell.", at: at(2))) == ["asked:fireball"])
    }

    @Test func highlightKeysMatchTheDetection() {
        let segment = process("the room fills with light")
        #expect(segment.highlights.map(\.keys) == [[Fixtures.lightSpell, Fixtures.lightProperty]])
    }
}
