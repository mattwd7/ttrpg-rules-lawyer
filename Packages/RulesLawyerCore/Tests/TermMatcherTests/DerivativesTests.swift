import Testing
import RulesContent
@testable import TermMatcher

@Suite struct DerivativesTests {
    @Test func addsVerbFormsToPlainWords() {
        #expect(Derivatives.forms(of: "Rage") == ["rages", "raged", "raging"])
        #expect(Derivatives.forms(of: "Dash") == ["dashes", "dashed", "dashing"])
    }

    @Test func addsBaseFormsToPastTenseNames() {
        #expect(Derivatives.forms(of: "Blinded").contains("blind"))
        #expect(Derivatives.forms(of: "Petrified") == ["petrify"])
        #expect(Derivatives.forms(of: "Stunned").contains("stun"))
    }

    @Test func skipsMultiWordShortAndNonLetterNames() {
        #expect(Derivatives.forms(of: "Cure Wounds") == [])
        #expect(Derivatives.forms(of: "Hp") == [])
        #expect(Derivatives.forms(of: "1d8") == [])
    }

    @Test func matchableTermCombinesNameAliasesAndDerivatives() {
        let entry = Entry(id: "blinded", name: "Blinded", category: .condition, body: "Text.", aliases: ["Blind", "can't see"])
        let term = MatchableTerm.from(entry, displaySize: .card)

        #expect(term.key == TermKey(category: .condition, name: "Blinded"))
        #expect(term.displaySize == .card)
        #expect(term.phrases.prefix(3) == ["blinded", "blind", "cant see"])
        #expect(Set(term.phrases).count == term.phrases.count)
    }
}
