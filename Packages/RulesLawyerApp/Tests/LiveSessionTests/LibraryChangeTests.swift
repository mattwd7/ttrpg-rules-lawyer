import Feed
import Foundation
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct LibraryChangeTests {
    let clock = TestClock()
    let store = MemoryPreferencesStore()
    static let tollTheDead = Entry(id: "toll-the-dead", name: "Toll the Dead", category: .spell, body: "A dolorous bell.", displaySize: .card)
    static let homebrewFireball = Entry(id: "fireball", name: "Fireball", category: .spell, body: "Homebrew boom.", displaySize: .card)
    let homebrew = Pack(id: "homebrew", name: "Homebrew", version: 1, ruleset: "5e-2014", entries: [tollTheDead, homebrewFireball])

    func makeSession() -> SessionModel {
        SessionModel(library: Fixtures.library, engine: DrivenEngine(), preferences: store, now: { [clock] in clock.now }, sleep: { _ in })
    }

    /// The test pack without one of its entries.
    func library(without removed: TermKey, plus extra: [Pack] = []) -> ContentLibrary {
        let entries = Fixtures.pack.entries.filter { $0.termKey != removed }
        return ContentLibrary(packs: extra + [Pack(id: "test", name: "Test", version: 1, ruleset: "5e-2014", entries: entries)], corrections: [])
    }

    @Test func eachTermListsEveryPacksVersionHighestPriorityFirst() {
        let library = ContentLibrary(packs: [homebrew, Fixtures.pack], corrections: [])
        #expect(library.sources(for: Fixtures.fireball).map(\.packName) == ["Homebrew", "Test"])
        #expect(library.entry(for: Fixtures.fireball)?.body == "Homebrew boom.")
        #expect(library.sources(for: Fixtures.stunned).map(\.packID) == ["test"])
        #expect(library.sources(for: TermKey(category: .spell, name: "Missing")).isEmpty)
    }

    @Test func matchingUsesTheNewLibrary() {
        let session = makeSession()
        session.replaceLibrary(library(without: Fixtures.fireball, plus: [Pack(id: "homebrew", name: "Homebrew", version: 1, ruleset: "5e-2014", entries: [Self.tollTheDead])]))
        session.handle(.finalized("Fireball, then toll the dead"))
        #expect(session.feed.heard.map(\.id) == [.terms([Self.tollTheDead.termKey])])
    }

    @Test func itemsWhoseTermsAreGoneLeaveTheFeed() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.handle(.finalized("Stunned"))
        session.replaceLibrary(library(without: Fixtures.stunned))
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
        #expect(session.title(for: .terms([Fixtures.fireball])) == "Fireball")
    }

    @Test func hiddenPinsComeBackInPinOrderWithTheirTerms() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.pin(.terms([Fixtures.stunned]))
        session.pin(.terms([Fixtures.fireball]))
        session.pin(.terms([Fixtures.eldritchBlast]))

        session.replaceLibrary(library(without: Fixtures.fireball))
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.eldritchBlast])])
        #expect(store.saved.pinned == [[Fixtures.stunned], [Fixtures.fireball], [Fixtures.eldritchBlast]])

        session.replaceLibrary(Fixtures.library)
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball]), .terms([Fixtures.eldritchBlast])])
    }

    @Test func aPinnedItemKeepsItsHeardCountAcrossALibraryChange() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.handle(.finalized("Fireball"))
        session.pin(.terms([Fixtures.fireball]))
        session.replaceLibrary(ContentLibrary(packs: [homebrew, Fixtures.pack], corrections: []))
        #expect(session.feed.pinned.map(\.heardCount) == [2])
        #expect(session.feed.heard.isEmpty)
    }

    @Test func openingASearchResultAddsItAsAskedAndHoldsTheFeed() {
        let session = makeSession()
        session.handle(.finalized("Stunned"))
        session.mute([Fixtures.fireball])
        session.openSearchResult(Fixtures.fireball)
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball]), .terms([Fixtures.stunned])])
        #expect(session.feed.heard.first?.origin == .asked)
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.feed.isFrozen)
        #expect(session.isMuted(Fixtures.fireball))
    }
}
