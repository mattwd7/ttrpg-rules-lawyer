import Feed
import Foundation
import Listening
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct SessionActionsTests {
    let clock = TestClock()
    let engine = DrivenEngine()
    let store = MemoryPreferencesStore()

    func makeSession(chime: @escaping @MainActor () -> Void = {}) -> SessionModel {
        SessionModel(library: Fixtures.library, engine: engine, preferences: store, now: { [clock] in clock.now }, sleep: { _ in }, chime: chime)
    }

    @Test func pinsAreSavedAndRestoredInOrder() {
        let session = makeSession()
        session.handle(.finalized("Fireball and stunned"))
        session.pin(.terms([Fixtures.stunned]))
        session.pin(.terms([Fixtures.fireball]))
        session.pin(.notFound("nothing"))
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball])])
        #expect(store.saved.pinned == [[Fixtures.stunned], [Fixtures.fireball]])

        let relaunched = makeSession()
        #expect(relaunched.feed.pinned.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball])])
        #expect(relaunched.feed.pinned.map(\.displaySize) == [.card, .card])
        #expect(relaunched.isPinned(.terms([Fixtures.fireball])))
    }

    @Test func unpinningForgetsThePin() {
        let session = makeSession()
        session.pin(.terms([Fixtures.fireball]))
        session.unpin(.terms([Fixtures.fireball]))
        #expect(session.feed.pinned.isEmpty)
        #expect(store.saved.pinned.isEmpty)
    }

    @Test func pinsForTermsNoLongerInAnyPackStaySavedButHidden() {
        let gone = TermKey(category: .spell, name: "Removed Spell")
        store.save(TermPreferences(pinned: [[gone], [Fixtures.fireball]]))
        let session = makeSession()
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.fireball])])
        session.unpin(.terms([Fixtures.fireball]))
        #expect(store.saved.pinned == [[gone]])
    }

    @Test func mutingRemovesTheTermStopsDetectionAndIsSaved() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.mute([Fixtures.fireball])
        #expect(session.feed.heard.isEmpty)
        #expect(session.isMuted(Fixtures.fireball))
        #expect(store.saved.muted == [Fixtures.fireball])
        #expect(session.muteToast?.message == "Muted Fireball (spell) for automatic detection.")

        session.handle(.finalized("Fireball again"))
        #expect(session.feed.heard.isEmpty)
        #expect(session.transcript.lines.last?.segment.highlights.isEmpty == true)

        session.handle(.finalized("Rules lawyer, fireball"))
        #expect(session.feed.heard.first?.origin == .asked)

        #expect(makeSession().isMuted(Fixtures.fireball))
    }

    @Test func undoBringsTheItemBackAndUnmutes() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.mute([Fixtures.fireball])
        session.undoMute()
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.isMuted(Fixtures.fireball) == false)
        #expect(store.saved.muted.isEmpty)
        #expect(session.muteToast == nil)
    }

    @Test func mutingSeveralTermsNamesThemAll() {
        let session = makeSession()
        session.mute([Fixtures.stunned, Fixtures.fireball])
        #expect(session.muteToast?.message == "Muted Stunned (condition) and Fireball (spell) for automatic detection.")
        session.mute([Fixtures.fireball])
        #expect(session.muteToast?.message == "Muted Stunned (condition) and Fireball (spell) for automatic detection.")
    }

    @Test func theMuteMessageLastsFiveSeconds() {
        let session = makeSession()
        session.mute([Fixtures.fireball])
        clock.advance(4.9)
        session.tick()
        #expect(session.muteToast != nil)
        clock.advance(0.1)
        session.tick()
        #expect(session.muteToast == nil)
    }

    @Test func clearingKeepsPinnedItems() {
        let session = makeSession()
        session.handle(.finalized("Fireball and stunned"))
        session.pin(.terms([Fixtures.stunned]))
        session.clearFeed()
        #expect(session.feed.heard.isEmpty)
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.stunned])])
    }

    @Test func theChimePlaysOnlyForFoundCommandsAndOnlyWhenEnabled() {
        var chimes = 0
        let session = makeSession { chimes += 1 }
        session.handle(.finalized("Fireball"))
        session.handle(.finalized("Rules lawyer, look up nothing at all"))
        #expect(chimes == 0)
        session.handle(.finalized("Rules lawyer, fireball"))
        #expect(chimes == 1)
        session.settings.chimeEnabled = false
        session.handle(.finalized("Rules lawyer, fireball"))
        #expect(chimes == 1)
    }

    @Test func turningOffVoiceCommandsIgnoresTheWakePhrase() {
        let session = makeSession()
        session.settings.commandsEnabled = false
        session.handle(.finalized("Rules lawyer, stunned"))
        #expect(session.feed.heard.first?.origin == .heard)
    }

    @Test func theResumeDelayComesFromSettings() {
        let session = makeSession()
        session.settings.resumeAfter = 60
        session.touch()
        clock.advance(59)
        session.tick()
        #expect(session.feed.isFrozen)
        clock.advance(1)
        session.tick()
        #expect(session.feed.isFrozen == false)
    }

    @Test func criticalHeatPausesListening() async {
        let session = makeSession()
        await session.performListeningAction()
        await eventually { session.listening.status == .listening }
        await session.updateDevice(DeviceConditions(thermal: .serious))
        #expect(session.listening.status == .listening)
        await session.updateDevice(DeviceConditions(thermal: .critical))
        #expect(session.listening.status == .paused)
        #expect(session.device.banners == [.tooHot])
    }

    @Test func titlesForListRows() {
        let session = makeSession()
        #expect(session.title(for: .terms([Fixtures.fireball])) == "Fireball")
        #expect(session.title(for: .terms([Fixtures.lightSpell, Fixtures.stunned])) == "Stunned / Light")
        #expect(session.title(for: .notFound("toll the dead")) == "Couldn't find “toll the dead”")
    }
}
