import RulesContent
import TermMatcher

enum Fixtures {
    static let blinded = TermKey(category: .condition, name: "Blinded")
    static let stunned = TermKey(category: .condition, name: "Stunned")
    static let cureWounds = TermKey(category: .spell, name: "Cure Wounds")
    static let massCureWounds = TermKey(category: .spell, name: "Mass Cure Wounds")
    static let fireball = TermKey(category: .spell, name: "Fireball")
    static let eldritchBlast = TermKey(category: .spell, name: "Eldritch Blast")
    static let spiritualWeapon = TermKey(category: .spell, name: "Spiritual Weapon")
    static let lightSpell = TermKey(category: .spell, name: "Light")
    static let lightProperty = TermKey(category: .weaponProperty, name: "Light")
    static let help = TermKey(category: .action, name: "Help")
    static let search = TermKey(category: .action, name: "Search")

    static func term(_ name: String, _ category: TermCategory, _ size: DisplaySize, aliases: [String] = []) -> MatchableTerm {
        MatchableTerm.from(Entry(id: Normalizer.normalize(name), name: name, category: category, body: "Rules text.", aliases: aliases), displaySize: size)
    }

    static let index = PhraseIndex(terms: [
        term("Blinded", .condition, .card, aliases: ["blind"]),
        term("Stunned", .condition, .card),
        term("Cure Wounds", .spell, .card),
        term("Mass Cure Wounds", .spell, .card),
        term("Fireball", .spell, .card),
        term("Eldritch Blast", .spell, .card),
        term("Spiritual Weapon", .spell, .card),
        term("Light", .spell, .chip),
        term("Light", .weaponProperty, .chip),
        term("Help", .action, .chip),
        term("Search", .action, .chip),
    ])
}
