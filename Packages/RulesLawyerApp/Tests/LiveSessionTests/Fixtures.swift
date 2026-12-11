import Foundation
import RulesContent
@testable import LiveSession

enum Fixtures {
    static let fireball = TermKey(category: .spell, name: "Fireball")
    static let eldritchBlast = TermKey(category: .spell, name: "Eldritch Blast")
    static let lightSpell = TermKey(category: .spell, name: "Light")
    static let stunned = TermKey(category: .condition, name: "Stunned")

    static let pack = Pack(id: "test", name: "Test", version: 1, ruleset: "5e-2014", entries: [
        Entry(id: "fireball", name: "Fireball", category: .spell, body: "Boom.", displaySize: .card),
        Entry(id: "eldritch-blast", name: "Eldritch Blast", category: .spell, body: "Zap.", aliases: ["eldridge blast"], displaySize: .card),
        Entry(id: "light", name: "Light", category: .spell, body: "Glow.", displaySize: .chip),
        Entry(id: "stunned", name: "Stunned", category: .condition, body: "Dazed.", displaySize: .card),
    ])

    static let library = ContentLibrary(packs: [pack], corrections: [])

    static let start = Date(timeIntervalSinceReferenceDate: 1_000_000)

    static var bundledPackURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../../../content/srd-5.1.json")
            .standardizedFileURL
    }
}

/// A clock the tests move by hand.
@MainActor
final class TestClock {
    var now = Fixtures.start

    func advance(_ seconds: TimeInterval) {
        now += seconds
    }
}
