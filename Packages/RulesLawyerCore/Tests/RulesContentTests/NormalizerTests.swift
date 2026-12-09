import Testing
@testable import RulesContent

@Suite struct NormalizerTests {
    @Test func lowercasesAndStripsPunctuation() {
        #expect(Normalizer.normalize("Rules, Lawyer! Look up the LIGHT spell.") == "rules lawyer look up the light spell")
    }

    @Test func dropsStraightAndCurlyApostrophes() {
        #expect(Normalizer.normalize("Melf's Acid Arrow") == "melfs acid arrow")
        #expect(Normalizer.normalize("Tasha\u{2019}s Hideous Laughter") == "tashas hideous laughter")
    }

    @Test func turnsHyphensIntoSpacesAndFoldsDiacritics() {
        #expect(Normalizer.normalize("  Énervation   half-orc ") == "enervation half orc")
    }

    @Test func tokensSplitsNormalizedWords() {
        #expect(Normalizer.tokens("Cure-Wounds, 1d8") == ["cure", "wounds", "1d8"])
    }

    @Test func tokenizeKeepsRangesInTheOriginalText() {
        let text = "Rules, Lawyer! Melf's Tasha\u{2019}s Énervation"
        let tokens = Normalizer.tokenize(text)

        #expect(tokens.map(\.text) == ["rules", "lawyer", "melfs", "tashas", "enervation"])
        #expect(tokens.map { String(text[$0.range]) } == ["Rules", "Lawyer", "Melf's", "Tasha\u{2019}s", "Énervation"])
    }
}
