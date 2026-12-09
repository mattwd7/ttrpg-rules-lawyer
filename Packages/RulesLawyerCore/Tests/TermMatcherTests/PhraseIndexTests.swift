import Testing
import RulesContent
@testable import TermMatcher

@Suite struct PhraseIndexTests {
    func match(_ text: String, _ scope: FuzzyScope = .cardsOnly) -> [PhraseMatch] {
        Fixtures.index.matches(in: Normalizer.tokens(text), fuzzy: scope)
    }

    @Test func longestExactPhraseWins() {
        #expect(match("I cast mass cure wounds") == [
            PhraseMatch(keys: [Fixtures.massCureWounds], tokenRange: 2..<5, isFuzzy: false),
        ])
    }

    @Test func sharedPhraseReturnsEveryKey() {
        #expect(match("the room fills with light").map(\.keys) == [[Fixtures.lightSpell, Fixtures.lightProperty]])
    }

    @Test func aliasesAndDerivativesMatch() {
        #expect(match("he's blind").map(\.keys) == [[Fixtures.blinded]])
        #expect(match("you're stunned").map(\.keys) == [[Fixtures.stunned]])
    }

    @Test func fuzzyCatchesMishearingOfCardTerm() {
        #expect(match("then I cast fireball, an Eldridge blast") == [
            PhraseMatch(keys: [Fixtures.fireball], tokenRange: 3..<4, isFuzzy: false),
            PhraseMatch(keys: [Fixtures.eldritchBlast], tokenRange: 5..<7, isFuzzy: true),
        ])
    }

    @Test func noFuzzyScopeSkipsMishearings() {
        #expect(match("an Eldridge blast", .none) == [])
    }

    @Test func cardsOnlyScopeNeverFuzzesChipTerms() {
        #expect(match("I serch the room", .cardsOnly) == [])
        #expect(match("I serch the room", .all).map(\.keys) == [[Fixtures.search]])
    }

    @Test func returnsMatchesInSpokenOrder() {
        #expect(match("blinded and stunned").map(\.keys) == [[Fixtures.blinded], [Fixtures.stunned]])
    }

    @Test func derivativesAreExactOnlyNotFuzzyTargets() {
        let index = PhraseIndex(terms: [
            Fixtures.term("Charmed", .condition, .card),
            Fixtures.term("Blinded", .condition, .card),
        ])
        func run(_ text: String) -> [PhraseMatch] { index.matches(in: Normalizer.tokens(text), fuzzy: .all) }

        #expect(run("I charge the orc") == [])
        #expect(run("the blonde elf") == [])
        #expect(run("he is charmed").map(\.keys) == [[TermKey(category: .condition, name: "Charmed")]])
        #expect(run("he is charmed").map(\.isFuzzy) == [false])
        #expect(run("she was blinded").map(\.isFuzzy) == [false])
    }

    @Test func mishearingOfRealNameStillFuzzyMatches() {
        let index = PhraseIndex(terms: [Fixtures.term("Charmed", .condition, .card)])
        #expect(index.matches(in: Normalizer.tokens("he is charmd"), fuzzy: .cardsOnly).map(\.isFuzzy) == [true])
    }

    @Test func shorterExactPhraseDoesNotHideLongerOneAtSameStart() {
        let index = PhraseIndex(terms: [
            MatchableTerm(key: TermKey(category: .rule, name: "Alpha"), displaySize: .chip, phrases: ["alpha"]),
            MatchableTerm(key: TermKey(category: .rule, name: "Alpha Beta"), displaySize: .chip, phrases: ["alpha beta"]),
            MatchableTerm(key: TermKey(category: .rule, name: "Beta Gamma Delta"), displaySize: .chip, phrases: ["beta gamma delta"]),
        ])
        let result = index.matches(in: Normalizer.tokens("alpha beta gamma delta"), fuzzy: .none)

        #expect(result == [
            PhraseMatch(keys: [TermKey(category: .rule, name: "Alpha")], tokenRange: 0..<1, isFuzzy: false),
            PhraseMatch(keys: [TermKey(category: .rule, name: "Beta Gamma Delta")], tokenRange: 1..<4, isFuzzy: false),
        ])
    }
}
