import Foundation

public struct APIReference: Decodable, Sendable {
    public let index: String
    public let name: String
}

public struct SourceDescribed: Decodable, Sendable {
    public let index: String
    public let name: String
    public let desc: [String]
}

public struct SourceSpell: Decodable, Sendable {
    public let index: String
    public let name: String
    public let desc: [String]
    public let higherLevel: [String]?
    public let range: String
    public let components: [String]
    public let material: String?
    public let ritual: Bool
    public let duration: String
    public let concentration: Bool
    public let castingTime: String
    public let level: Int
    public let school: APIReference
    public let classes: [APIReference]
}

public struct SourceEquipment: Decodable, Sendable {
    public struct Damage: Decodable, Sendable {
        public let damageDice: String
        public let damageType: APIReference
    }

    public struct Distance: Decodable, Sendable {
        public let normal: Int
        public let long: Int?
    }

    public struct ArmorClass: Decodable, Sendable {
        public let base: Int
        public let dexBonus: Bool
        public let maxBonus: Int?
    }

    public struct Cost: Decodable, Sendable {
        public let quantity: Int
        public let unit: String
    }

    public let index: String
    public let name: String
    public let equipmentCategory: APIReference
    public let weaponCategory: String?
    public let weaponRange: String?
    public let damage: Damage?
    public let twoHandedDamage: Damage?
    public let range: Distance?
    public let throwRange: Distance?
    public let properties: [APIReference]?
    public let special: [String]?
    public let armorCategory: String?
    public let armorClass: ArmorClass?
    public let strMinimum: Int?
    public let stealthDisadvantage: Bool?
    public let cost: Cost
    public let weight: Double?
}

public struct SourceMagicItem: Decodable, Sendable {
    public struct Rarity: Decodable, Sendable {
        public let name: String
    }

    public let index: String
    public let name: String
    public let rarity: Rarity
    public let variants: [APIReference]
    public let variant: Bool
    public let desc: [String]
}

public struct SourceFeature: Decodable, Sendable {
    public let index: String
    public let name: String
    public let level: Int
    public let `class`: APIReference
    public let desc: [String]
}

public struct SourceTrait: Decodable, Sendable {
    public let index: String
    public let name: String
    public let races: [APIReference]
    public let desc: [String]
}

public struct SourceFeat: Decodable, Sendable {
    public struct Prerequisite: Decodable, Sendable {
        public let abilityScore: APIReference
        public let minimumScore: Int
    }

    public let index: String
    public let name: String
    public let prerequisites: [Prerequisite]
    public let desc: [String]
}

public struct SourceRuleSection: Decodable, Sendable {
    public let index: String
    public let name: String
    public let desc: String
}

public struct SRDSource: Sendable {
    public var conditions: [SourceDescribed] = []
    public var spells: [SourceSpell] = []
    public var equipment: [SourceEquipment] = []
    public var magicItems: [SourceMagicItem] = []
    public var features: [SourceFeature] = []
    public var traits: [SourceTrait] = []
    public var weaponProperties: [SourceDescribed] = []
    public var feats: [SourceFeat] = []
    public var ruleSections: [SourceRuleSection] = []

    public init() {}

    public static func load(from directory: URL) throws -> SRDSource {
        func read<T: Decodable>(_ name: String) throws -> [T] {
            let url = directory.appendingPathComponent("5e-SRD-\(name).json")
            return try decoder.decode([T].self, from: Data(contentsOf: url))
        }
        var source = SRDSource()
        source.conditions = try read("Conditions")
        source.spells = try read("Spells")
        source.equipment = try read("Equipment")
        source.magicItems = try read("Magic-Items")
        source.features = try read("Features")
        source.traits = try read("Traits")
        source.weaponProperties = try read("Weapon-Properties")
        source.feats = try read("Feats")
        source.ruleSections = try read("Rule-Sections")
        return source
    }

    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()
}
