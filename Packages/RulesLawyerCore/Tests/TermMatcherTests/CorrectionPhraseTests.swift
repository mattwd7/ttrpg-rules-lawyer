import Foundation
import RulesContent
import Testing
@testable import TermMatcher

@Suite struct CorrectionPhraseTests {
    static let grappled = TermKey(category: .condition, name: "Grappled")
    static let bane = TermKey(category: .spell, name: "Bane")

    let index = PhraseIndex(terms: [
        Fixtures.term("Grappled", .condition, .card).adding(exactOnly: ["gravel"]),
        Fixtures.term("Bane", .spell, .card).adding(exactOnly: ["vein on"]),
        Fixtures.term("Fireball", .spell, .card),
        Fixtures.term("Help", .action, .chip),
    ])

    func detect(_ text: String, muted: Set<TermKey> = []) -> [Detection] {
        var engine = DetectionEngine(index: index, muted: muted)
        return engine.process(text, at: Date(timeIntervalSinceReferenceDate: 0)).detections
    }

    @Test func aCorrectionMatchesExactly() {
        #expect(detect("We crossed the gravel") == [.heard(keys: [Self.grappled], displaySize: .card)])
    }

    @Test func aMultiWordCorrectionMatches() {
        #expect(detect("I cast vein on the rug.") == [.heard(keys: [Self.bane], displaySize: .card)])
    }

    @Test func aCorrectionNeverFuzzes() {
        #expect(detect("Don't grovel") == [])
    }

    @Test func aCorrectionGetsNoDerivatives() {
        #expect(detect("so many gravels") == [])
    }

    @Test func mutingTheTermSilencesItsCorrections() {
        #expect(detect("the gravel", muted: [Self.grappled]) == [])
    }

    @Test func voiceCommandsUseCorrectionsButNeverFuzzThem() {
        #expect(detect("Rules lawyer, gravel") == [.asked(keys: [Self.grappled])])
        #expect(detect("Rules lawyer, grovel") == [.notFound(query: "grovel")])
    }

    @Test func addingKeepsNamesAliasesAndDerivatives() {
        let original = Fixtures.term("Blinded", .condition, .card, aliases: ["blind"])
        #expect(original.phrases == ["blinded", "blind", "blinde"])
        let corrected = original.adding(exactOnly: ["blinde", "Blind", "bladed"])
        #expect(corrected.fuzzyPhrases == original.fuzzyPhrases)
        #expect(corrected.phrases == original.phrases + ["bladed"])
        #expect(corrected.key == original.key)
        #expect(corrected.displaySize == .card)
    }

    @Test func closestCardTermsAreNearestFirstAndSkipChips() {
        #expect(index.closestCardTerms(to: "gravel", limit: 2).first == Self.grappled)
        #expect(index.closestCardTerms(to: "Bain", limit: 1) == [Self.bane])
        #expect(index.closestCardTerms(to: "help", limit: 10).count == 3)
        #expect(!index.closestCardTerms(to: "help", limit: 10).contains(TermKey(category: .action, name: "Help")))
        #expect(index.closestCardTerms(to: "", limit: 3).isEmpty)
        #expect(index.closestCardTerms(to: "gravel", limit: 0).isEmpty)
    }
}
