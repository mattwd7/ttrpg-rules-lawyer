import Listening
import Testing
@testable import LiveSession

@Suite struct ListeningPresentationTests {
    @Test func indicatorStates() {
        #expect(IndicatorState(status: .notStarted, feedFrozen: false) == .off)
        #expect(IndicatorState(status: .paused, feedFrozen: true) == .off)
        #expect(IndicatorState(status: .interrupted, feedFrozen: false) == .off)
        #expect(IndicatorState(status: .starting, feedFrozen: false) == .working)
        #expect(IndicatorState(status: .downloadingModel, feedFrozen: false) == .working)
        #expect(IndicatorState(status: .listening, feedFrozen: false) == .listening)
        #expect(IndicatorState(status: .listening, feedFrozen: true) == .held)
        #expect(IndicatorState(status: .reconnecting(attempt: 2), feedFrozen: false) == .working)
        #expect(IndicatorState(status: .reconnecting(attempt: 3), feedFrozen: false) == .problem)
        #expect(IndicatorState(status: .failed(.microphoneDenied), feedFrozen: false) == .problem)
    }

    @Test func statusMessagesMatchTheSpec() {
        #expect(StatusMessage.text(for: .listening) == nil)
        #expect(StatusMessage.text(for: .notStarted) == "Not listening. Tap Start listening.")
        #expect(StatusMessage.text(for: .paused) == "Paused")
        #expect(StatusMessage.text(for: .failed(.microphoneDenied)) == "Not listening: microphone permission is off")
        #expect(StatusMessage.text(for: .failed(.modelUnavailable)) == "Not listening: speech model unavailable")
        #expect(StatusMessage.text(for: .reconnecting(attempt: 1)) == "Reconnecting…")
    }

    @Test func listeningActionFollowsStatus() {
        #expect(ListeningAction(status: .notStarted) == .start)
        #expect(ListeningAction(status: .listening) == .pause)
        #expect(ListeningAction(status: .reconnecting(attempt: 4)) == .pause)
        #expect(ListeningAction(status: .paused) == .resume)
        #expect(ListeningAction(status: .interrupted) == .resume)
        #expect(ListeningAction(status: .failed(.microphoneDenied)) == .retry)
        #expect(ListeningAction.start.title == "Start listening")
    }

    @Test func engineNames() {
        #expect(EngineKind.appleSpeech.displayName == "Apple Speech")
        #expect(EngineKind.appleDictation.displayName == "Apple Dictation")
        #expect(EngineKind.whisper.displayName == "Whisper")
    }
}
