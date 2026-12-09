import Testing
@testable import TermMatcher

@Suite struct FuzzyTests {
    @Test func computesEditDistance() {
        #expect(Fuzzy.editDistance("kitten", "sitting") == 3)
        #expect(Fuzzy.editDistance("eldridge", "eldritch") == 3)
        #expect(Fuzzy.editDistance("", "abc") == 3)
    }

    @Test func acceptsRealTranscriberMishearingOfMultiWordName() {
        #expect(Fuzzy.matches(heard: ["eldridge", "blast"], phrase: ["eldritch", "blast"]))
    }

    @Test func acceptsSmallSlipsInLongSingleWords() {
        #expect(Fuzzy.matches(heard: ["sanctuery"], phrase: ["sanctuary"]))
        #expect(Fuzzy.matches(heard: ["serch"], phrase: ["search"]))
    }

    @Test func requiresMatchingFirstLetters() {
        #expect(!Fuzzy.matches(heard: ["punishment"], phrase: ["banishment"]))
        #expect(!Fuzzy.matches(heard: ["cold", "person"], phrase: ["hold", "person"]))
    }

    @Test func neverFuzzesShortWordsOrIdenticalText() {
        #expect(!Fuzzy.matches(heard: ["lite"], phrase: ["light"]))
        #expect(!Fuzzy.matches(heard: ["fireball"], phrase: ["fireball"]))
    }
}
