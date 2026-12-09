import Feed
import Foundation
import Listening
import RulesContent
import TermMatcher
import Testing
@testable import LiveSession

/// The demo script through the real SRD pack, matcher, and feed: the spec's end-to-end pipeline test.
@MainActor
@Suite struct BundledPackPipelineTests {
    @Test func demoScriptThroughTheSRDPack() throws {
        let library = try ContentLibrary.bundled(at: Fixtures.bundledPackURL)
        let clock = TestClock()
        let session = SessionModel(library: library, engine: DrivenEngine(), now: { [clock] in clock.now }, sleep: { _ in })
        var detections: [[String]] = []
        for line in DemoScript.lines {
            session.handle(.finalized(line))
            let segment = try #require(session.transcript.lines.last?.segment)
            detections.append(segment.detections.map(describe))
            clock.advance(5)
        }

        #expect(detections == [
            ["heard chip action:dash", "heard card weapon:longsword"],
            ["heard card action:grapple+condition:grappled", "heard chip rule:advantage and disadvantage", "heard chip action:attack"],
            ["asked condition:stunned"],
            ["heard card spell:fireball", "heard card spell:eldritch blast"],
            ["heard chip action:dodge", "heard chip rule:bonus action"],
            [],
            ["asked action:dash"],
            ["heard card rule:concentration", "heard card spell:hold person"],
            ["notFound toll the dead spell"],
        ])
        #expect(session.feed.heard.first?.id == .notFound("toll the dead spell"))
        #expect(session.feed.selection == .notFound("toll the dead spell"))
    }

    @Test func bundledEntriesAreReachableByKey() throws {
        let library = try ContentLibrary.bundled(at: Fixtures.bundledPackURL)
        let fireball = try #require(library.entry(for: TermKey(category: .spell, name: "Fireball")))
        #expect(fireball.subtitle == "3rd-level evocation")
        let grapple = library.entries(for: [TermKey(category: .condition, name: "Grappled"), TermKey(category: .action, name: "Grapple")])
        #expect(grapple.map(\.name) == ["Grapple", "Grappled"])
    }

    func describe(_ detection: Detection) -> String {
        switch detection {
        case .heard(let keys, let size): "heard \(size.rawValue) " + keys.sorted().map(\.description).joined(separator: "+")
        case .asked(let keys): "asked " + keys.sorted().map(\.description).joined(separator: "+")
        case .notFound(let query): "notFound \(query)"
        }
    }
}
