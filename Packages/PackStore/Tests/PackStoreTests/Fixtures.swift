import Foundation
import RulesContent

enum Fixtures {
    static let fireball = Entry(
        id: "fireball",
        name: "Fireball",
        category: .spell,
        body: "A bright streak flashes from your pointing finger and blossoms into an explosion of flame.",
        subtitle: "3rd-level evocation",
        aliases: ["fire ball"],
        displaySize: .card,
        facts: [Fact(label: "Range", value: "150 feet"), Fact(label: "Save", value: "Dexterity")],
        source: "Test source"
    )
    static let fireBolt = Entry(id: "fire-bolt", name: "Fire Bolt", category: .spell, body: "You hurl a mote of fire.")
    static let grappled = Entry(id: "grappled", name: "Grappled", category: .condition, body: "A grappled creature's speed becomes 0.")
    static let grapple = Entry(id: "grapple", name: "Grapple", category: .action, body: "Use the Attack action to make a special melee attack, a grapple.")
    static let lightSpell = Entry(id: "light", name: "Light", category: .spell, body: "You touch one object, and it sheds bright light.")
    static let melfsArrow = Entry(id: "melfs-acid-arrow", name: "Melf's Acid Arrow", category: .spell, body: "A shimmering green arrow streaks toward a target.", aliases: ["acid arrow"])
    static let blinded = Entry(id: "blinded", name: "Blinded", category: .condition, body: "A blinded creature can't see.", aliases: ["blindness"])
    static let tollTheDead = Entry(id: "toll-the-dead", name: "Toll the Dead", category: .spell, body: "You point at one creature and the sound of a dolorous bell fills the air.")

    static func pack(_ id: String, version: Int = 1, name: String? = nil, entries: [Entry]) -> Pack {
        Pack(id: id, name: name ?? id.capitalized, author: "Tester", version: version, ruleset: "5e-2014", license: "Free to use.", entries: entries)
    }

    /// Sorted keys, so encoding the same pack twice gives the same bytes.
    static func data(_ pack: Pack) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try! encoder.encode(pack)
    }

    static var bundledPackURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../../../content/srd-5.1.json")
            .standardizedFileURL
    }
}
