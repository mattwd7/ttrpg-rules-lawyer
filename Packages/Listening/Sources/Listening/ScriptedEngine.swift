import Foundation
import Synchronization

/// Replays fixed lines as if they were heard: words appear one at a time as volatile text,
/// then the whole line is finalized. Used for the demo mode and UI tests; it never touches the microphone.
public final class ScriptedEngine: TranscriptionEngine {
    public let kind = EngineKind.demo
    private let lines: [String]
    private let wordDelay: Duration
    private let linePause: Duration
    private let task = Mutex<Task<Void, Never>?>(nil)

    public init(lines: [String], wordDelay: Duration = .milliseconds(250), linePause: Duration = .seconds(2)) {
        self.lines = lines
        self.wordDelay = wordDelay
        self.linePause = linePause
    }

    public func start(onDownloadingModel: @escaping @MainActor @Sendable () -> Void) async throws -> TranscriptionSession {
        let (events, continuation) = AsyncThrowingStream.makeStream(of: TranscriptEvent.self)
        let lines = lines, wordDelay = wordDelay, linePause = linePause
        let newTask = Task {
            do {
                while !lines.isEmpty {
                    for line in lines {
                        var words: [Substring] = []
                        for word in line.split(separator: " ") {
                            words.append(word)
                            continuation.yield(.volatile(words.joined(separator: " ")))
                            try await Task.sleep(for: wordDelay)
                        }
                        continuation.yield(.finalized(line))
                        try await Task.sleep(for: linePause)
                    }
                }
            } catch {}
            continuation.finish()
        }
        continuation.onTermination = { _ in newTask.cancel() }
        task.withLock { $0?.cancel(); $0 = newTask }
        return TranscriptionSession(info: EngineInfo(kind: kind, locale: Locale(identifier: "en-US"), inputName: "Scripted lines"), events: events)
    }

    public func stop() async {
        task.withLock { $0?.cancel(); $0 = nil }
    }
}
