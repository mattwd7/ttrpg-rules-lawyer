import Foundation
import Synchronization
@testable import Listening

/// A scriptable engine: each `start()` takes the next step. `.stream` hands the test a continuation to drive.
final class FakeEngine: TranscriptionEngine {
    enum Step {
        case fail(ListeningFailure)
        case downloadThenStream
        case stream
    }

    struct State {
        var steps: [Step]
        var continuations: [AsyncThrowingStream<TranscriptEvent, any Error>.Continuation] = []
        var startCount = 0
        var stopCount = 0
    }

    let kind = EngineKind.demo
    let state: Mutex<State>
    private let downloadGate = AsyncStream.makeStream(of: Void.self)

    init(_ steps: [Step]) {
        state = Mutex(State(steps: steps))
    }

    var startCount: Int { state.withLock { $0.startCount } }
    var stopCount: Int { state.withLock { $0.stopCount } }
    var current: AsyncThrowingStream<TranscriptEvent, any Error>.Continuation? { state.withLock { $0.continuations.last } }

    func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession {
        let step = state.withLock { state -> Step in
            state.startCount += 1
            return state.steps.isEmpty ? .stream : state.steps.removeFirst()
        }
        switch step {
        case .fail(let failure):
            throw failure
        case .downloadThenStream:
            await onDownloadingModel()
            // Hold the "download" open until the test calls `finishDownload()`.
            for await _ in downloadGate.stream {}
        case .stream:
            break
        }
        let (events, continuation) = AsyncThrowingStream.makeStream(of: TranscriptEvent.self)
        state.withLock { $0.continuations.append(continuation) }
        return TranscriptionSession(info: EngineInfo(kind: kind, locale: Locale(identifier: "en-US"), inputName: "Fake mic"), events: events)
    }

    /// Releases a `.downloadThenStream` step that is waiting after reporting the download.
    func finishDownload() {
        downloadGate.continuation.finish()
    }

    func stop() async {
        state.withLock { state in
            state.stopCount += 1
            state.continuations.last?.finish()
        }
    }
}

/// Records requested delays and returns at once.
final class SleepRecorder: Sendable {
    private let delays = Mutex<[Duration]>([])
    var recorded: [Duration] { delays.withLock { $0 } }

    var sleep: @Sendable (Duration) async throws -> Void {
        { [self] duration in delays.withLock { $0.append(duration) } }
    }
}

/// Lets the controller's task run until `condition` holds, or gives up after many turns.
@MainActor
func eventually(_ condition: () -> Bool) async {
    for _ in 0..<10_000 where !condition() {
        await Task.yield()
    }
}
