import Foundation
import RulesContent
import Testing
@testable import PackStore

@Suite struct PackSearchTests {
    let database = try! PackDatabase.inMemory()

    @Test func findsANameFromItsFirstLetters() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball, Fixtures.grappled, Fixtures.tollTheDead]))
        #expect(try database.search("fireb") == [Fixtures.fireball.termKey])
        #expect(try database.search("toll the d") == [Fixtures.tollTheDead.termKey])
    }

    @Test func namesStartingWithTheQueryComeBeforeBodyMatches() throws {
        let flameBlade = Entry(id: "flame-blade", name: "Flame Blade", category: .spell, body: "The blade deals fire damage.")
        try database.install(Fixtures.pack("homebrew", entries: [flameBlade, Fixtures.fireball, Fixtures.fireBolt]))
        let results = try database.search("fire")
        #expect(Set(results.prefix(2)) == [Fixtures.fireball.termKey, Fixtures.fireBolt.termKey])
        #expect(results.last == flameBlade.termKey)
        #expect(results.count == 3)
    }

    @Test func anExactNameComesFirstAndRelatedWordsFollow() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.grapple, Fixtures.grappled]))
        #expect(try database.search("grappled") == [Fixtures.grappled.termKey, Fixtures.grapple.termKey])
        #expect(try database.search("Grapple") == [Fixtures.grapple.termKey, Fixtures.grappled.termKey])
    }

    @Test func aliasesApostrophesAndAccentsMatch() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.blinded, Fixtures.melfsArrow, Fixtures.fireball]))
        #expect(try database.search("blindness") == [Fixtures.blinded.termKey])
        #expect(try database.search("melfs") == [Fixtures.melfsArrow.termKey])
        #expect(try database.search("Melf\u{2019}s acid") == [Fixtures.melfsArrow.termKey])
        #expect(try database.search("acid arrow") == [Fixtures.melfsArrow.termKey])
        #expect(try database.search("Fíreball") == [Fixtures.fireball.termKey])
    }

    @Test func aTermInSeveralPacksIsOneResult() throws {
        let homebrewFireball = Entry(id: "fireball", name: "Fireball", category: .spell, body: "Homebrew fireball.")
        try database.install(Fixtures.pack("srd", entries: [Fixtures.fireball]))
        try database.install(Fixtures.pack("homebrew", entries: [homebrewFireball]))
        #expect(try database.search("fireball") == [Fixtures.fireball.termKey])
    }

    @Test func termsThatShareANameAreSeparateResults() throws {
        let lightProperty = Entry(id: "light-property", name: "Light", category: .weaponProperty, body: "A light weapon is small and easy to handle.")
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.lightSpell, lightProperty]))
        #expect(Set(try database.search("light")) == [Fixtures.lightSpell.termKey, lightProperty.termKey])
    }

    @Test func onlyEnabledPacksAreSearched() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.tollTheDead]))
        try database.setEnabled(false, packID: "homebrew")
        #expect(try database.search("toll").isEmpty)
        try database.setEnabled(true, packID: "homebrew")
        #expect(try database.search("toll") == [Fixtures.tollTheDead.termKey])
        try database.delete(packID: "homebrew")
        #expect(try database.search("toll").isEmpty)
    }

    @Test func aReplacedPackIsSearchedWithItsNewEntries() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.tollTheDead]))
        try database.install(Fixtures.pack("homebrew", version: 2, entries: [Fixtures.lightSpell]))
        #expect(try database.search("toll").isEmpty)
        #expect(try database.search("light") == [Fixtures.lightSpell.termKey])
    }

    @Test func aQueryWithNoWordsFindsNothing() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball]))
        #expect(try database.search("").isEmpty)
        #expect(try database.search("  ?! ").isEmpty)
    }

    @Test func theLimitCapsTheResults() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball, Fixtures.fireBolt]))
        #expect(try database.search("fire", limit: 1).count == 1)
    }

    @Test func theSRDPackFindsCommonLookups() throws {
        try database.installBuiltIn(Data(contentsOf: Fixtures.bundledPackURL))
        #expect(try database.search("fireball").first == TermKey(category: .spell, name: "Fireball"))
        #expect(try database.search("eldr").first == TermKey(category: .spell, name: "Eldritch Blast"))
        #expect(try database.search("grappled").first == TermKey(category: .condition, name: "Grappled"))
        #expect(try database.search("opportunity").first == TermKey(category: .rule, name: "Opportunity Attack"))
    }

    @Test func everyPrefixOfAStemmedWordStillMatches() throws {
        try database.installBuiltIn(Data(contentsOf: Fixtures.bundledPackURL))
        let concentration = try #require(try database.search("concentration").first)
        for length in 3...("concentration".count) {
            let prefix = String("concentration".prefix(length))
            #expect(try database.search(prefix).contains(concentration), "prefix \(prefix)")
        }
        let opportunity = TermKey(category: .rule, name: "Opportunity Attack")
        #expect(try database.search("opportuni").contains(opportunity))
        #expect(try database.search("opportunit").contains(opportunity))
    }
}
