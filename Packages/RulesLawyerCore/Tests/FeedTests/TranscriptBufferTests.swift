import Foundation
import Testing
import TermMatcher
@testable import Feed

@Suite struct TranscriptBufferTests {
    func segment(_ text: String) -> ProcessedSegment {
        ProcessedSegment(text: text, detections: [], highlights: [])
    }

    @Test func appendKeepsSpokenOrder() {
        var buffer = TranscriptBuffer()
        buffer.append(segment("I cast fireball."), at: at(0))
        buffer.append(segment("Everyone make a dex save."), at: at(3))

        #expect(buffer.lines.map(\.segment.text) == ["I cast fireball.", "Everyone make a dex save."])
        #expect(buffer.lines.map(\.at) == [at(0), at(3)])
    }

    @Test func volatileLineIsReplacedAndClearedByFinalText() {
        var buffer = TranscriptBuffer()
        buffer.setVolatile("everybody in that")
        buffer.setVolatile("everybody in that room make a")
        #expect(buffer.volatile == "everybody in that room make a")

        buffer.append(segment("Everybody in that room, make a dex save."), at: at(1))
        #expect(buffer.volatile == nil)

        buffer.setVolatile("  ")
        #expect(buffer.volatile == nil)
    }

    @Test func keepsOnlyTheLastWindow() {
        var buffer = TranscriptBuffer()
        buffer.append(segment("one"), at: at(0))
        buffer.append(segment("two"), at: at(30))
        buffer.append(segment("three"), at: at(61))

        #expect(buffer.lines.map(\.segment.text) == ["two", "three"])

        buffer.prune(now: at(90))
        #expect(buffer.lines.map(\.segment.text) == ["two", "three"])

        buffer.prune(now: at(91))
        #expect(buffer.lines.map(\.segment.text) == ["three"])
    }

    @Test func windowIsAdjustable() {
        var buffer = TranscriptBuffer(window: 10)
        buffer.append(segment("old"), at: at(0))
        buffer.prune(now: at(11))
        #expect(buffer.lines.isEmpty)
    }
}
