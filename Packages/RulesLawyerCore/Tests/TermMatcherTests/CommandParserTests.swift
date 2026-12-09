import Testing
import RulesContent
@testable import TermMatcher

@Suite struct CommandParserTests {
    let parser = CommandParser()

    func wake(_ text: String) -> Range<Int>? { parser.findWake(in: Normalizer.tokens(text)) }
    func parse(_ text: String) -> CommandRequest { parser.parseRequest(Normalizer.tokens(text)) }

    @Test func findsWakePhraseAndCommonMishearings() {
        #expect(wake("Rules, lawyer, look up the light spell.") == 0..<2)
        #expect(wake("rule slayer stunned") == 0..<2)
        #expect(wake("she's such a rules lawyer") == 3..<5)
        #expect(wake("rules are rules") == nil)
    }

    @Test func stripsFillersAndCategoryWord() {
        #expect(parse("look up the light spell") == CommandRequest(tokens: ["light"], category: .spell, fullTokens: ["light", "spell"], offset: 3, fullOffset: 3))
        #expect(parse("what does stunned do") == CommandRequest(tokens: ["stunned"], category: nil, fullTokens: ["stunned"], offset: 2, fullOffset: 2))
    }

    @Test func leadingCategoryWordShiftsOffset() {
        #expect(parse("the condition stunned") == CommandRequest(tokens: ["stunned"], category: .condition, fullTokens: ["condition", "stunned"], offset: 2, fullOffset: 1))
    }

    @Test func keepsFullTokensWhenNameEndsInCategoryWord() {
        #expect(parse("spiritual weapon") == CommandRequest(tokens: ["spiritual"], category: .weapon, fullTokens: ["spiritual", "weapon"], offset: 0, fullOffset: 0))
    }

    @Test func removesTwoWordCategoryPhrases() {
        #expect(parse("the light weapon property").tokens == ["light"])
        #expect(parse("the light weapon property").category == .weaponProperty)
        #expect(parse("bag of holding magic item").tokens == ["bag", "of", "holding"])
    }

    @Test func emptyAfterStrippingIsEmpty() {
        #expect(parse("").isEmpty)
        #expect(parse("please").isEmpty)
        #expect(!parse("toll the dead").isEmpty)
    }

    @Test func hesitationFillersParseEmpty() {
        for text in ["um", "uh", "er", "hmm", "uhm", "um uh"] {
            #expect(parse(text).isEmpty, "\(text)")
        }
        #expect(parse("um the light spell").tokens == ["light"])
    }
}
