import Feed
import Foundation
import RulesContent
import Testing
@testable import LiveSession

@MainActor
final class ChimeCounter {
    var count = 0
}

/// Terms in in-progress text reach the feed once they settle, and finalized text never applies them twice.
@MainActor
@Suite struct EarlyDetectionTests {
    let clock = TestClock()
    let chimes = ChimeCounter()

    func makeSession() -> SessionModel {
        SessionModel(library: Fixtures.library, engine: DrivenEngine(), now: { [clock] in clock.now }, sleep: { _ in }, chime: { [chimes] in chimes.count += 1 })
    }

    func heardCount(_ session: SessionModel, _ term: TermKey) -> Int? {
        session.feed.heard.first { $0.id == .terms([term]) }?.heardCount
    }

    @Test func aSettledTermReachesTheFeedBeforeItIsFinalized() {
        let session = makeSession()
        session.handle(.volatile("I cast fireball at the"))
        #expect(session.feed.heard.isEmpty)

        clock.advance(1)
        session.tick()
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.transcript.volatile?.highlights.map(\.keys) == [[Fixtures.fireball]])
    }

    @Test func wordsKeepSettlingWhileTheSpeakerTalks() {
        let session = makeSession()
        session.handle(.volatile("I cast"))
        clock.advance(0.5)
        session.handle(.volatile("I cast fireball"))
        clock.advance(0.5)
        session.handle(.volatile("I cast fireball and"))
        #expect(session.feed.heard.isEmpty)

        clock.advance(0.5)
        session.handle(.volatile("I cast fireball and then"))
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
    }

    @Test func finalizedTextDoesNotApplyAnEarlyTermAgain() {
        let session = makeSession()
        session.handle(.volatile("Fireball and stunned"))
        clock.advance(1)
        session.tick()
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball])])

        clock.advance(5)
        session.handle(.finalized("Fireball and stunned."))
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball])])
        #expect(heardCount(session, Fixtures.fireball) == 1)
        #expect(heardCount(session, Fixtures.stunned) == 1)
        #expect(session.transcript.lines.map(\.segment.text) == ["Fireball and stunned."])
    }

    @Test func aPartlyFinalizedLineDoesNotReapplyWhatIsStillInProgress() {
        let session = makeSession()
        session.handle(.volatile("fireball and stunned now"))
        clock.advance(1)
        session.tick()
        session.handle(.finalized("Fireball and"))

        session.handle(.volatile("stunned now"))
        clock.advance(1)
        session.tick()
        session.handle(.finalized("stunned now."))
        #expect(heardCount(session, Fixtures.fireball) == 1)
        #expect(heardCount(session, Fixtures.stunned) == 1)
    }

    @Test func anUnconfirmedTermIsNotReappliedForNinetySeconds() {
        let session = makeSession()
        session.handle(.volatile("fireball now"))
        clock.advance(1)
        session.tick()
        session.handle(.finalized("Never mind."))

        clock.advance(30)
        session.handle(.volatile("fireball again"))
        clock.advance(1)
        session.tick()
        #expect(heardCount(session, Fixtures.fireball) == 1)
        session.handle(.finalized("Never mind."))

        clock.advance(60)
        session.handle(.volatile("fireball again"))
        clock.advance(1)
        session.tick()
        #expect(heardCount(session, Fixtures.fireball) == 2)
    }

    @Test func anEarlyVoiceCommandChimesOnce() {
        let session = makeSession()
        session.handle(.volatile("Rules lawyer, what does stunned do"))
        clock.advance(1)
        session.tick()
        #expect(session.feed.heard.first?.id == .terms([Fixtures.stunned]))
        #expect(session.feed.heard.first?.origin == .asked)
        #expect(chimes.count == 1)

        session.handle(.finalized("Rules lawyer, what does stunned do?"))
        #expect(chimes.count == 1)
        #expect(heardCount(session, Fixtures.stunned) == 1)
    }

    @Test func mutedTermsStaySilentEarly() {
        let session = makeSession()
        session.mute([Fixtures.fireball])
        session.handle(.volatile("I cast fireball"))
        clock.advance(1)
        session.tick()
        #expect(session.feed.heard.isEmpty)
        #expect(session.transcript.volatile?.highlights == [])
    }
}
