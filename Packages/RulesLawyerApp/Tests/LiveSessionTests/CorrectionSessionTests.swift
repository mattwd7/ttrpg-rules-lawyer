import Feed
import Foundation
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct CorrectionSessionTests {
    let clock = TestClock()

    func makeSession() -> SessionModel {
        SessionModel(library: Fixtures.library, engine: DrivenEngine(), now: { [clock] in clock.now }, sleep: { _ in })
    }

    /// The strip word at `index` among the session's finalized words.
    func word(_ session: SessionModel, _ text: String, line: Int = 0) -> StripWord {
        session.stripWords.first { $0.text == text && $0.source?.lineID == line }!
    }

    @Test func finalizedWordsKnowTheirLineAndPlace() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.handle(.finalized("Fireball!"))
        #expect(session.stripWords.map(\.source) == [
            .init(lineID: 0, index: 0), .init(lineID: 0, index: 1), .init(lineID: 0, index: 2),
            .init(lineID: 0, index: 3), .init(lineID: 0, index: 4), .init(lineID: 0, index: 5),
            .init(lineID: 1, index: 0),
        ])
    }

    @Test func aLongPressSelectsAWordAndHoldsTheFeed() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        #expect(session.stripSelection == StripSelection(word: .init(lineID: 0, index: 2)))
        #expect(session.selectedText == "vein")
        #expect(session.feed.isFrozen)
    }

    @Test func inProgressWordsCantBeSelected() {
        let session = makeSession()
        session.beginSelection(at: StripWord(id: "volatile/0", runs: [StripRun("vein", .volatile)]))
        #expect(session.stripSelection == nil)
        #expect(!session.feed.isFrozen)
    }

    @Test func tappingAWordExtendsTheSelection() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        session.tapWhileSelecting(word(session, "on"))
        #expect(session.selectedText == "vein on")
        session.tapWhileSelecting(word(session, "cast"))
        #expect(session.selectedText == "cast vein on")
        session.tapWhileSelecting(word(session, "vein"))
        #expect(session.selectedText == "cast vein")
    }

    @Test func punctuationAtTheEndsIsLeftOut() {
        let session = makeSession()
        session.handle(.finalized("Then I cast fireball, an Eldridge blast."))
        session.beginSelection(at: word(session, "Eldridge"))
        session.tapWhileSelecting(word(session, "blast."))
        #expect(session.selectedText == "Eldridge blast")
    }

    @Test func aSelectionCanSpanLines() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.handle(.finalized("Fireball!"))
        session.beginSelection(at: word(session, "vein"))
        session.tapWhileSelecting(word(session, "Fireball!", line: 1))
        #expect(session.selectedText == "vein on the rug. Fireball")
        session.tapWhileSelecting(word(session, "cast"))
        #expect(session.selectedText == "cast vein on the rug. Fireball")
        session.tapWhileSelecting(word(session, "on"))
        #expect(session.selectedText == "cast vein on")
    }

    @Test func aSelectionTakesInWholeLinesBetweenItsEnds() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.handle(.finalized("Fireball!"))
        session.handle(.finalized("Much better."))
        session.beginSelection(at: word(session, "rug."))
        session.tapWhileSelecting(word(session, "Much", line: 2))
        #expect(session.selectedText == "rug. Fireball! Much")
    }

    @Test func tappingAnInProgressWordCancels() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        session.tapWhileSelecting(StripWord(id: "volatile/0", runs: [StripRun("Fire", .volatile)]))
        #expect(session.stripSelection == nil)
    }

    @Test func handlesMoveOneEndAndCantCross() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        session.moveSelectionEnd(to: word(session, "the"))
        #expect(session.selectedText == "vein on the")
        session.moveSelectionStart(to: word(session, "rug."))
        #expect(session.selectedText == "the")
        session.moveSelectionEnd(to: word(session, "I"))
        #expect(session.selectedText == "the")
        session.moveSelectionStart(to: word(session, "I"))
        #expect(session.selectedText == "I cast vein on the")
    }

    @Test func handlesMoveAcrossLines() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.handle(.finalized("Fireball!"))
        session.beginSelection(at: word(session, "rug."))
        session.moveSelectionEnd(to: word(session, "Fireball!", line: 1))
        #expect(session.selectedText == "rug. Fireball")
        session.moveSelectionStart(to: word(session, "Fireball!", line: 1))
        #expect(session.selectedText == "Fireball")
        session.moveSelectionEnd(to: word(session, "vein"))
        #expect(session.selectedText == "Fireball")
    }

    @Test func theSelectionEndsWhenItsLineLeavesTheStrip() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        clock.advance(200)
        session.handle(.finalized("Much later."))
        #expect(session.stripSelection == nil)
        #expect(session.selectedText == nil)
    }

    @Test func aSelectionEndsWhenItsFirstLineLeavesTheStrip() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        clock.advance(100)
        session.handle(.finalized("Fireball!"))
        session.beginSelection(at: word(session, "rug."))
        session.tapWhileSelecting(word(session, "Fireball!", line: 1))
        clock.advance(100)
        session.handle(.finalized("Much later."))
        #expect(session.stripSelection == nil)
    }

    @Test func aNewCorrectionLightsUpTheStripWithoutAddingToTheFeed() {
        let session = makeSession()
        session.handle(.finalized("Rules lawyer, look up the stunned condition."))
        session.handle(.finalized("I cast vein on the rug."))
        let corrections = [Correction(phrase: "vein on", term: Fixtures.stunned, createdAt: clock.now)]
        session.replaceLibrary(ContentLibrary(packs: [Fixtures.pack], corrections: corrections))

        let veinOn = session.stripWords.filter { $0.source?.lineID == 1 && ["vein", "on"].contains($0.text) }
        #expect(veinOn.map(\.runs) == [[StripRun("vein", .card(.condition), keys: [Fixtures.stunned])], [StripRun("on", .card(.condition), keys: [Fixtures.stunned])]])
        #expect(word(session, "Rules").runs == [StripRun("Rules", .wake)])
        #expect(word(session, "stunned").runs == [StripRun("stunned", .asked, keys: [Fixtures.stunned])])
        #expect(session.feed.heard.map(\.heardCount) == [1])
    }

    @Test func showingACorrectionRevealsItsTermEvenWhileHeld() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        session.showCorrected(Fixtures.stunned)
        #expect(session.stripSelection == nil)
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.stunned])])
        #expect(session.feed.selection == .terms([Fixtures.stunned]))
        #expect(session.feed.isFrozen)
    }

    @Test func suggestionsAreClosestTermsThenRecentOnes() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        clock.advance(400)
        session.handle(.finalized("Light"))
        session.handle(.finalized("Stunned"))
        #expect(session.correctionSuggestions(for: "stund") == [Fixtures.stunned, Fixtures.fireball, Fixtures.eldritchBlast, Fixtures.lightSpell])
    }
}
