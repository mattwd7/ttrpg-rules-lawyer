import Testing
@testable import LiveSession

@Suite struct EverydayWordsTests {
    @Test func theBundledListHasCommonWordsAndNotRulesNames() {
        let words = EverydayWords.english
        #expect(words.count == 1087)
        for common in ["main", "on", "the", "dead", "fire", "light", "hold"] {
            #expect(words.contains(common), "\(common)")
        }
        for rare in ["gravel", "vein", "dagger", "sword", "tall", "fireball", "bane", "grappled", "longsword", "tol", "eldritch"] {
            #expect(!words.contains(rare), "\(rare)")
        }
    }

    @Test func wordsAreNormalized() {
        let words = EverydayWords(["Don't", "  Gravel "])
        #expect(words.contains("dont"))
        #expect(words.contains("don’t"))
        #expect(words.contains("GRAVEL"))
    }

    @Test func headerAndBlankLinesAreSkipped() {
        let words = EverydayWords(text: "# A header\n\ngravel\n#vein\nmain\n")
        #expect(words.count == 2)
        #expect(!words.contains("vein"))
    }
}
