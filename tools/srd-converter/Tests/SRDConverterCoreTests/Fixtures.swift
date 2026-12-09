import Foundation
@testable import SRDConverterCore

func decode<T: Decodable>(_ json: String, as type: T.Type = T.self) throws -> T {
    try SRDSource.decoder.decode(T.self, from: Data(json.utf8))
}

enum Fixtures {
    static let fireball = """
    {"index": "fireball", "name": "Fireball", "desc": ["A bright streak.", "The fire spreads."],
     "higher_level": ["The damage increases by 1d6."], "range": "150 feet", "components": ["V", "S", "M"],
     "material": "A tiny ball of bat guano and sulfur.", "ritual": false, "duration": "Instantaneous",
     "concentration": false, "casting_time": "1 action", "level": 3,
     "school": {"index": "evocation", "name": "Evocation"},
     "classes": [{"index": "sorcerer", "name": "Sorcerer"}, {"index": "wizard", "name": "Wizard"}]}
    """

    static let light = """
    {"index": "light", "name": "Light", "desc": ["You touch one object."], "range": "Touch",
     "components": ["V", "M"], "material": "A firefly or phosphorescent moss.", "ritual": false,
     "duration": "1 hour", "concentration": false, "casting_time": "1 action", "level": 0,
     "school": {"index": "evocation", "name": "Evocation"}, "classes": [{"index": "bard", "name": "Bard"}]}
    """

    static let detectMagic = """
    {"index": "detect-magic", "name": "Detect Magic", "desc": ["You sense magic."], "range": "Self",
     "components": ["V", "S"], "ritual": true, "duration": "Up to 10 minutes", "concentration": true,
     "casting_time": "1 action", "level": 1, "school": {"index": "divination", "name": "Divination"},
     "classes": [{"index": "cleric", "name": "Cleric"}]}
    """

    static let versatile = """
    {"index": "versatile", "name": "Versatile", "desc": ["This weapon can be used with one or two hands.", "Second line."]}
    """

    static let thrown = """
    {"index": "thrown", "name": "Thrown", "desc": ["You can throw the weapon."]}
    """

    static let special = """
    {"index": "special", "name": "Special", "desc": ["Unusual rules apply."]}
    """

    static let monk = """
    {"index": "monk", "name": "Monk", "desc": ["Monks can use these."]}
    """

    static let longsword = """
    {"index": "longsword", "name": "Longsword", "equipment_category": {"index": "weapon", "name": "Weapon"},
     "weapon_category": "Martial", "weapon_range": "Melee",
     "damage": {"damage_dice": "1d8", "damage_type": {"index": "slashing", "name": "Slashing"}},
     "two_handed_damage": {"damage_dice": "1d10", "damage_type": {"index": "slashing", "name": "Slashing"}},
     "range": {"normal": 5}, "properties": [{"index": "versatile", "name": "Versatile"}],
     "cost": {"quantity": 15, "unit": "gp"}, "weight": 3}
    """

    static let dagger = """
    {"index": "dagger", "name": "Dagger", "equipment_category": {"index": "weapon", "name": "Weapon"},
     "weapon_category": "Simple", "weapon_range": "Melee",
     "damage": {"damage_dice": "1d4", "damage_type": {"index": "piercing", "name": "Piercing"}},
     "range": {"normal": 5}, "throw_range": {"normal": 20, "long": 60},
     "properties": [{"index": "thrown", "name": "Thrown"}], "cost": {"quantity": 2, "unit": "gp"}, "weight": 1}
    """

    static let net = """
    {"index": "net", "name": "Net", "equipment_category": {"index": "weapon", "name": "Weapon"},
     "weapon_category": "Martial", "weapon_range": "Ranged", "range": {"normal": 5},
     "throw_range": {"normal": 5, "long": 15},
     "properties": [{"index": "thrown", "name": "Thrown"}, {"index": "special", "name": "Special"}],
     "special": ["A Large or smaller creature hit by a net is restrained."], "cost": {"quantity": 1, "unit": "gp"}, "weight": 3}
    """

    static let club = """
    {"index": "club", "name": "Club", "equipment_category": {"index": "weapon", "name": "Weapon"},
     "weapon_category": "Simple", "weapon_range": "Melee",
     "damage": {"damage_dice": "1d4", "damage_type": {"index": "bludgeoning", "name": "Bludgeoning"}},
     "range": {"normal": 5}, "properties": [], "cost": {"quantity": 1, "unit": "sp"}, "weight": 2}
    """

    static let handCrossbow = """
    {"index": "crossbow-hand", "name": "Crossbow, hand", "equipment_category": {"index": "weapon", "name": "Weapon"},
     "weapon_category": "Martial", "weapon_range": "Ranged",
     "damage": {"damage_dice": "1d6", "damage_type": {"index": "piercing", "name": "Piercing"}},
     "range": {"normal": 30, "long": 120}, "properties": [], "cost": {"quantity": 75, "unit": "gp"}, "weight": 3}
    """

