import Feed
import Foundation
import Listening
import RulesContent
import Synchronization
import Testing
@testable import LiveSession

/// An engine whose single stream the test drives.
final class DrivenEngine: TranscriptionEngine {
    let kind = EngineKind.appleSpeech
    private let continuation = Mutex<AsyncThrowingStream<TranscriptEvent, any Error>.Continuation?>(nil)

    func send(_ event: TranscriptEvent) {
        continuation.withLock { _ = $0?.yield(event) }
    }

    func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession {
        let (events, continuation) = AsyncThrowingStream.makeStream(of: TranscriptEvent.self)
        self.continuation.withLock { $0 = continuation }
        return TranscriptionSession(info: EngineInfo(kind: .appleDictation, locale: Locale(identifier: "en-US"), inputName: "Test mic"), events: events)
    }

    func stop() async {
        continuation.withLock { $0?.finish(); $0 = nil }
    }
}

@MainActor
func eventually(_ condition: () -> Bool) async {
    for _ in 0..<10_000 where !condition() {
        await Task.yield()
    }
}

@MainActor
@Suite struct SessionModelTests {
    let clock = TestClock()
    let engine = DrivenEngine()

    func makeSession() -> SessionModel {
        SessionModel(library: Fixtures.library, engine: engine, now: { [clock] in clock.now }, sleep: { _ in })
    }

    @Test func finalizedTextReachesTheFeedAndTheStrip() {
        let session = makeSession()
        session.handle(.finalized("I cast fireball"))
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.transcript.lines.map(\.segment.text) == ["I cast fireball"])
        #expect(session.transcript.lines[0].at == Fixtures.start)
    }

    @Test func voiceCommandSurfacesAsAsked() {
        let session = makeSession()
        session.handle(.finalized("Rules lawyer, look up the stunned condition."))
        #expect(session.feed.heard.first?.id == .terms([Fixtures.stunned]))
        #expect(session.feed.heard.first?.origin == .asked)
    }

    @Test func eventsFromTheEngineFlowThrough() async {
        let session = makeSession()
        #expect(session.engineKind == .appleSpeech)
        await session.performListeningAction()
        await eventually { session.listening.status == .listening }
        #expect(session.engineKind == .appleDictation)
        #expect(session.statusMessage == nil)

        engine.send(.volatile("I cast"))
        await eventually { session.transcript.volatile != nil }
        #expect(session.stripWords.map(\.text) == ["I", "cast"])

        engine.send(.finalized("I cast fireball"))
        await eventually { !session.transcript.lines.isEmpty }
        #expect(session.transcript.volatile == nil)
        #expect(session.stripWords.map(\.text) == ["I", "cast", "fireball"])
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
    }

    @Test func volatileTextIsHiddenUnlessListening() {
        let session = makeSession()
        session.handle(.volatile("half a sentence"))
        #expect(session.stripWords.isEmpty)
        #expect(session.statusMessage == "Not listening. Tap Start listening.")
    }

    @Test func pausingClearsVolatileText() async {
        let session = makeSession()
        await session.performListeningAction()
        await eventually { session.listening.status == .listening }
        engine.send(.volatile("half a"))
        await eventually { session.transcript.volatile != nil }

        await session.performListeningAction()
        #expect(session.listening.status == .paused)
        #expect(session.transcript.volatile == nil)
        #expect(session.statusMessage == "Paused")
    }

    @Test func aStoppedSessionDoesNotLeaveStaleVolatileText() async {
        let session = makeSession()
        await session.performListeningAction()
        await eventually { session.listening.status == .listening }
        engine.send(.volatile("half a"))
        await eventually { session.transcript.volatile != nil }

        await session.listening.interruptionBegan()
        #expect(session.listening.status == .interrupted)
        #expect(session.transcript.volatile == nil)
    }

    @Test func tappingAHighlightSelectsAndHoldsTheFeed() async {
        let session = makeSession()
        await session.performListeningAction()
        await eventually { session.listening.status == .listening }
        session.handle(.finalized("Fireball and stunned"))

        session.selectHighlight([Fixtures.fireball])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.feed.isFrozen)
        #expect(session.indicator == .held)

        session.selectHighlight([])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
    }

    @Test func tickResumesTheFeedAndKeepsTheStripThroughSilence() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.touch()
        #expect(session.feed.isFrozen)

        clock.advance(20)
        session.tick()
        #expect(session.feed.isFrozen == false)

        clock.advance(600)
        session.tick()
        #expect(session.transcript.lines.map(\.segment.text) == ["Fireball"])
    }

    @Test func heldFeedQueuesNewTermsButTheStripKeepsMoving() {
        let session = makeSession()
        session.touch()
        session.handle(.finalized("I cast fireball"))
        #expect(session.feed.heard.isEmpty)
        #expect(session.feed.newCount == 1)
        #expect(session.transcript.lines.count == 1)

        session.showNew()
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
    }

    @Test func resumeAutoDetectEndsTheHoldEarlyAndShowsQueuedTerms() {
        let session = makeSession()
        session.touch()
        session.handle(.finalized("I cast fireball"))
        #expect(session.feed.isFrozen)
        #expect(session.feed.heard.isEmpty)

        clock.advance(1)
        session.resumeAutoDetect()
        #expect(session.feed.isFrozen == false)
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
    }
}
