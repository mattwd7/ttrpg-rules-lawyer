import Foundation
import Testing
import RulesContent
@testable import TermMatcher

@Suite struct DetectionPreviewTests {
    static let shield = TermKey(category: .spell, name: "Shield")
    static let shieldOfFaith = TermKey(category: .spell, name: "Shield of Faith")

    static let index = PhraseIndex(terms: [
        Fixtures.term("Fireball", .spell, .card),
        Fixtures.term("Stunned", .condition, .card),
        Fixtures.term("Light", .spell, .chip),
        Fixtures.term("Light", .weaponProperty, .chip),
        Fixtures.term("Shield", .spell, .chip),
        Fixtures.term("Shield of Faith", .spell, .card),
    ])

    func engine(muted: Set<TermKey> = []) -> DetectionEngine {
        DetectionEngine(index: Self.index, muted: muted)
    }

    func preview(_ text: String, settled: Int, muted: Set<TermKey> = []) -> [Detection] {
        engine(muted: muted).preview(text, settledTokens: settled).detections
    }

    @Test func onlySettledWordsAreMatched() {
        #expect(preview("I cast fireball at them", settled: 2) == [])
        #expect(preview("I cast fireball at them", settled: 3) == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func aMatchWaitsWhileALongerTermCouldStillForm() {
        #expect(preview("I cast shield of faith", settled: 3) == [])
        #expect(preview("I cast shield of faith", settled: 4) == [])
        #expect(preview("I cast shield of faith", settled: 5) == [.heard(keys: [Self.shieldOfFaith], displaySize: .card)])
        #expect(preview("I cast shield and run", settled: 4) == [.heard(keys: [Self.shield], displaySize: .chip)])
    }

    @Test func fullySettledTextMatchesEverything() {
        #expect(preview("I cast shield", settled: 3) == [.heard(keys: [Self.shield], displaySize: .chip)])
    }

    @Test func aVoiceCommandWaitsForAWordAfterTheName() {
        let text = "Rules lawyer, look up the light spell and"
        #expect(preview(text, settled: 6) == [])
        #expect(preview(text, settled: 7) == [.asked(keys: [Fixtures.lightSpell])])
    }

    @Test func aFinishedVoiceCommandResolves() {
        #expect(preview("Rules lawyer, what does stunned do?", settled: 6) == [.asked(keys: [Fixtures.stunned])])
        #expect(preview("Rules lawyer, stunned", settled: 3) == [.asked(keys: [Fixtures.stunned])])
    }

    @Test func couldNotFindWaitsForFinalizedText() {
        #expect(preview("Rules lawyer, look up toll the dead", settled: 8) == [])
    }

    @Test func mutedTermsStaySilent() {
        #expect(preview("I cast fireball", settled: 3, muted: [Fixtures.fireball]) == [])
    }

    @Test func highlightsCoverOnlyWhatMatched() {
        let segment = engine().preview("Rules lawyer, what does stunned do? Fireball", settledTokens: 6)
        #expect(segment.highlights.map { "\($0.kind):\(segment.text[$0.range])" } == ["wake:Rules lawyer", "asked:stunned"])
    }

    @Test func previewLeavesTheFollowUpStateAlone() {
        var engine = engine()
        _ = engine.preview("Rules lawyer.", settledTokens: 2)
        #expect(engine.process("Fireball.", at: Date()).detections == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func aFollowUpRequestWaitsForFinalizedText() {
        var engine = engine()
        _ = engine.process("Rules lawyer.", at: Date())
        #expect(engine.preview("Fireball", settledTokens: 1).detections == [])
    }

    @Test func couldExtendLooksForLongerPhrases() {
        let tokens = Normalizer.tokens("I cast shield of")
        #expect(Self.index.couldExtend(2..<3, in: Array(tokens.prefix(3))))
        #expect(Self.index.couldExtend(2..<3, in: tokens))
        #expect(Self.index.couldExtend(2..<3, in: Normalizer.tokens("I cast shield and")) == false)
        #expect(Self.index.couldExtend(2..<3, in: Normalizer.tokens("I cast fireball")) == false)
    }
}
