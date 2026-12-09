import Foundation
import Testing
@testable import Listening

@MainActor
@Suite struct ListeningControllerTests {
    @Test func startListensAndForwardsEvents() async {
        let engine = FakeEngine([.stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        var received: [TranscriptEvent] = []
        controller.onEvent = { received.append($0) }

        #expect(controller.status == .notStarted)
        controller.start()
        #expect(controller.status == .starting)
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
        #expect(controller.info == EngineInfo(kind: .demo, locale: Locale(identifier: "en-US"), inputName: "Fake mic"))

        engine.current?.yield(.volatile("rules"))
        engine.current?.yield(.finalized("Rules lawyer"))
        await eventually { received.count == 2 }
        #expect(received == [.volatile("rules"), .finalized("Rules lawyer")])
    }

    @Test func pauseStopsAndStartResumes() async {
        let engine = FakeEngine([.stream, .stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.start()
        await eventually { controller.status == .listening }

        await controller.pause()
        #expect(controller.status == .paused)
        #expect(engine.stopCount == 1)
        #expect(controller.isActive == false)

        controller.start()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
        #expect(engine.startCount == 2)
    }

    @Test func startWhileActiveDoesNothing() async {
        let engine = FakeEngine([.stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.start()
        controller.start()
        await eventually { controller.status == .listening }
        controller.start()
        await eventually { engine.startCount > 1 }
        #expect(engine.startCount == 1)
    }

    @Test func permanentFailureStopsWithoutRetrying() async {
        let engine = FakeEngine([.fail(.microphoneDenied)])
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .failed(.microphoneDenied) }
        #expect(controller.status == .failed(.microphoneDenied))
        #expect(engine.startCount == 1)
        #expect(sleeper.recorded.isEmpty)

        controller.start()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
    }

    @Test func transientFailuresRetryWithGrowingDelays() async {
        let engine = FakeEngine([.fail(.engineFailed("a")), .fail(.engineFailed("b")), .fail(.engineFailed("c")), .stream])
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
        #expect(engine.startCount == 4)
        #expect(sleeper.recorded == [.seconds(1), .seconds(2), .seconds(4)])
    }

    @Test func delaysStopGrowingAtThirtySeconds() async {
        let steps = Array(repeating: FakeEngine.Step.fail(.engineFailed("x")), count: 8) + [.stream]
        let engine = FakeEngine(steps)
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .listening }
        #expect(sleeper.recorded == [1, 2, 4, 8, 16, 30, 30, 30].map { Duration.seconds($0) })
    }

    @Test func endedOrFailedStreamRestarts() async {
        let engine = FakeEngine([.stream, .stream, .stream])
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .listening }

        engine.current?.finish()
        await eventually { engine.startCount == 2 && controller.status == .listening }
        #expect(engine.startCount == 2)

        engine.current?.finish(throwing: ListeningFailure.engineFailed("boom"))
        await eventually { engine.startCount == 3 && controller.status == .listening }
        #expect(engine.startCount == 3)
        #expect(controller.status == .listening)
    }

    @Test func anEventResetsTheRetryDelay() async {
        let engine = FakeEngine([.stream, .stream, .stream])
        let sleeper = SleepRecorder()
        let controller = ListeningController(engine: engine, sleep: sleeper.sleep)
        controller.start()
        await eventually { controller.status == .listening }

        engine.current?.finish()
        await eventually { engine.startCount == 2 && controller.status == .listening }
        engine.current?.yield(.finalized("hello"))
        await Task.yield()
        engine.current?.finish()
        await eventually { engine.startCount == 3 && controller.status == .listening }
        #expect(sleeper.recorded == [.seconds(1), .seconds(1)])
    }

    @Test func pauseDuringRetryCancelsTheRetry() async {
        let engine = FakeEngine([.fail(.engineFailed("x"))])
        let controller = ListeningController(engine: engine, sleep: { _ in try await Task.sleep(for: .seconds(3600)) })
        controller.start()
        await eventually { controller.status == .reconnecting(attempt: 1) }
        #expect(controller.status == .reconnecting(attempt: 1))
        #expect(controller.isActive)

        await controller.pause()
        #expect(controller.status == .paused)
        await eventually { engine.startCount > 1 }
        #expect(engine.startCount == 1)
    }

    @Test func reportsModelDownload() async {
        let engine = FakeEngine([.downloadThenStream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.start()
        await eventually { controller.status == .downloadingModel }
        #expect(controller.status == .downloadingModel)

        engine.finishDownload()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
    }

    @Test func pauseWhileStartingDoesNotResumeWhenTheStartFinishes() async {
        let engine = FakeEngine([.downloadThenStream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.start()
        await eventually { controller.status == .downloadingModel }
        #expect(controller.status == .downloadingModel)

        await controller.pause()
        #expect(controller.status == .paused)
        #expect(engine.stopCount == 1)

        engine.finishDownload()
        await eventually { controller.status != .paused }
        #expect(controller.status == .paused)
        #expect(engine.startCount == 1)
    }

    @Test func reportsEveryStatusChange() async {
        let engine = FakeEngine([.stream, .stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        var seen: [ListeningStatus] = []
        controller.onStatusChange = { seen.append($0) }
        controller.start()
        await eventually { controller.status == .listening }
        await controller.interruptionBegan()
        #expect(seen == [.starting, .listening, .interrupted])
    }

    @Test func interruptionPausesAndResumes() async {
        let engine = FakeEngine([.stream, .stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.interruptionEnded()
        #expect(controller.status == .notStarted)

        controller.start()
        await eventually { controller.status == .listening }
        await controller.interruptionBegan()
        #expect(controller.status == .interrupted)
        #expect(engine.stopCount == 1)

        controller.interruptionEnded()
        await eventually { controller.status == .listening }
        #expect(controller.status == .listening)
        #expect(engine.startCount == 2)
    }

    @Test func interruptionWhilePausedStaysPaused() async {
        let engine = FakeEngine([.stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        controller.start()
        await eventually { controller.status == .listening }
        await controller.pause()
        await controller.interruptionBegan()
        controller.interruptionEnded()
        #expect(controller.status == .paused)
        #expect(engine.startCount == 1)
    }

    @Test func routeChangeRestartsOnlyWhileListening() async {
        let engine = FakeEngine([.stream, .stream])
        let controller = ListeningController(engine: engine, sleep: SleepRecorder().sleep)
        await controller.routeChanged()
        #expect(engine.startCount == 0)

        controller.start()
        await eventually { controller.status == .listening }
        await controller.routeChanged()
        await eventually { engine.startCount == 2 && controller.status == .listening }
        #expect(engine.startCount == 2)
        #expect(controller.status == .listening)
    }
}