    static let chainMail = """
    {"index": "chain-mail", "name": "Chain Mail", "equipment_category": {"index": "armor", "name": "Armor"},
     "armor_category": "Heavy", "armor_class": {"base": 16, "dex_bonus": false}, "str_minimum": 13,
     "stealth_disadvantage": true, "cost": {"quantity": 75, "unit": "gp"}, "weight": 55}
    """

    static let leather = """
    {"index": "leather-armor", "name": "Leather Armor", "equipment_category": {"index": "armor", "name": "Armor"},
     "armor_category": "Light", "armor_class": {"base": 11, "dex_bonus": true}, "str_minimum": 0,
     "stealth_disadvantage": false, "cost": {"quantity": 10, "unit": "gp"}, "weight": 10}
    """

    static let hide = """
    {"index": "hide-armor", "name": "Hide Armor", "equipment_category": {"index": "armor", "name": "Armor"},
     "armor_category": "Medium", "armor_class": {"base": 12, "dex_bonus": true, "max_bonus": 2}, "str_minimum": 0,
     "stealth_disadvantage": false, "cost": {"quantity": 10, "unit": "gp"}, "weight": 12}
    """

    static let shield = """
    {"index": "shield", "name": "Shield", "equipment_category": {"index": "armor", "name": "Armor"},
     "armor_category": "Shield", "armor_class": {"base": 2, "dex_bonus": false}, "str_minimum": 0,
     "stealth_disadvantage": false, "cost": {"quantity": 10, "unit": "gp"}, "weight": 6}
    """

    static let potion = """
    {"index": "potion-of-healing", "name": "Potion of Healing", "rarity": {"name": "Varies"},
     "variants": [{"index": "potion-of-healing-greater", "name": "Potion of Greater Healing"},
                  {"index": "potion-of-healing-plus", "name": "Potion +1"},
                  {"index": "potion-of-healing-comma", "name": "Potion, odd"}],
     "variant": false, "desc": ["Potion, varies", "You regain hit points.", "| a | b |", "|---|---|"]}
    """

    static let greaterPotion = """
    {"index": "potion-of-healing-greater", "name": "Potion of Greater Healing", "rarity": {"name": "Uncommon"},
     "variants": [], "variant": true, "desc": ["Potion, uncommon", "You regain more hit points."]}
    """

    static let plainItem = """
    {"index": "driftglobe", "name": "Driftglobe", "rarity": {"name": "Uncommon"}, "variants": [], "variant": false,
     "desc": ["This small sphere glows."]}
    """

    static let grappler = """
    {"index": "grappler", "name": "Grappler",
     "prerequisites": [{"ability_score": {"index": "str", "name": "STR"}, "minimum_score": 13}],
     "desc": ["You hold your own.", "- You have advantage.", "- You can pin."]}
    """

    static let blinded = """
    {"index": "blinded", "name": "Blinded", "desc": ["- Can't see.", "- Attacks have disadvantage."]}
    """

    static let features = """
    [
      {"index": "channel-divinity-1-rest", "name": "Channel Divinity (1/rest)", "level": 2,
       "class": {"index": "cleric", "name": "Cleric"}, "desc": ["Cleric channels."]},
      {"index": "channel-divinity", "name": "Channel Divinity", "level": 3,
       "class": {"index": "paladin", "name": "Paladin"}, "desc": ["Paladin channels."]},
      {"index": "rage", "name": "Rage", "level": 1,
       "class": {"index": "barbarian", "name": "Barbarian"}, "desc": ["You rage.", "Twice."]}
    ]
    """

    static let traits = """
    [
      {"index": "darkvision", "name": "Darkvision", "races": [{"index": "dwarf", "name": "Dwarf"}, {"index": "elf", "name": "Elf"}],
       "desc": ["You see in the dark."]}
    ]
    """

    static let ruleSections = """
    [
      {"index": "actions-in-combat", "name": "Actions in Combat",
       "desc": "## Actions in Combat\\n\\nIntro.\\n\\n### Dash\\n\\nYou move more.\\n\\n### Dodge\\n\\nYou dodge."}
    ]
    """

    static func source() throws -> SRDSource {
        var source = SRDSource()
        source.conditions = [try decode(Fixtures.blinded)]
        source.spells = [try decode(Fixtures.fireball), try decode(Fixtures.light)]
        source.equipment = [
            try decode(Fixtures.longsword), try decode(Fixtures.dagger), try decode(Fixtures.handCrossbow),
            try decode(Fixtures.chainMail), try decode(Fixtures.shield),
        ]
        source.magicItems = [try decode(Fixtures.potion), try decode(Fixtures.greaterPotion)]
        source.weaponProperties = [try decode(Fixtures.versatile), try decode(Fixtures.thrown), try decode(Fixtures.monk)]
        source.feats = [try decode(Fixtures.grappler)]
        source.features = try decode(Fixtures.features)
        source.traits = try decode(Fixtures.traits)
        source.ruleSections = try decode(Fixtures.ruleSections)
        return source
    }
}
