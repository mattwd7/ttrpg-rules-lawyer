import Foundation
import RulesContent
import TermMatcher
import Testing
@testable import LiveSession

@Suite struct CorrectionCheckTests {
    let library = Fixtures.library
    let everyday = EverydayWords.english

    func check(_ text: String, for term: TermKey = Fixtures.stunned) -> CorrectionCheck {
        CorrectionCheck(text: text, term: term, library: library, everyday: everyday)
    }

    @Test func correctionsJoinTheIndexOnlyForTermsInTheLibrary() {
        let missing = TermKey(category: .condition, name: "Grappled")
        let corrections = [
            Correction(phrase: "stun dead", term: Fixtures.stunned, createdAt: Fixtures.start),
            Correction(phrase: "gravel", term: missing, createdAt: Fixtures.start),
        ]
        let library = ContentLibrary(packs: [Fixtures.pack], corrections: corrections)
        #expect(library.index.matches(in: ["stun", "dead"], fuzzy: .none).map(\.keys) == [[Fixtures.stunned]])
        #expect(library.index.matches(in: ["gravel"], fuzzy: .none).isEmpty)
        #expect(library.corrections == corrections)
        #expect(library.isActive(corrections[0]))
        #expect(!library.isActive(corrections[1]))
    }

    @Test func aRareWordSavesWithoutWarnings() {
        let result = check("Tol the dead")
        #expect(result.phrase == "tol the dead")
        #expect(result.canSave)
        #expect(result.warnings.isEmpty)
    }

    @Test func everyWordCommonWarns() {
        #expect(check("fire").warnings == [.commonWords])
        #expect(check("hold on").warnings == [.commonWords])
        #expect(check("the main").warnings == [.commonWords])
        #expect(check("fire").canSave)
    }

    @Test func wordsThatComeUpRarelyDontWarn() {
        #expect(check("gravel").warnings.isEmpty)
        #expect(check("vein on").warnings.isEmpty)
        #expect(check("Bain").warnings.isEmpty)
    }

    @Test func aPhraseThatMatchesAnotherTermWarns() {
        let result = check("light")
        #expect(result.warnings == [.commonWords, .alreadyMatches([Fixtures.lightSpell])])
        #expect(result.message(for: .alreadyMatches([Fixtures.lightSpell]), library: library) == "“light” already matches Light (spell). Both will show.")
    }

    @Test func aPhraseThatAlreadyFindsTheTermIsBlocked() {
        let result = check("Eldridge blast", for: Fixtures.eldritchBlast)
        #expect(result.block == .alreadyFinds)
        #expect(!result.canSave)
        #expect(result.warnings.isEmpty)
        #expect(result.blockMessage(library: library) == "“eldridge blast” already finds Eldritch Blast (spell).")
    }

    @Test func theWakePhraseAndItsMishearingsAreBlocked() {
        #expect(check("rules lawyer gravel").block == .wakePhrase)
        #expect(check("Rule slayer").block == .wakePhrase)
        #expect(CorrectionCheck.phraseBlock("the rules liar") == .wakePhrase)
        #expect(CorrectionCheck.phraseBlock("gravel") == nil)
    }

    @Test func punctuationAloneIsBlocked() {
        #expect(check(" ,. ").block == .empty)
        #expect(CorrectionCheck.phraseBlock("—") == .empty)
    }

    @Test func messagesReadNaturally() {
        #expect(check("fire").message(for: .commonWords, library: library) == "“fire” is a common word. Expect false alarms when it's said for other reasons.")
        #expect(check("hold on").message(for: .commonWords, library: library) == "“hold on” is made of common words. Expect false alarms when it's said for other reasons.")
        #expect(check(" ").blockMessage(library: library) == "Select at least one word.")
        #expect(check("gravel").blockMessage(library: library) == nil)
        #expect(library.label(for: Fixtures.stunned) == "Stunned (condition)")
        let missing = TermKey(category: .condition, name: "Grappled")
        #expect(library.label(for: missing) == "grappled (condition)")
    }
}
