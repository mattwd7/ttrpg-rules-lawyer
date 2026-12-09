import Foundation
@testable import Listening
import Testing

struct ScriptedEngineTests {
    @Test func replaysWordsOneAtATimeThenTheFinishedLine() async throws {
        let engine = ScriptedEngine(lines: ["cast fireball"], wordDelay: .milliseconds(1), linePause: .milliseconds(1))
        let session = try await engine.start(onDownloadingModel: {})
        var events: [TranscriptEvent] = []
        for try await event in session.events {
            events.append(event)
            if events.count == 4 { break }
        }
        #expect(events == [.volatile("cast"), .volatile("cast fireball"), .finalized("cast fireball"), .volatile("cast")])
        #expect(session.info.kind == .demo)
        #expect(session.info.inputName == "Scripted lines")
        await engine.stop()
    }

    @Test func stopEndsTheStream() async throws {
        let engine = ScriptedEngine(lines: ["one two three"], wordDelay: .seconds(60), linePause: .seconds(60))
        let session = try await engine.start(onDownloadingModel: {})
        await engine.stop()
        var events: [TranscriptEvent] = []
        for try await event in session.events { events.append(event) }
        #expect(events.count <= 1)
    }

    @Test func noLinesEndsAtOnce() async throws {
        let session = try await ScriptedEngine(lines: []).start(onDownloadingModel: {})
        var count = 0
        for try await _ in session.events { count += 1 }
        #expect(count == 0)
    }
}
