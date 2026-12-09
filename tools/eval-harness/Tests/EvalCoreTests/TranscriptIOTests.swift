import Foundation
import Testing
@testable import EvalCore

@Suite struct TranscriptIOTests {
    @Test func roundTripsSegmentsThroughJSONLines() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("transcript-\(UUID().uuidString).jsonl")
        defer { try? FileManager.default.removeItem(at: url) }
        let segments = [
            TranscriptSegment(start: 0, end: 1.32, text: "The goblin is blinded."),
            TranscriptSegment(start: 1.32, end: 3.96, text: "Rules, lawyer, look up the light spell."),
        ]

        try TranscriptIO.write(segments, to: url)

        #expect(try TranscriptIO.read(from: url) == segments)
        let lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n")
        #expect(lines.count == 2)
    }

    @Test func decodesTermsWithAndWithoutAliases() throws {
        let json = Data("""
        [{"name": "Blinded", "kind": "card", "aliases": ["blind"]},
         {"name": "Help", "kind": "chip"}]
        """.utf8)

        let terms = try JSONDecoder().decode([TermSpec].self, from: json)

        #expect(terms == [
            TermSpec(name: "Blinded", kind: .card, aliases: ["blind"]),
            TermSpec(name: "Help", kind: .chip),
        ])
        #expect(terms[0].phrases == ["Blinded", "blind"])
        #expect(terms[1].phrases == ["Help"])
    }

    @Test func decodesLabels() throws {
        let json = Data("""
        {"windowStart": 600, "windowEnd": 1500,
         "mentions": [{"time": 612.5, "term": "Fireball"}]}
        """.utf8)

        let labels = try JSONDecoder().decode(Labels.self, from: json)

        #expect(labels == Labels(windowStart: 600, windowEnd: 1500, mentions: [LabeledMention(time: 612.5, term: "Fireball")]))
    }
}
