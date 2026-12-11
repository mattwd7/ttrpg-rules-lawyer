import Foundation
import RulesContent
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
        #expect(buffer.volatile?.text == "everybody in that room make a")
        #expect(buffer.volatile?.highlights == [])

        buffer.append(segment("Everybody in that room, make a dex save."), at: at(1))
        #expect(buffer.volatile == nil)

        buffer.setVolatile("  ")
        #expect(buffer.volatile == nil)
    }

    @Test func keepsThreeMinutesBeforeTheNewestLine() {
        var buffer = TranscriptBuffer()
        buffer.append(segment("one"), at: at(0))
        buffer.append(segment("two"), at: at(100))
        buffer.append(segment("three"), at: at(180))
        #expect(buffer.lines.map(\.segment.text) == ["one", "two", "three"])

        buffer.append(segment("four"), at: at(181))
        #expect(buffer.lines.map(\.segment.text) == ["two", "three", "four"])
    }

    @Test func windowIsAdjustable() {
        var buffer = TranscriptBuffer(window: 10)
        buffer.append(segment("old"), at: at(0))
        buffer.append(segment("new"), at: at(11))
        #expect(buffer.lines.map(\.segment.text) == ["new"])
    }

    @Test func previewHighlightsApplyOnlyToTheSameText() {
        let key = TermKey(category: .spell, name: "Fireball")
        var buffer = TranscriptBuffer()
        buffer.setVolatile("I cast fireball at")
        let text = "I cast fireball at"
        let highlight = Highlight(range: text.range(of: "fireball")!, kind: .card, keys: [key])
        let preview = ProcessedSegment(text: text, detections: [.heard(keys: [key], displaySize: .card)], highlights: [highlight])

        buffer.showPreview(preview)
        #expect(buffer.volatile == preview)

        buffer.setVolatile("I cast fireball at the")
        buffer.showPreview(preview)
        #expect(buffer.volatile?.highlights == [])
    }

    @Test func lineIDsIncreaseAndOutliveOlderLines() {
        var buffer = TranscriptBuffer(window: 10)
        buffer.append(segment("one"), at: at(0))
        buffer.append(segment("two"), at: at(0))
        buffer.append(segment("three"), at: at(11))
        #expect(buffer.lines.map(\.id) == [2])
        #expect(buffer.line(id: 2)?.segment.text == "three")
        #expect(buffer.line(id: 0) == nil)
    }

    @Test func rehighlightAddsNewTermsAndKeepsWakeAndAsked() {
        let bane = TermKey(category: .spell, name: "Bane")
        let light = TermKey(category: .spell, name: "Light")
        let text = "Rules lawyer, light, then vein on"
        let wake = Highlight(range: text.range(of: "Rules lawyer")!, kind: .wake, keys: [])
        let asked = Highlight(range: text.range(of: "light")!, kind: .asked, keys: [light])
        var buffer = TranscriptBuffer()
        buffer.append(ProcessedSegment(text: text, detections: [.asked(keys: [light])], highlights: [wake, asked]), at: at(0))

        buffer.rehighlight { text in [
            Highlight(range: text.range(of: "vein on")!, kind: .card, keys: [bane]),
            Highlight(range: text.range(of: "light")!, kind: .chip, keys: [light]),
            Highlight(range: text.range(of: "Rules")!, kind: .wake, keys: []),
        ] }

        let line = buffer.lines[0]
        #expect(line.id == 0)
        #expect(line.segment.detections == [.asked(keys: [light])])
        #expect(line.segment.highlights == [wake, asked, Highlight(range: text.range(of: "vein on")!, kind: .card, keys: [bane])])
    }

    @Test func rehighlightDropsTermsThatNoLongerMatch() {
        let text = "I cast fireball"
        let fireball = Highlight(range: text.range(of: "fireball")!, kind: .card, keys: [TermKey(category: .spell, name: "Fireball")])
        var buffer = TranscriptBuffer()
        buffer.append(ProcessedSegment(text: text, detections: [], highlights: [fireball]), at: at(0))
        buffer.rehighlight { _ in [] }
        #expect(buffer.lines[0].segment.highlights == [])
    }
}
