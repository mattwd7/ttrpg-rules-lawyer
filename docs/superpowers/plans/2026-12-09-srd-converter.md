# SRD Converter Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build `tools/srd-converter`, a macOS command-line tool that turns the SRD 5.1 data from 5e-database plus a hand-curated overlay into the bundled pack `content/srd-5.1.json`: 740 entries across every content category, with aliases, display sizes, and the CC-BY-4.0 attribution.

**Architecture:** A standalone Swift package at `tools/srd-converter` that depends on the core package's `RulesContent` library, so it emits exactly the app's `Pack` and `Entry` types and checks its own output with the app's `PackValidator`.
- **`SRDConverterCore`** (library, all the logic, fully tested):
  - `Source.swift` decodes the 5e-database files.
  - `Markdown.swift` reshapes source text into the app's Markdown subset.
  - `Convert.swift` maps one source record to one `Entry`.
  - `Curated.swift` builds the overlay-selected class features, species traits, and rule sections.
  - `PackBuilder.swift` merges everything, applies the overlay, checks it, and sorts.
- **`SRDConverter`** (executable `srd-converter`): a thin ArgumentParser wrapper that reads files, writes the pack, and prints counts.
- **`overlay.json`** holds all curation (everyday words, size overrides, aliases, exclusions, selections), so regenerating never loses it.

**Tech Stack:** Swift 6.4 (Xcode 27.2), Swift Package Manager, Swift Testing, swift-argument-parser 1.5+. Source data: [5e-bits/5e-database](https://github.com/5e-bits/5e-database) at commit `a6212beb4b278917c2cff41c2b04c4ef4f3e0d6f`, files `src/2014/en/5e-SRD-*.json`.

**Depends on:** the [core logic plan](2026-12-08-core-logic.md), Tasks 1 to 3 at minimum (`RulesContent`: `Entry`, `Pack`, `Normalizer`, `TermKey`, `PackValidator`, `DisplaySizeResolver`). Execute that plan first.

**Verified:** every file block in this plan was extracted into a scratch copy alongside the core package and built with Xcode 27.2. All 35 tests pass with no warnings, the real source data converts to 740 entries, and two runs produce byte-identical output (last verified 2026-12-09).

**Spec:** [`docs/superpowers/specs/2026-12-08-rules-lawyer-v1-design.md`](../specs/2026-12-08-rules-lawyer-v1-design.md), sections "Content model and packs" and "Tools outside the app." Build order step 1 in [`docs/superpowers/specs/2026-12-09-live-transcript-design.md`](../specs/2026-12-09-live-transcript-design.md#build-order-and-game-day-line).

## Global Constraints

- Platform: `.macOS("26.0")` only; swift-tools-version 6.0 (Swift 6 language mode). The converter never ships in the app; only its output does.
- **Licensing:**
  - The SRD 5.1 text is used under CC-BY-4.0. The pack's `license` field carries the exact attribution statement from the SRD, a note of changes, and the 5e-database MIT credit (Copyright (c) 2018-2020 Adrian Padua, Christopher Ward).
  - The pack `author` is `"System Reference Document 5.1"`. Never put a Wizards of the Coast trademark in names, authors, or branding beyond the required attribution sentence.
- **Source data:** downloaded by `fetch-source.sh` from the pinned commit into `tools/srd-converter/source/`, which is git-ignored and never committed. Changing the commit is a deliberate edit to the script.
- **Output:** `content/srd-5.1.json`, pretty-printed with sorted keys, so diffs are reviewable and two runs are byte-identical. It is committed. The app bundles it from that path in build step 3.
- **Pack identity:** `id` `"srd-5.1"`, `name` `"SRD 5.1"`, `ruleset` `"5e-2014"`, `version` from `--version` (default 1). Bump the version whenever the output changes.
- **Entry IDs:** `<category>.<5e-database index>` (for example `spell.fireball`, `weapon.crossbow-hand`). Merged class features use `classFeature.<slug of name>`. Rule-section entries take their ID from the overlay. IDs must stay stable; mutes and pins use the term key (category plus normalized name), so renaming an entry also resets its mutes.
- **What's included:**
  - Every condition, spell, weapon, armor, weapon property, and feat.
  - Every magic item except variants (`variant: true`); a parent item gets its variants' names as aliases.
  - Only the overlay-selected class features, species traits, actions, and rules.
  - `weaponProperty.monk` is excluded.
- **Display size:** the overlay override wins; otherwise conditions are always `card`; otherwise `DisplaySizeResolver` with the overlay's everyday words.
- **Body text** uses the app's Markdown subset: paragraphs, bold, italic, lists, and tables. Headings become bold lines. Odd capitalization in the source (for example "dexterity saving throw," "close--quarters") is left as-is.
- **The build fails** (non-zero exit with a plain message) on: an overlay ID that isn't in the pack, a missing source item or section heading, two entries with the same term key, or a pack `PackValidator` rejects.
- Commit messages: imperative mood, subject under 50 characters, no trailers.
- **Swift Testing gotcha:** `#require` and `#expect` can't wrap a call to a `mutating` method. Store the result in a `let` first.

## File Structure

| Path | Responsibility |
|---|---|
| `tools/srd-converter/Package.swift` | Manifest |
| `tools/srd-converter/fetch-source.sh` | Downloads the pinned source files |
| `tools/srd-converter/overlay.json` | All curation |
| `tools/srd-converter/README.md` | How to regenerate |
| `Sources/SRDConverterCore/Markdown.swift` | Joining source lines and extracting rule sections |
| `Sources/SRDConverterCore/Source.swift` | Decodable 5e-database models and `SRDSource.load` |
| `Sources/SRDConverterCore/Convert.swift` | One source record to one `Entry` |
| `Sources/SRDConverterCore/Overlay.swift` | The overlay model |
| `Sources/SRDConverterCore/Curated.swift` | `ConversionError`, class features, species traits, rule sections |
| `Sources/SRDConverterCore/PackBuilder.swift` | Assembling, checking, sorting, and encoding the pack |
| `Sources/SRDConverter/SRDConverter.swift` | The command-line entry point |
| `Tests/SRDConverterCoreTests/Fixtures.swift` | Small inline JSON records shaped like the real data |
| `content/srd-5.1.json` | The generated pack (committed) |

`Sources/…` and `Tests/…` paths are relative to `tools/srd-converter/`. Commands run from the repository root.

---

### Task 1: Package scaffold and Markdown helpers

**Files:**
- Create: `tools/srd-converter/Package.swift`
- Create: `tools/srd-converter/Sources/SRDConverterCore/Markdown.swift`
- Test: `tools/srd-converter/Tests/SRDConverterCoreTests/MarkdownTests.swift`
- Modify: `.gitignore`

**Interfaces:**
- Produces:
  - `Markdown.join(_ lines: [String]) -> String`: trims each line and skips blank ones. Consecutive list or table lines (`- `, `* `, `|`) are joined with one newline; everything else is separated by a blank line. Heading lines become `**text**`.
  - `Markdown.section(_ markdown: String, heading: String) -> String?`: the text under the first heading with that exact text, up to the next heading of the same or higher level. Inner headings become bold lines, and lines wrapped inside a paragraph are rejoined with a space. Returns `nil` if the heading is missing or its section is empty.

- [ ] **Step 1: Confirm the core package is in place**

Run: `swift test --package-path Packages/RulesLawyerCore --filter PackValidatorTests`
Expected: the tests pass. If the package doesn't exist, stop: the core logic plan must be executed first.

- [ ] **Step 2: Create the manifest**

The executable target and ArgumentParser are added in Task 5.

**File: `tools/srd-converter/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SRDConverter",
    platforms: [.macOS("26.0")],
    dependencies: [
        .package(path: "../../Packages/RulesLawyerCore"),
    ],
    targets: [
        .target(
            name: "SRDConverterCore",
            dependencies: [.product(name: "RulesContent", package: "RulesLawyerCore")]
        ),
        .testTarget(
            name: "SRDConverterCoreTests",
            dependencies: ["SRDConverterCore", .product(name: "RulesContent", package: "RulesLawyerCore")]
        ),
    ]
)
```

- [ ] **Step 3: Ignore the downloaded source data**

Run: `printf 'tools/srd-converter/source/\n' >> .gitignore`

- [ ] **Step 4: Write the failing tests**

**File: `tools/srd-converter/Tests/SRDConverterCoreTests/MarkdownTests.swift`**
```swift
import Testing
@testable import SRDConverterCore

struct MarkdownTests {
    @Test func joinsParagraphsWithBlankLines() {
        #expect(Markdown.join(["First.", "Second."]) == "First.\n\nSecond.")
    }

    @Test func keepsListAndTableLinesTogether() {
        let joined = Markdown.join(["Intro.", "- one", "- two", "| a | b |", "|---|---|", "After."])
        #expect(joined == "Intro.\n\n- one\n- two\n| a | b |\n|---|---|\n\nAfter.")
    }

    @Test func headingLinesBecomeBold() {
        #expect(Markdown.join(["Intro.", "##### Statistics", "| a |"]) == "Intro.\n\n**Statistics**\n\n| a |")
    }

    @Test func skipsBlankLines() {
        #expect(Markdown.join(["One.", "  ", "", "Two."]) == "One.\n\nTwo.")
    }

    @Test func extractsSectionUntilNextSameLevelHeading() throws {
        let source = """
        ## Combat
        Intro.
        ### Dash
        You move.

        Twice.
        ### Dodge
        You dodge.
        """
        let dash = try #require(Markdown.section(source, heading: "Dash"))
        #expect(dash == "You move.\n\nTwice.")
    }

    @Test func turnsInnerHeadingsIntoBold() throws {
        let source = """
        ## Damage
        Intro.
        ### Death Saving Throws
        Roll a d20.
        #### Rolling 1 or 20
        Special.
        ### Instant Death
        Gone.
        """
        let saves = try #require(Markdown.section(source, heading: "Death Saving Throws"))
        #expect(saves == "Roll a d20.\n\n**Rolling 1 or 20**\n\nSpecial.")
    }

    @Test func reflowsWrappedLinesInsideAParagraph() throws {
        let source = """
        ### Grappling
        Contested by your Strength
        (Athletics) check.

        - first
        - second
        """
        let grappling = try #require(Markdown.section(source, heading: "Grappling"))
        #expect(grappling == "Contested by your Strength (Athletics) check.\n\n- first\n- second")
    }

    @Test func missingOrEmptySectionIsNil() {
        #expect(Markdown.section("## A\n### B\n### C\nText.", heading: "Missing") == nil)
        #expect(Markdown.section("## A\n### B\n### C\nText.", heading: "B") == nil)
    }
}
```

- [ ] **Step 5: Run the tests to verify they fail**

Run: `swift test --package-path tools/srd-converter`
Expected: the build fails with "cannot find 'Markdown' in scope."

- [ ] **Step 6: Implement the helpers**

**File: `tools/srd-converter/Sources/SRDConverterCore/Markdown.swift`**
```swift
import Foundation

public enum Markdown {
    public static func join(_ lines: [String]) -> String {
        var result = ""
        var previousWasBlockLine = false
        for raw in lines {
            var line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            if let text = headingText(line) { line = "**\(text)**" }
            let isBlockLine = isListOrTableLine(line)
            if !result.isEmpty {
                result += isBlockLine && previousWasBlockLine ? "\n" : "\n\n"
            }
            result += line
            previousWasBlockLine = isBlockLine
        }
        return result
    }

    public static func section(_ markdown: String, heading: String) -> String? {
        let lines = markdown.components(separatedBy: "\n")
        guard let start = lines.firstIndex(where: { headingText($0) == heading }), let level = headingLevel(lines[start]) else {
            return nil
        }
        var body: [String] = []
        var continuesParagraph = false
        for raw in lines[(start + 1)...] {
            if let next = headingLevel(raw), next <= level { break }
            let line = raw.trimmingCharacters(in: .whitespaces)
            if let text = headingText(line) {
                body.append("**\(text)**")
                continuesParagraph = false
            } else if line.isEmpty {
                continuesParagraph = false
            } else if continuesParagraph, !isListOrTableLine(line), let last = body.popLast() {
                body.append(last + " " + line)
            } else {
                body.append(line)
                continuesParagraph = !isListOrTableLine(line)
            }
        }
        let text = join(body)
        return text.isEmpty ? nil : text
    }

    static func isListOrTableLine(_ line: String) -> Bool {
        line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("|")
    }

    static func headingLevel(_ line: String) -> Int? {
        let hashes = line.prefix { $0 == "#" }.count
        guard hashes > 0, line.dropFirst(hashes).first == " " else { return nil }
        return hashes
    }

    static func headingText(_ line: String) -> String? {
        guard let level = headingLevel(line) else { return nil }
        return line.dropFirst(level).trimmingCharacters(in: .whitespaces)
    }
}
```

- [ ] **Step 7: Run the tests to verify they pass**

Run: `swift test --package-path tools/srd-converter`
Expected: 8 tests pass.

- [ ] **Step 8: Commit**

```bash
git add .gitignore tools/srd-converter
git commit -m "Add SRD converter package and Markdown helpers"
```

---

### Task 2: Source models and single-record conversion

**Files:**
- Create: `tools/srd-converter/Sources/SRDConverterCore/Source.swift`
- Create: `tools/srd-converter/Sources/SRDConverterCore/Convert.swift`
- Test: `tools/srd-converter/Tests/SRDConverterCoreTests/Fixtures.swift`
- Test: `tools/srd-converter/Tests/SRDConverterCoreTests/ConvertTests.swift`

**Interfaces:**
- Consumes: `Entry`, `Fact`, `TermCategory` from `RulesContent`; `Markdown.join`.
- Produces:
  - Decodable source models, decoded with `.convertFromSnakeCase`: `APIReference`, `SourceDescribed` (conditions and weapon properties), `SourceSpell`, `SourceEquipment`, `SourceMagicItem`, `SourceFeature`, `SourceTrait`, `SourceFeat`, `SourceRuleSection`.
  - `SRDSource` holding one array per file, with `static func load(from directory: URL) throws -> SRDSource` and `static let decoder`.
  - `Convert.id(_:_:)`, plus `condition`, `weaponProperty`, `feat`, `spell`, `weapon(_:properties:)`, `armor`, and `magicItem`, each returning an `Entry` with no display size and no source (`PackBuilder` sets both).
- Conversion rules:
  - **Spell:** subtitle "Evocation cantrip" or "3rd-level evocation", plus " (ritual)". Facts: casting time, range, components with the material in parentheses, duration ("Concentration, up to 1 minute" when concentration), and classes. "At Higher Levels" is a bold-led final paragraph.
  - **Weapon:** subtitle like "Martial melee weapon". Facts: damage, properties (with versatile dice, thrown range, and ammunition range), cost, and weight. Body: the special rules, then one bullet per property with its first description line.
  - **Armor:** the AC fact reads "16", "11 + Dex modifier", "12 + Dex modifier (max 2)", or "+2" for a shield. Strength and stealth facts appear only when they apply. The body is composed sentences, because the source has no description.
  - **Magic item:** when there's more than one description line, the first line ("Potion, varies") is the subtitle; otherwise the rarity is. Variant names without "+" or "," become aliases.

- [ ] **Step 1: Write the shared fixtures**

`Fixtures.source()` is used by Task 4.

**File: `tools/srd-converter/Tests/SRDConverterCoreTests/Fixtures.swift`**
```swift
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
```

- [ ] **Step 2: Write the failing tests**

**File: `tools/srd-converter/Tests/SRDConverterCoreTests/ConvertTests.swift`**
```swift
import RulesContent
import Testing
@testable import SRDConverterCore

struct ConvertTests {
    @Test func spellHasSubtitleFactsAndHigherLevels() throws {
        let entry = Convert.spell(try decode(Fixtures.fireball))
        #expect(entry.id == "spell.fireball")
        #expect(entry.subtitle == "3rd-level evocation")
        #expect(entry.facts == [
            Fact(label: "Casting time", value: "1 action"),
            Fact(label: "Range", value: "150 feet"),
            Fact(label: "Components", value: "V, S, M (a tiny ball of bat guano and sulfur)"),
            Fact(label: "Duration", value: "Instantaneous"),
            Fact(label: "Classes", value: "Sorcerer, Wizard"),
        ])
        #expect(entry.body == "A bright streak.\n\nThe fire spreads.\n\n**At Higher Levels.** The damage increases by 1d6.")
    }

    @Test func cantripSubtitleNamesTheSchool() throws {
        let entry = Convert.spell(try decode(Fixtures.light))
        #expect(entry.subtitle == "Evocation cantrip")
        #expect(entry.body == "You touch one object.")
    }

    @Test func ritualAndConcentrationAreShown() throws {
        let entry = Convert.spell(try decode(Fixtures.detectMagic))
        #expect(entry.subtitle == "1st-level divination (ritual)")
        #expect(entry.facts.first { $0.label == "Duration" }?.value == "Concentration, up to 10 minutes")
        #expect(entry.facts.first { $0.label == "Components" }?.value == "V, S")
    }

    static let properties: [String: SourceDescribed] = {
        let list: [SourceDescribed] = [
            try! decode(Fixtures.versatile), try! decode(Fixtures.thrown), try! decode(Fixtures.special),
        ]
        return Dictionary(uniqueKeysWithValues: list.map { ($0.index, $0) })
    }()

    @Test func weaponShowsDamageAndVersatileDice() throws {
        let entry = Convert.weapon(try decode(Fixtures.longsword), properties: Self.properties)
        #expect(entry.id == "weapon.longsword")
        #expect(entry.subtitle == "Martial melee weapon")
        #expect(entry.facts == [
            Fact(label: "Damage", value: "1d8 slashing"),
            Fact(label: "Properties", value: "Versatile (1d10)"),
            Fact(label: "Cost", value: "15 gp"),
            Fact(label: "Weight", value: "3 lb."),
        ])
        #expect(entry.body == "- **Versatile.** This weapon can be used with one or two hands.")
    }

    @Test func thrownWeaponShowsItsRange() throws {
        let entry = Convert.weapon(try decode(Fixtures.dagger), properties: Self.properties)
        #expect(entry.facts.first { $0.label == "Properties" }?.value == "Thrown (range 20/60)")
    }

    @Test func specialWeaponPutsItsRulesFirst() throws {
        let entry = Convert.weapon(try decode(Fixtures.net), properties: Self.properties)
        #expect(entry.subtitle == "Martial ranged weapon")
        #expect(entry.facts.first?.label == "Properties")
        #expect(entry.body == """
        A Large or smaller creature hit by a net is restrained.

        - **Thrown.** You can throw the weapon.
        - **Special.** Unusual rules apply.
        """)
    }

    @Test func weaponWithoutPropertiesStillHasABody() throws {
        let entry = Convert.weapon(try decode(Fixtures.club), properties: Self.properties)
        #expect(entry.facts.first { $0.label == "Properties" }?.value == "None")
        #expect(entry.body == "A simple melee weapon with no special properties.")
    }

    @Test func heavyArmorListsStrengthAndStealth() throws {
        let entry = Convert.armor(try decode(Fixtures.chainMail))
        #expect(entry.id == "armor.chain-mail")
        #expect(entry.subtitle == "Heavy armor")
        #expect(entry.facts == [
            Fact(label: "Armor class", value: "16"),
            Fact(label: "Strength", value: "Str 13"),
            Fact(label: "Stealth", value: "Disadvantage"),
            Fact(label: "Cost", value: "75 gp"),
            Fact(label: "Weight", value: "55 lb."),
        ])
        #expect(entry.body.contains("If your Strength score is lower than 13"))
    }

    @Test func lightMediumAndShieldArmorClass() throws {
        let leather = Convert.armor(try decode(Fixtures.leather))
        let hide = Convert.armor(try decode(Fixtures.hide))
        let shield = Convert.armor(try decode(Fixtures.shield))
        #expect(leather.facts.first?.value == "11 + Dex modifier")
        #expect(hide.facts.first?.value == "12 + Dex modifier (max 2)")
        #expect(hide.subtitle == "Medium armor")
        #expect(shield.facts.first?.value == "+2")
        #expect(shield.subtitle == "Shield")
    }

    @Test func magicItemUsesTypeLineAsSubtitleAndVariantsAsAliases() throws {
        let entry = Convert.magicItem(try decode(Fixtures.potion))
        #expect(entry.subtitle == "Potion, varies")
        #expect(entry.body == "You regain hit points.\n\n| a | b |\n|---|---|")
        #expect(entry.aliases == ["Potion of Greater Healing"])
    }

    @Test func magicItemWithOneLineUsesRarity() throws {
        let entry = Convert.magicItem(try decode(Fixtures.plainItem))
        #expect(entry.subtitle == "Uncommon")
        #expect(entry.body == "This small sphere glows.")
    }

    @Test func conditionFeatAndProperty() throws {
        let condition = Convert.condition(try decode(Fixtures.blinded))
        #expect(condition.subtitle == "Condition")
        #expect(condition.body == "- Can't see.\n- Attacks have disadvantage.")

        let feat = Convert.feat(try decode(Fixtures.grappler))
        #expect(feat.facts == [Fact(label: "Prerequisite", value: "Strength 13")])
        #expect(feat.body == "You hold your own.\n\n- You have advantage.\n- You can pin.")

        let property = Convert.weaponProperty(try decode(Fixtures.versatile))
        #expect(property.id == "weaponProperty.versatile")
        #expect(property.subtitle == "Weapon property")
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path tools/srd-converter`
Expected: the build fails with "cannot find 'SRDSource' in scope" and "cannot find 'Convert' in scope."

- [ ] **Step 4: Implement the source models**

**File: `tools/srd-converter/Sources/SRDConverterCore/Source.swift`**
```swift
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
```

- [ ] **Step 5: Implement the conversions**

**File: `tools/srd-converter/Sources/SRDConverterCore/Convert.swift`**
```swift
import Foundation
import RulesContent

public enum Convert {
    public static func id(_ category: TermCategory, _ index: String) -> String {
        "\(category.rawValue).\(index)"
    }

    public static func condition(_ source: SourceDescribed) -> Entry {
        Entry(id: id(.condition, source.index), name: source.name, category: .condition, body: Markdown.join(source.desc), subtitle: "Condition")
    }

    public static func weaponProperty(_ source: SourceDescribed) -> Entry {
        Entry(id: id(.weaponProperty, source.index), name: source.name, category: .weaponProperty, body: Markdown.join(source.desc), subtitle: "Weapon property")
    }

    public static func feat(_ source: SourceFeat) -> Entry {
        let prerequisites = source.prerequisites.map { "\(abilityName($0.abilityScore.name)) \($0.minimumScore)" }
        return Entry(
            id: id(.feat, source.index),
            name: source.name,
            category: .feat,
            body: Markdown.join(source.desc),
            subtitle: "Feat",
            facts: prerequisites.isEmpty ? [] : [Fact(label: "Prerequisite", value: prerequisites.joined(separator: ", "))]
        )
    }

    public static func spell(_ source: SourceSpell) -> Entry {
        var subtitle = source.level == 0
            ? "\(source.school.name) cantrip"
            : "\(ordinal(source.level))-level \(source.school.name.lowercased())"
        if source.ritual { subtitle += " (ritual)" }

        var components = source.components.joined(separator: ", ")
        if let material = source.material?.trimmingCharacters(in: .whitespaces), !material.isEmpty {
            components += " (\(lowercasedFirst(material.hasSuffix(".") ? String(material.dropLast()) : material)))"
        }
        let duration = source.concentration ? "Concentration, \(lowercasedFirst(source.duration))" : source.duration

        var body = Markdown.join(source.desc)
        if let higher = source.higherLevel, !higher.isEmpty {
            body += "\n\n**At Higher Levels.** " + higher.joined(separator: " ")
        }
        return Entry(
            id: id(.spell, source.index),
            name: source.name,
            category: .spell,
            body: body,
            subtitle: subtitle,
            facts: [
                Fact(label: "Casting time", value: source.castingTime),
                Fact(label: "Range", value: source.range),
                Fact(label: "Components", value: components),
                Fact(label: "Duration", value: duration),
                Fact(label: "Classes", value: source.classes.map(\.name).joined(separator: ", ")),
            ]
        )
    }

    public static func weapon(_ source: SourceEquipment, properties: [String: SourceDescribed]) -> Entry {
        let subtitle = "\(source.weaponCategory ?? "Simple") \((source.weaponRange ?? "melee").lowercased()) weapon"
        let propertyLabels = (source.properties ?? []).map { property -> String in
            switch property.index {
            case "versatile": source.twoHandedDamage.map { "\(property.name) (\($0.damageDice))" } ?? property.name
            case "thrown": source.throwRange.map { "\(property.name) (range \(distance($0)))" } ?? property.name
            case "ammunition": source.range.map { "\(property.name) (range \(distance($0)))" } ?? property.name
            default: property.name
            }
        }

        var facts: [Fact] = []
        if let damage = source.damage {
            facts.append(Fact(label: "Damage", value: "\(damage.damageDice) \(damage.damageType.name.lowercased())"))
        }
        facts.append(Fact(label: "Properties", value: propertyLabels.isEmpty ? "None" : propertyLabels.joined(separator: ", ")))
        facts += costAndWeight(source)

        var paragraphs: [String] = []
        if let special = source.special, !special.isEmpty { paragraphs.append(Markdown.join(special)) }
        let definitions = (source.properties ?? []).compactMap { property -> String? in
            guard let first = properties[property.index]?.desc.first else { return nil }
            return "- **\(property.name).** \(first)"
        }
        if !definitions.isEmpty { paragraphs.append(definitions.joined(separator: "\n")) }
        if paragraphs.isEmpty { paragraphs.append("A \(subtitle.lowercased()) with no special properties.") }

        return Entry(id: id(.weapon, source.index), name: source.name, category: .weapon, body: paragraphs.joined(separator: "\n\n"), subtitle: subtitle, facts: facts)
    }

    public static func armor(_ source: SourceEquipment) -> Entry {
        let category = source.armorCategory ?? "Light"
        let isShield = category == "Shield"
        var facts: [Fact] = []
        if let armorClass = source.armorClass {
            let value: String
            if isShield {
                value = "+\(armorClass.base)"
            } else if !armorClass.dexBonus {
                value = "\(armorClass.base)"
            } else if let max = armorClass.maxBonus {
                value = "\(armorClass.base) + Dex modifier (max \(max))"
            } else {
                value = "\(armorClass.base) + Dex modifier"
            }
            facts.append(Fact(label: "Armor class", value: value))
        }
        if let strength = source.strMinimum, strength > 0 {
            facts.append(Fact(label: "Strength", value: "Str \(strength)"))
        }
        if source.stealthDisadvantage == true {
            facts.append(Fact(label: "Stealth", value: "Disadvantage"))
        }
        facts += costAndWeight(source)

        var sentences: [String] = []
        switch category {
        case "Shield": sentences.append("Wielding a shield increases your Armor Class by 2. You can benefit from only one shield at a time.")
        case "Heavy": sentences.append("Heavy armor. Your Dexterity modifier doesn't affect your Armor Class.")
        case "Medium": sentences.append("Medium armor. Add your Dexterity modifier, to a maximum of +\(source.armorClass?.maxBonus ?? 2), to your Armor Class.")
        default: sentences.append("Light armor. Add your full Dexterity modifier to your Armor Class.")
        }
        if let strength = source.strMinimum, strength > 0 {
            sentences.append("If your Strength score is lower than \(strength), your speed is reduced by 10 feet.")
        }
        if source.stealthDisadvantage == true {
            sentences.append("You have disadvantage on Dexterity (Stealth) checks while wearing it.")
        }
        return Entry(
            id: id(.armor, source.index),
            name: source.name,
            category: .armor,
            body: sentences.joined(separator: " "),
            subtitle: isShield ? "Shield" : "\(category) armor",
            facts: facts
        )
    }

    public static func magicItem(_ source: SourceMagicItem) -> Entry {
        let hasTypeLine = source.desc.count > 1
        let aliases = source.variants.map(\.name).filter { !$0.contains("+") && !$0.contains(",") }
        return Entry(
            id: id(.magicItem, source.index),
            name: source.name,
            category: .magicItem,
            body: Markdown.join(hasTypeLine ? Array(source.desc.dropFirst()) : source.desc),
            subtitle: hasTypeLine ? source.desc[0] : source.rarity.name,
            aliases: aliases
        )
    }

    static func costAndWeight(_ source: SourceEquipment) -> [Fact] {
        var facts = [Fact(label: "Cost", value: "\(source.cost.quantity) \(source.cost.unit)")]
        if let weight = source.weight, weight > 0 {
            let text = weight == weight.rounded() ? String(Int(weight)) : String(weight)
            facts.append(Fact(label: "Weight", value: "\(text) lb."))
        }
        return facts
    }

    static func distance(_ distance: SourceEquipment.Distance) -> String {
        distance.long.map { "\(distance.normal)/\($0)" } ?? "\(distance.normal)"
    }

    static func ordinal(_ number: Int) -> String {
        switch number {
        case 1: "1st"
        case 2: "2nd"
        case 3: "3rd"
        default: "\(number)th"
        }
    }

    static func lowercasedFirst(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.lowercased() + text.dropFirst()
    }

    static func abilityName(_ abbreviation: String) -> String {
        [
            "STR": "Strength", "DEX": "Dexterity", "CON": "Constitution",
            "INT": "Intelligence", "WIS": "Wisdom", "CHA": "Charisma",
        ][abbreviation.uppercased()] ?? abbreviation
    }
}
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `swift test --package-path tools/srd-converter`
Expected: 20 tests pass (Markdown 8, Convert 12).

- [ ] **Step 7: Commit**

```bash
git add tools/srd-converter
git commit -m "Convert SRD records to pack entries"
```

---

### Task 3: Overlay model and curated entries

**Files:**
- Create: `tools/srd-converter/Sources/SRDConverterCore/Overlay.swift`
- Create: `tools/srd-converter/Sources/SRDConverterCore/Curated.swift`
- Test: `tools/srd-converter/Tests/SRDConverterCoreTests/CuratedTests.swift`

**Interfaces:**
- Consumes: the source models, `Markdown`, `Convert.id`, `Normalizer.tokens`.
- Produces:
  - `Overlay` (every key optional in JSON): `everydayWords: [String]`, `displaySize: [String: DisplaySize]` keyed by entry ID, `aliases: [String: [String]]` keyed by entry ID, `exclude: [String]`, `features: [Selection]`, `traits: [Selection]`, `sections: [SectionEntry]`.
    - `Selection { index; name? }`: a 5e-database index, optionally renamed.
    - `SectionEntry { id; name; category; section; heading; subtitle? }`: one entry cut from a rule section under a heading.
  - `ConversionError`: `missingSourceItem(kind:index:)`, `missingSection(section:heading:)`, `unknownOverlayID`, `duplicateTerms`, `invalidPack`, each with a plain-language `description`.
  - `Curated.classFeatures(_:from:)`: selections that end up with the same name merge into one entry, in selection order. The subtitle lists every class and level ("Class feature: Cleric (level 2), Paladin (level 3)"), and a merged body has one bold "Class (level N)" block per source.
  - `Curated.traits(_:from:)`: subtitle "Species trait: Dwarf, Elf".
  - `Curated.sections(_:from:)`.

- [ ] **Step 1: Write the failing tests**

**File: `tools/srd-converter/Tests/SRDConverterCoreTests/CuratedTests.swift`**
```swift
import RulesContent
import Testing
@testable import SRDConverterCore

struct CuratedTests {
    @Test func featuresWithTheSameNameMerge() throws {
        let features: [SourceFeature] = try decode(Fixtures.features)
        let entries = try Curated.classFeatures(
            [
                .init(index: "channel-divinity-1-rest", name: "Channel Divinity"),
                .init(index: "channel-divinity"),
                .init(index: "rage"),
            ],
            from: features
        )
        #expect(entries.map(\.id) == ["classFeature.channel-divinity", "classFeature.rage"])

        let channel = entries[0]
        #expect(channel.name == "Channel Divinity")
        #expect(channel.subtitle == "Class feature: Cleric (level 2), Paladin (level 3)")
        #expect(channel.body == "**Cleric (level 2)**\n\nCleric channels.\n\n**Paladin (level 3)**\n\nPaladin channels.")

        let rage = entries[1]
        #expect(rage.subtitle == "Class feature: Barbarian (level 1)")
        #expect(rage.body == "You rage.\n\nTwice.")
    }

    @Test func unknownFeatureThrows() throws {
        let features: [SourceFeature] = try decode(Fixtures.features)
        #expect(throws: ConversionError.missingSourceItem(kind: "feature", index: "nope")) {
            try Curated.classFeatures([.init(index: "nope")], from: features)
        }
    }

    @Test func traitsListTheirSpecies() throws {
        let traits: [SourceTrait] = try decode(Fixtures.traits)
        let entries = try Curated.traits([.init(index: "darkvision")], from: traits)
        #expect(entries.map(\.id) == ["speciesTrait.darkvision"])
        #expect(entries[0].subtitle == "Species trait: Dwarf, Elf")
        #expect(entries[0].category == .speciesTrait)
    }

    @Test func sectionsBecomeEntries() throws {
        let sections: [SourceRuleSection] = try decode(Fixtures.ruleSections)
        let entries = try Curated.sections(
            [.init(id: "action.dash", name: "Dash", category: .action, section: "actions-in-combat", heading: "Dash", subtitle: "Action")],
            from: sections
        )
        #expect(entries == [Entry(id: "action.dash", name: "Dash", category: .action, body: "You move more.", subtitle: "Action")])
    }

    @Test func missingHeadingThrows() throws {
        let sections: [SourceRuleSection] = try decode(Fixtures.ruleSections)
        #expect(throws: ConversionError.missingSection(section: "actions-in-combat", heading: "Hide")) {
            try Curated.sections(
                [.init(id: "action.hide", name: "Hide", category: .action, section: "actions-in-combat", heading: "Hide")],
                from: sections
            )
        }
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path tools/srd-converter`
Expected: the build fails with "cannot find 'Curated' in scope."

- [ ] **Step 3: Implement the overlay model**

**File: `tools/srd-converter/Sources/SRDConverterCore/Overlay.swift`**
```swift
import RulesContent

public struct Overlay: Decodable, Sendable {
    public struct Selection: Decodable, Sendable {
        public let index: String
        public let name: String?

        public init(index: String, name: String? = nil) {
            self.index = index
            self.name = name
        }
    }

    public struct SectionEntry: Decodable, Sendable {
        public let id: String
        public let name: String
        public let category: TermCategory
        public let section: String
        public let heading: String
        public let subtitle: String?

        public init(id: String, name: String, category: TermCategory, section: String, heading: String, subtitle: String? = nil) {
            self.id = id
            self.name = name
            self.category = category
            self.section = section
            self.heading = heading
            self.subtitle = subtitle
        }
    }

    public var everydayWords: [String]
    public var displaySize: [String: DisplaySize]
    public var aliases: [String: [String]]
    public var exclude: [String]
    public var features: [Selection]
    public var traits: [Selection]
    public var sections: [SectionEntry]

    public init(
        everydayWords: [String] = [],
        displaySize: [String: DisplaySize] = [:],
        aliases: [String: [String]] = [:],
        exclude: [String] = [],
        features: [Selection] = [],
        traits: [Selection] = [],
        sections: [SectionEntry] = []
    ) {
        self.everydayWords = everydayWords
        self.displaySize = displaySize
        self.aliases = aliases
        self.exclude = exclude
        self.features = features
        self.traits = traits
        self.sections = sections
    }

    enum CodingKeys: String, CodingKey {
        case everydayWords, displaySize, aliases, exclude, features, traits, sections
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            everydayWords: try container.decodeIfPresent([String].self, forKey: .everydayWords) ?? [],
            displaySize: try container.decodeIfPresent([String: DisplaySize].self, forKey: .displaySize) ?? [:],
            aliases: try container.decodeIfPresent([String: [String]].self, forKey: .aliases) ?? [:],
            exclude: try container.decodeIfPresent([String].self, forKey: .exclude) ?? [],
            features: try container.decodeIfPresent([Selection].self, forKey: .features) ?? [],
            traits: try container.decodeIfPresent([Selection].self, forKey: .traits) ?? [],
            sections: try container.decodeIfPresent([SectionEntry].self, forKey: .sections) ?? []
        )
    }
}
```

- [ ] **Step 4: Implement the curated entries**

**File: `tools/srd-converter/Sources/SRDConverterCore/Curated.swift`**
```swift
import RulesContent

public enum ConversionError: Error, Equatable, CustomStringConvertible {
    case missingSourceItem(kind: String, index: String)
    case missingSection(section: String, heading: String)
    case unknownOverlayID(String)
    case duplicateTerms([String])
    case invalidPack([String])

    public var description: String {
        switch self {
        case .missingSourceItem(let kind, let index): "The overlay selects \(kind) \"\(index)\", which isn't in the source data."
        case .missingSection(let section, let heading): "Section \"\(section)\" has no heading \"\(heading)\"."
        case .unknownOverlayID(let id): "The overlay mentions \"\(id)\", which isn't an entry ID in the pack."
        case .duplicateTerms(let keys): "More than one entry has the same category and name: \(keys.joined(separator: ", "))."
        case .invalidPack(let issues): "The generated pack is invalid:\n" + issues.joined(separator: "\n")
        }
    }
}

public enum Curated {
    public static func classFeatures(_ selections: [Overlay.Selection], from source: [SourceFeature]) throws -> [Entry] {
        let byIndex = Dictionary(source.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })
        var groups: [(name: String, features: [SourceFeature])] = []
        for selection in selections {
            guard let feature = byIndex[selection.index] else {
                throw ConversionError.missingSourceItem(kind: "feature", index: selection.index)
            }
            let name = selection.name ?? feature.name
            if let position = groups.firstIndex(where: { $0.name == name }) {
                groups[position].features.append(feature)
            } else {
                groups.append((name, [feature]))
            }
        }

        return groups.map { group in
            let labels = group.features.map { "\($0.class.name) (level \($0.level))" }
            let body = group.features.count == 1
                ? Markdown.join(group.features[0].desc)
                : group.features.map { "**\($0.class.name) (level \($0.level))**\n\n" + Markdown.join($0.desc) }.joined(separator: "\n\n")
            return Entry(
                id: Convert.id(.classFeature, slug(group.name)),
                name: group.name,
                category: .classFeature,
                body: body,
                subtitle: "Class feature: " + labels.joined(separator: ", ")
            )
        }
    }

    public static func traits(_ selections: [Overlay.Selection], from source: [SourceTrait]) throws -> [Entry] {
        let byIndex = Dictionary(source.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })
        return try selections.map { selection in
            guard let trait = byIndex[selection.index] else {
                throw ConversionError.missingSourceItem(kind: "trait", index: selection.index)
            }
            return Entry(
                id: Convert.id(.speciesTrait, trait.index),
                name: selection.name ?? trait.name,
                category: .speciesTrait,
                body: Markdown.join(trait.desc),
                subtitle: "Species trait: " + trait.races.map(\.name).joined(separator: ", ")
            )
        }
    }

    public static func sections(_ entries: [Overlay.SectionEntry], from source: [SourceRuleSection]) throws -> [Entry] {
        let byIndex = Dictionary(source.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })
        return try entries.map { entry in
            guard let section = byIndex[entry.section] else {
                throw ConversionError.missingSourceItem(kind: "rule section", index: entry.section)
            }
            guard let body = Markdown.section(section.desc, heading: entry.heading) else {
                throw ConversionError.missingSection(section: entry.section, heading: entry.heading)
            }
            return Entry(id: entry.id, name: entry.name, category: entry.category, body: body, subtitle: entry.subtitle)
        }
    }

    static func slug(_ name: String) -> String {
        Normalizer.tokens(name).joined(separator: "-")
    }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `swift test --package-path tools/srd-converter`
Expected: 25 tests pass (Markdown 8, Convert 12, Curated 5).

- [ ] **Step 6: Commit**

```bash
git add tools/srd-converter
git commit -m "Add overlay and curated SRD entries"
```

---

### Task 4: Pack builder

**Files:**
- Create: `tools/srd-converter/Sources/SRDConverterCore/PackBuilder.swift`
- Test: `tools/srd-converter/Tests/SRDConverterCoreTests/PackBuilderTests.swift`

**Interfaces:**
- Consumes: everything above, plus `Pack`, `PackValidator`, `DisplaySizeResolver`, `Normalizer`, and `Entry.termKey` from `RulesContent`.
- Produces:
  - `PackBuilder.build(source:overlay:version:) throws -> Pack`:
    1. Gathers the entries.
    2. Rejects overlay IDs that aren't in the pack.
    3. Drops exclusions.
    4. Merges aliases: the entry's own, then a reversed alias for "X, y" names ("Crossbow, hand" gives "hand crossbow"), then the overlay's. They are deduplicated by normalized form, and the entry's own name is dropped.
    5. Resolves display sizes and sets `source` to "SRD 5.1".
    6. Rejects duplicate term keys.
    7. Sorts by `TermCategory.allCases` order, then by name.
    8. Round-trips the encoded pack through `PackValidator`.
  - `PackBuilder.encode(_:) throws -> Data`: pretty-printed, sorted keys, no escaped slashes.
  - `PackBuilder.license`, `packID`, `packName`.

- [ ] **Step 1: Write the failing tests**

**File: `tools/srd-converter/Tests/SRDConverterCoreTests/PackBuilderTests.swift`**
```swift
import Foundation
import RulesContent
import Testing
@testable import SRDConverterCore

struct PackBuilderTests {
    static let overlay = Overlay(
        everydayWords: ["light", "shield", "blinded"],
        displaySize: ["spell.fireball": .chip],
        aliases: ["spell.fireball": ["fire ball", "Fireball", "FIRE BALL"]],
        exclude: ["weaponProperty.monk"],
        features: [.init(index: "rage")],
        traits: [.init(index: "darkvision")],
        sections: [.init(id: "action.dash", name: "Dash", category: .action, section: "actions-in-combat", heading: "Dash", subtitle: "Action")]
    )

    func entry(_ pack: Pack, _ id: String) throws -> Entry {
        try #require(pack.entries.first { $0.id == id })
    }

    @Test func buildsEntriesSortedByCategoryThenName() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        #expect(pack.entries.map(\.id) == [
            "condition.blinded",
            "spell.fireball", "spell.light",
            "action.dash",
            "classFeature.rage",
            "speciesTrait.darkvision",
            "weapon.crossbow-hand", "weapon.dagger", "weapon.longsword",
            "weaponProperty.thrown", "weaponProperty.versatile",
            "armor.chain-mail", "armor.shield",
            "magicItem.potion-of-healing",
            "feat.grappler",
        ])
    }

    @Test func packMetadataAndLicense() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay, version: 3)
        #expect(pack.id == "srd-5.1")
        #expect(pack.name == "SRD 5.1")
        #expect(pack.version == 3)
        #expect(pack.ruleset == "5e-2014")
        #expect(pack.license?.contains("Creative Commons Attribution 4.0") == true)
        #expect(pack.license?.contains("5e-database") == true)
        #expect(pack.entries.allSatisfy { $0.source == "SRD 5.1" })
    }

    @Test func overlayAliasesAreAddedOnceWithoutTheName() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        #expect(try entry(pack, "spell.fireball").aliases == ["fire ball"])
    }

    @Test func commaNamesGetAReversedAlias() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        #expect(try entry(pack, "weapon.crossbow-hand").aliases == ["hand crossbow"])
    }

    @Test func displaySizesComeFromOverlayThenConditionsThenEverydayWords() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        #expect(try entry(pack, "spell.fireball").displaySize == .chip)
        #expect(try entry(pack, "condition.blinded").displaySize == .card)
        #expect(try entry(pack, "spell.light").displaySize == .chip)
        #expect(try entry(pack, "armor.shield").displaySize == .chip)
        #expect(try entry(pack, "weapon.longsword").displaySize == .card)
    }

    @Test func unknownOverlayIDThrows() throws {
        var overlay = Self.overlay
        overlay.aliases["spell.nope"] = ["nope"]
        #expect(throws: ConversionError.unknownOverlayID("spell.nope")) {
            try PackBuilder.build(source: try Fixtures.source(), overlay: overlay)
        }
    }

    @Test func duplicateTermsThrow() throws {
        var overlay = Self.overlay
        overlay.sections.append(.init(id: "action.dash-again", name: "Dash", category: .action, section: "actions-in-combat", heading: "Dodge"))
        #expect(throws: ConversionError.duplicateTerms(["action:dash"])) {
            try PackBuilder.build(source: try Fixtures.source(), overlay: overlay)
        }
    }

    @Test func encodedPackPassesTheValidator() throws {
        let pack = try PackBuilder.build(source: try Fixtures.source(), overlay: Self.overlay)
        let data = try PackBuilder.encode(pack)
        let decoded = try PackValidator.validate(data).get()
        #expect(decoded == pack)
        #expect(String(decoding: data, as: UTF8.self).contains("https://creativecommons.org/licenses/by/4.0/legalcode"))
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path tools/srd-converter`
Expected: the build fails with "cannot find 'PackBuilder' in scope."

- [ ] **Step 3: Implement the builder**

**File: `tools/srd-converter/Sources/SRDConverterCore/PackBuilder.swift`**
```swift
import Foundation
import RulesContent

public enum PackBuilder {
    public static let packID = "srd-5.1"
    public static let packName = "SRD 5.1"

    public static let license = """
    This work includes material taken from the System Reference Document 5.1 ("SRD 5.1") by Wizards of the Coast LLC and available at https://dnd.wizards.com/resources/systems-reference-document. The SRD 5.1 is licensed under the Creative Commons Attribution 4.0 International License available at https://creativecommons.org/licenses/by/4.0/legalcode.

    Changes: the text was converted to this pack format, reformatted, and some entries were assembled from sections of the SRD.

    The source data comes from the 5e-database project (https://github.com/5e-bits/5e-database), MIT License, Copyright (c) 2018-2020 Adrian Padua, Christopher Ward.
    """

    public static func build(source: SRDSource, overlay: Overlay, version: Int = 1) throws -> Pack {
        let properties = Dictionary(source.weaponProperties.map { ($0.index, $0) }, uniquingKeysWith: { first, _ in first })
        var entries: [Entry] = []
        entries += source.conditions.map(Convert.condition)
        entries += source.spells.map(Convert.spell)
        entries += source.equipment.filter { $0.equipmentCategory.index == "weapon" }.map { Convert.weapon($0, properties: properties) }
        entries += source.equipment.filter { $0.equipmentCategory.index == "armor" }.map(Convert.armor)
        entries += source.magicItems.filter { !$0.variant }.map(Convert.magicItem)
        entries += source.weaponProperties.map(Convert.weaponProperty)
        entries += source.feats.map(Convert.feat)
        entries += try Curated.classFeatures(overlay.features, from: source.features)
        entries += try Curated.traits(overlay.traits, from: source.traits)
        entries += try Curated.sections(overlay.sections, from: source.ruleSections)

        let ids = Set(entries.map(\.id))
        let mentioned = Set(overlay.exclude).union(overlay.aliases.keys).union(overlay.displaySize.keys)
        if let unknown = mentioned.subtracting(ids).sorted().first {
            throw ConversionError.unknownOverlayID(unknown)
        }

        let excluded = Set(overlay.exclude)
        let resolver = DisplaySizeResolver(everydayWords: Set(overlay.everydayWords))
        entries = entries.filter { !excluded.contains($0.id) }.map { entry in
            var aliases = entry.aliases + commaAliases(entry.name) + (overlay.aliases[entry.id] ?? [])
            var seen = Set<String>()
            aliases = aliases.filter { seen.insert(Normalizer.normalize($0)).inserted && Normalizer.normalize($0) != Normalizer.normalize(entry.name) }
            let size = overlay.displaySize[entry.id] ?? (entry.category == .condition ? .card : resolver.resolve(entry))
            return Entry(
                id: entry.id,
                name: entry.name,
                category: entry.category,
                body: entry.body,
                subtitle: entry.subtitle,
                aliases: aliases,
                displaySize: size,
                facts: entry.facts,
                source: entry.source ?? "SRD 5.1"
            )
        }

        let counts = Dictionary(entries.map { ($0.termKey, 1) }, uniquingKeysWith: +)
        let duplicates = counts.filter { $0.value > 1 }.keys.sorted().map(\.description)
        if !duplicates.isEmpty { throw ConversionError.duplicateTerms(duplicates) }

        let order = Dictionary(uniqueKeysWithValues: TermCategory.allCases.enumerated().map { ($1, $0) })
        entries.sort { lhs, rhs in
            if lhs.category != rhs.category { return order[lhs.category, default: 0] < order[rhs.category, default: 0] }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }

        let pack = Pack(id: packID, name: packName, author: "System Reference Document 5.1", version: version, ruleset: "5e-2014", license: license, entries: entries)
        switch PackValidator.validate(try encode(pack)) {
        case .success: return pack
        case .failure(let error): throw ConversionError.invalidPack(error.issues.map(\.description))
        }
    }

    public static func encode(_ pack: Pack) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(pack)
    }

    static func commaAliases(_ name: String) -> [String] {
        let parts = name.components(separatedBy: ", ")
        guard parts.count == 2, parts.allSatisfy({ $0.allSatisfy { $0.isLetter || $0 == " " } }) else { return [] }
        return ["\(parts[1]) \(parts[0])".lowercased()]
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path tools/srd-converter`
Expected: 33 tests pass (Markdown 8, Convert 12, Curated 5, PackBuilder 8).

- [ ] **Step 5: Commit**

```bash
git add tools/srd-converter
git commit -m "Assemble and validate the SRD pack"
```

---

### Task 5: Command-line tool, overlay, and the generated pack

**Files:**
- Modify: `tools/srd-converter/Package.swift` (full replacement below)
- Create: `tools/srd-converter/Sources/SRDConverter/SRDConverter.swift`
- Create: `tools/srd-converter/fetch-source.sh`
- Create: `tools/srd-converter/overlay.json`
- Create: `tools/srd-converter/README.md`
- Create (generated): `content/srd-5.1.json`
- Test: `tools/srd-converter/Tests/SRDConverterCoreTests/GeneratedPackTests.swift`
- Modify: `docs/superpowers/specs/2026-12-08-rules-lawyer-v1-design.md`

**Interfaces:**
- Produces: `srd-converter [--source <dir>] [--overlay <file>] [--output <file>] [--version <n>]`, with defaults for running from the repository root. It prints the entry count per category, with the number of chips in each.
- Overlay curation:
  - **Everyday words:** the phase 0 chips plus other ordinary English words that are also term names.
  - **Aliases:** the phase 0 aliases (for example "eldrich blast," "sprint"), common table phrasings ("attack of opportunity," "death save," "temp hp," "crit"), and plurals of multi-word names.
  - **Selections:** 47 class features (some merged across classes), 18 species traits, 12 actions, and 29 rules.

- [ ] **Step 1: Add the executable target**

**File: `tools/srd-converter/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SRDConverter",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "srd-converter", targets: ["SRDConverter"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
        .package(path: "../../Packages/RulesLawyerCore"),
    ],
    targets: [
        .target(
            name: "SRDConverterCore",
            dependencies: [.product(name: "RulesContent", package: "RulesLawyerCore")]
        ),
        .executableTarget(
            name: "SRDConverter",
            dependencies: [
                "SRDConverterCore",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(
            name: "SRDConverterCoreTests",
            dependencies: ["SRDConverterCore", .product(name: "RulesContent", package: "RulesLawyerCore")]
        ),
    ]
)
```

- [ ] **Step 2: Write the command-line entry point**

**File: `tools/srd-converter/Sources/SRDConverter/SRDConverter.swift`**
```swift
import ArgumentParser
import Foundation
import RulesContent
import SRDConverterCore

@main
struct SRDConverter: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "srd-converter",
        abstract: "Convert 5e-database SRD 5.1 data and the curated overlay into the bundled Rules Lawyer pack."
    )

    @Option(help: "Directory containing the downloaded 5e-SRD-*.json files.")
    var source: String = "tools/srd-converter/source"

    @Option(help: "Curated overlay file.")
    var overlay: String = "tools/srd-converter/overlay.json"

    @Option(help: "Where to write the pack.")
    var output: String = "content/srd-5.1.json"

    @Option(help: "Pack version. Increase it whenever the output changes.")
    var version: Int = 1

    func run() throws {
        let sourceData = try SRDSource.load(from: URL(fileURLWithPath: source))
        let overlayData = try JSONDecoder().decode(Overlay.self, from: Data(contentsOf: URL(fileURLWithPath: overlay)))
        let pack: Pack
        do {
            pack = try PackBuilder.build(source: sourceData, overlay: overlayData, version: version)
        } catch let error as ConversionError {
            throw ValidationError(error.description)
        }

        let outputURL = URL(fileURLWithPath: output)
        try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try PackBuilder.encode(pack).write(to: outputURL)

        print("Wrote \(pack.entries.count) entries to \(output)")
        for category in TermCategory.allCases {
            let entries = pack.entries.filter { $0.category == category }
            guard !entries.isEmpty else { continue }
            let chips = entries.filter { $0.displaySize == .chip }.count
            print("  \(category.rawValue): \(entries.count) (\(chips) chips)")
        }
    }
}
```

- [ ] **Step 3: Write the fetch script and download the source**

**File: `tools/srd-converter/fetch-source.sh`**
```sh
#!/bin/sh
# Downloads the pinned 5e-database SRD 5.1 files into tools/srd-converter/source (git-ignored).
set -eu

COMMIT=a6212beb4b278917c2cff41c2b04c4ef4f3e0d6f
BASE="https://raw.githubusercontent.com/5e-bits/5e-database/$COMMIT/src/2014/en"
DEST="$(cd "$(dirname "$0")" && pwd)/source"

mkdir -p "$DEST"
for name in Conditions Spells Equipment Magic-Items Features Traits Weapon-Properties Feats Rule-Sections; do
    curl --fail --silent --show-error --location "$BASE/5e-SRD-$name.json" --output "$DEST/5e-SRD-$name.json"
    echo "Downloaded 5e-SRD-$name.json"
done
```

Run: `chmod +x tools/srd-converter/fetch-source.sh && tools/srd-converter/fetch-source.sh`
Expected: nine "Downloaded 5e-SRD-….json" lines. `git status` must not list `tools/srd-converter/source/`.

- [ ] **Step 4: Write the overlay**

**File: `tools/srd-converter/overlay.json`**
```json
{
  "everydayWords": [
    "aid", "alarm", "blink", "blur", "bless", "clone", "command", "confusion", "creation", "darkness", "daylight",
    "dream", "fear", "fly", "gate", "guidance", "harm", "haste", "heal", "identify", "jump", "knock", "light",
    "maze", "mending", "message", "resistance", "sending", "shield", "silence", "sleep", "slow", "suggestion",
    "symbol", "web", "weird", "wish",
    "attack", "dash", "dodge", "help", "hide", "ready", "search",
    "ammunition", "heavy", "loading", "reach", "special", "thrown", "versatile",
    "club", "dart", "net", "sling", "whip",
    "brave", "lucky", "menacing", "trance",
    "ki", "rage",
    "cover", "falling", "initiative", "jumping", "surprise"
  ],
  "displaySize": {
    "rule.advantage-and-disadvantage": "chip",
    "rule.bonus-action": "chip",
    "rule.critical-hit": "chip",
    "rule.reaction": "chip"
  },
  "aliases": {
    "condition.blinded": ["blindness"],
    "condition.deafened": ["deaf", "deafness"],
    "condition.exhaustion": ["exhausted"],
    "condition.grappled": ["grappling"],
    "condition.paralyzed": ["paralysed"],
    "condition.unconscious": ["knocked out"],
    "spell.fireball": ["fire ball"],
    "spell.magic-missile": ["magic missiles"],
    "spell.cure-wounds": ["cure wound"],
    "spell.healing-word": ["healing words"],
    "spell.eldritch-blast": ["eldrich blast", "eldritch blasts"],
    "spell.hunters-mark": ["hunter mark"],
    "spell.guiding-bolt": ["guiding bolts"],
    "spell.thunderwave": ["thunder wave"],
    "spell.counterspell": ["counter spell"],
    "spell.dispel-magic": ["dispel"],
    "spell.fire-bolt": ["firebolt"],
    "spell.faerie-fire": ["fairy fire"],
    "weapon.longsword": ["long sword", "longswords", "long swords"],
    "weapon.handaxe": ["hand axe", "hand axes", "handaxes"],
    "magicItem.bag-of-holding": ["bags of holding"],
    "magicItem.potion-of-healing": ["healing potion", "healing potions", "potions of healing"],
    "classFeature.sneak-attack": ["sneak attacks"],
    "classFeature.divine-smite": ["smite"],
    "classFeature.wild-shape": ["wildshape"],
    "classFeature.lay-on-hands": ["lay hands"],
    "action.dash": ["sprint"],
    "rule.bonus-action": ["bonus actions"],
    "rule.reaction": ["reactions"],
    "rule.opportunity-attack": ["attack of opportunity", "opportunity attacks", "attacks of opportunity"],
    "rule.critical-hit": ["crit", "critical", "critical hits"],
    "rule.death-saving-throw": ["death save", "death saves", "death saving throws"],
    "rule.stabilizing": ["stabilize", "stabilized"],
    "rule.temporary-hit-points": ["temp hp", "temp hit points", "temporary hp"],
    "rule.advantage-and-disadvantage": ["advantage", "disadvantage"],
    "rule.passive-checks": ["passive perception", "passive check"],
    "rule.rituals": ["ritual", "ritual casting"],
    "rule.short-rest": ["short rests"],
    "rule.long-rest": ["long rests"],
    "rule.attunement": ["attune", "attuned"]
  },
  "exclude": ["weaponProperty.monk"],
  "features": [
    {"index": "rage"},
    {"index": "reckless-attack"},
    {"index": "danger-sense"},
    {"index": "barbarian-unarmored-defense", "name": "Unarmored Defense"},
    {"index": "monk-unarmored-defense", "name": "Unarmored Defense"},
    {"index": "brutal-critical-1-die", "name": "Brutal Critical"},
    {"index": "relentless-rage"},
    {"index": "bardic-inspiration-d6", "name": "Bardic Inspiration"},
    {"index": "jack-of-all-trades"},
    {"index": "song-of-rest-d6", "name": "Song of Rest"},
    {"index": "font-of-inspiration"},
    {"index": "countercharm"},
    {"index": "channel-divinity-1-rest", "name": "Channel Divinity"},
    {"index": "channel-divinity", "name": "Channel Divinity"},
    {"index": "channel-divinity-turn-undead", "name": "Turn Undead"},
    {"index": "divine-intervention"},
    {"index": "wild-shape-cr-1-4-or-below-no-flying-or-swim-speed", "name": "Wild Shape"},
    {"index": "fighter-fighting-style", "name": "Fighting Style"},
    {"index": "second-wind"},
    {"index": "action-surge-1-use", "name": "Action Surge"},
    {"index": "indomitable-1-use", "name": "Indomitable"},
    {"index": "extra-attack-1", "name": "Extra Attack"},
    {"index": "barbarian-extra-attack", "name": "Extra Attack"},
    {"index": "monk-extra-attack", "name": "Extra Attack"},
    {"index": "paladin-extra-attack", "name": "Extra Attack"},
    {"index": "ranger-extra-attack", "name": "Extra Attack"},
    {"index": "martial-arts"},
    {"index": "ki"},
    {"index": "flurry-of-blows"},
    {"index": "patient-defense"},
    {"index": "step-of-the-wind"},
    {"index": "unarmored-movement-1", "name": "Unarmored Movement"},
    {"index": "deflect-missiles"},
    {"index": "slow-fall"},
    {"index": "stunning-strike"},
    {"index": "monk-evasion", "name": "Evasion"},
    {"index": "rogue-evasion", "name": "Evasion"},
    {"index": "divine-sense"},
    {"index": "lay-on-hands"},
    {"index": "divine-smite"},
    {"index": "aura-of-protection"},
    {"index": "favored-enemy-1-type", "name": "Favored Enemy"},
    {"index": "natural-explorer-1-terrain-type", "name": "Natural Explorer"},
    {"index": "primeval-awareness"},
    {"index": "sneak-attack"},
    {"index": "cunning-action"},
    {"index": "uncanny-dodge"},
    {"index": "reliable-talent"},
    {"index": "font-of-magic"},
    {"index": "metamagic-1", "name": "Metamagic"},
    {"index": "pact-magic"},
    {"index": "eldritch-invocations"},
    {"index": "pact-boon"},
    {"index": "arcane-recovery"}
  ],
  "traits": [
    {"index": "darkvision"},
    {"index": "dwarven-resilience"},
    {"index": "stonecunning"},
    {"index": "keen-senses"},
    {"index": "fey-ancestry"},
    {"index": "trance"},
    {"index": "lucky"},
    {"index": "brave"},
    {"index": "halfling-nimbleness"},
    {"index": "naturally-stealthy"},
    {"index": "draconic-ancestry"},
    {"index": "breath-weapon"},
    {"index": "gnome-cunning"},
    {"index": "menacing"},
    {"index": "relentless-endurance"},
    {"index": "savage-attacks"},
    {"index": "hellish-resistance"},
    {"index": "infernal-legacy"}
  ],
  "sections": [
    {"id": "action.attack", "name": "Attack", "category": "action", "section": "actions-in-combat", "heading": "Attack", "subtitle": "Action"},
    {"id": "action.cast-a-spell", "name": "Cast a Spell", "category": "action", "section": "actions-in-combat", "heading": "Cast a Spell", "subtitle": "Action"},
    {"id": "action.dash", "name": "Dash", "category": "action", "section": "actions-in-combat", "heading": "Dash", "subtitle": "Action"},
    {"id": "action.disengage", "name": "Disengage", "category": "action", "section": "actions-in-combat", "heading": "Disengage", "subtitle": "Action"},
    {"id": "action.dodge", "name": "Dodge", "category": "action", "section": "actions-in-combat", "heading": "Dodge", "subtitle": "Action"},
    {"id": "action.help", "name": "Help", "category": "action", "section": "actions-in-combat", "heading": "Help", "subtitle": "Action"},
    {"id": "action.hide", "name": "Hide", "category": "action", "section": "actions-in-combat", "heading": "Hide", "subtitle": "Action"},
    {"id": "action.ready", "name": "Ready", "category": "action", "section": "actions-in-combat", "heading": "Ready", "subtitle": "Action"},
    {"id": "action.search", "name": "Search", "category": "action", "section": "actions-in-combat", "heading": "Search", "subtitle": "Action"},
    {"id": "action.use-an-object", "name": "Use an Object", "category": "action", "section": "actions-in-combat", "heading": "Use an Object", "subtitle": "Action"},
    {"id": "action.grapple", "name": "Grapple", "category": "action", "section": "making-an-attack", "heading": "Grappling", "subtitle": "Special melee attack"},
    {"id": "action.shove", "name": "Shove", "category": "action", "section": "making-an-attack", "heading": "Shoving a Creature", "subtitle": "Special melee attack"},
    {"id": "rule.bonus-action", "name": "Bonus Action", "category": "rule", "section": "the-order-of-combat", "heading": "Bonus Actions", "subtitle": "Combat"},
    {"id": "rule.reaction", "name": "Reaction", "category": "rule", "section": "the-order-of-combat", "heading": "Reactions", "subtitle": "Combat"},
    {"id": "rule.surprise", "name": "Surprise", "category": "rule", "section": "the-order-of-combat", "heading": "Surprise", "subtitle": "Combat"},
    {"id": "rule.initiative", "name": "Initiative", "category": "rule", "section": "the-order-of-combat", "heading": "Initiative", "subtitle": "Combat"},
    {"id": "rule.difficult-terrain", "name": "Difficult Terrain", "category": "rule", "section": "movement-and-position", "heading": "Difficult Terrain", "subtitle": "Movement"},
    {"id": "rule.opportunity-attack", "name": "Opportunity Attack", "category": "rule", "section": "making-an-attack", "heading": "Opportunity Attacks", "subtitle": "Combat"},
    {"id": "rule.two-weapon-fighting", "name": "Two-Weapon Fighting", "category": "rule", "section": "making-an-attack", "heading": "Two-Weapon Fighting", "subtitle": "Combat"},
    {"id": "rule.unseen-attackers", "name": "Unseen Attackers and Targets", "category": "rule", "section": "making-an-attack", "heading": "Unseen Attackers and Targets", "subtitle": "Combat"},
    {"id": "rule.cover", "name": "Cover", "category": "rule", "section": "cover", "heading": "Cover", "subtitle": "Combat"},
    {"id": "rule.critical-hit", "name": "Critical Hit", "category": "rule", "section": "damage-and-healing", "heading": "Critical Hits", "subtitle": "Combat"},
    {"id": "rule.resistance-and-vulnerability", "name": "Resistance and Vulnerability", "category": "rule", "section": "damage-and-healing", "heading": "Damage Resistance and Vulnerability", "subtitle": "Damage"},
    {"id": "rule.instant-death", "name": "Instant Death", "category": "rule", "section": "damage-and-healing", "heading": "Instant Death", "subtitle": "Dropping to 0 hit points"},
    {"id": "rule.death-saving-throw", "name": "Death Saving Throw", "category": "rule", "section": "damage-and-healing", "heading": "Death Saving Throws", "subtitle": "Dropping to 0 hit points"},
    {"id": "rule.stabilizing", "name": "Stabilizing a Creature", "category": "rule", "section": "damage-and-healing", "heading": "Stabilizing a Creature", "subtitle": "Dropping to 0 hit points"},
    {"id": "rule.temporary-hit-points", "name": "Temporary Hit Points", "category": "rule", "section": "damage-and-healing", "heading": "Temporary Hit Points", "subtitle": "Damage"},
    {"id": "rule.advantage-and-disadvantage", "name": "Advantage and Disadvantage", "category": "rule", "section": "advantage-and-disadvantage", "heading": "Advantage and Disadvantage", "subtitle": "Ability scores"},
    {"id": "rule.passive-checks", "name": "Passive Checks", "category": "rule", "section": "ability-checks", "heading": "Passive Checks", "subtitle": "Ability checks"},
    {"id": "rule.concentration", "name": "Concentration", "category": "rule", "section": "casting-a-spell", "heading": "Concentration", "subtitle": "Spellcasting"},
    {"id": "rule.rituals", "name": "Rituals", "category": "rule", "section": "what-is-a-spell", "heading": "Rituals", "subtitle": "Spellcasting"},
    {"id": "rule.short-rest", "name": "Short Rest", "category": "rule", "section": "resting", "heading": "Short Rest", "subtitle": "Resting"},
    {"id": "rule.long-rest", "name": "Long Rest", "category": "rule", "section": "resting", "heading": "Long Rest", "subtitle": "Resting"},
    {"id": "rule.falling", "name": "Falling", "category": "rule", "section": "the-environment", "heading": "Falling", "subtitle": "Environment"},
    {"id": "rule.suffocating", "name": "Suffocating", "category": "rule", "section": "the-environment", "heading": "Suffocating", "subtitle": "Environment"},
    {"id": "rule.jumping", "name": "Jumping", "category": "rule", "section": "movement", "heading": "Jumping", "subtitle": "Movement"},
    {"id": "rule.blindsight", "name": "Blindsight", "category": "rule", "section": "the-environment", "heading": "Blindsight", "subtitle": "Vision"},
    {"id": "rule.truesight", "name": "Truesight", "category": "rule", "section": "the-environment", "heading": "Truesight", "subtitle": "Vision"},
    {"id": "rule.attunement", "name": "Attunement", "category": "rule", "section": "attunement", "heading": "Attunement", "subtitle": "Magic items"},
    {"id": "rule.mounted-combat", "name": "Mounted Combat", "category": "rule", "section": "mounted-combat", "heading": "Mounted Combat", "subtitle": "Combat"},
    {"id": "rule.underwater-combat", "name": "Underwater Combat", "category": "rule", "section": "underwater-combat", "heading": "Underwater Combat", "subtitle": "Combat"}
  ]
}
```

- [ ] **Step 5: Generate the pack**

Run: `swift run --package-path tools/srd-converter srd-converter`
Expected:
```text
Wrote 740 entries to content/srd-5.1.json
  condition: 15 (0 chips)
  spell: 319 (37 chips)
  action: 12 (7 chips)
  rule: 29 (9 chips)
  classFeature: 47 (2 chips)
  speciesTrait: 18 (4 chips)
  weapon: 37 (5 chips)
  weaponProperty: 10 (8 chips)
  armor: 13 (1 chips)
  magicItem: 239 (0 chips)
  feat: 1 (0 chips)
```
If it fails instead, the message names the overlay ID, section heading, or duplicate term at fault. Fix `overlay.json`, not the generated file.

- [ ] **Step 6: Write the generated-pack tests**

These read the committed pack, so a stale or hand-edited `content/srd-5.1.json` fails them.

**File: `tools/srd-converter/Tests/SRDConverterCoreTests/GeneratedPackTests.swift`**
```swift
import Foundation
import RulesContent
import Testing

struct GeneratedPackTests {
    static let packURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("../../../../content/srd-5.1.json")
        .standardizedFileURL

    static func pack() throws -> Pack {
        try PackValidator.validate(Data(contentsOf: packURL)).get()
    }

    func entry(_ pack: Pack, _ id: String) throws -> Entry {
        try #require(pack.entries.first { $0.id == id })
    }

    @Test func generatedPackValidatesWithExpectedCounts() throws {
        let pack = try Self.pack()
        let counts = Dictionary(pack.entries.map { ($0.category, 1) }, uniquingKeysWith: +)
        #expect(counts == [
            .condition: 15, .spell: 319, .action: 12, .rule: 29, .classFeature: 47, .speciesTrait: 18,
            .weapon: 37, .weaponProperty: 10, .armor: 13, .magicItem: 239, .feat: 1,
        ])
        #expect(pack.id == "srd-5.1")
    }

    @Test func spotChecks() throws {
        let pack = try Self.pack()
        let fireball = try entry(pack, "spell.fireball")
        #expect(fireball.subtitle == "3rd-level evocation")
        #expect(fireball.facts.first { $0.label == "Range" }?.value == "150 feet")
        #expect(fireball.aliases.contains("fire ball"))

        #expect(try entry(pack, "spell.light").displaySize == .chip)
        #expect(try entry(pack, "spell.bane").displaySize == .card)
        #expect(try entry(pack, "condition.grappled").displaySize == .card)
        #expect(try entry(pack, "weapon.crossbow-hand").aliases.contains("hand crossbow"))
        #expect(try entry(pack, "weapon.dagger").displaySize == .card)

        let dash = try entry(pack, "action.dash")
        #expect(dash.displaySize == .chip)
        #expect(dash.aliases == ["sprint"])

        let grapple = try entry(pack, "action.grapple")
        #expect(grapple.body.contains("contested by your Strength (Athletics) check"))

        let channel = try entry(pack, "classFeature.channel-divinity")
        #expect(channel.subtitle == "Class feature: Cleric (level 2), Paladin (level 3)")

        #expect(try entry(pack, "rule.opportunity-attack").aliases.contains("attack of opportunity"))
        #expect(pack.entries.contains { $0.id == "weaponProperty.monk" } == false)
    }
}
```

- [ ] **Step 7: Run the full suite and check determinism**

Run: `swift test --package-path tools/srd-converter`
Expected: 35 tests pass (Markdown 8, Convert 12, Curated 5, PackBuilder 8, GeneratedPack 2).

Run: `cp content/srd-5.1.json /tmp/srd-before.json && swift run --package-path tools/srd-converter srd-converter > /dev/null && cmp content/srd-5.1.json /tmp/srd-before.json && echo identical`
Expected: `identical`.

- [ ] **Step 8: Spot-check the pack by eye**

Open `content/srd-5.1.json` and read these entries: `spell.fireball`, `condition.exhaustion`, `action.grapple`, `classFeature.extra-attack`, `rule.cover`, and `magicItem.potion-of-healing`. Check that the bodies read cleanly, with no `#` headings, no stray line breaks mid-sentence, and tables intact.

- [ ] **Step 9: Write the README**

**File: `tools/srd-converter/README.md`**
````markdown
# SRD converter

Builds the bundled `content/srd-5.1.json` pack from the SRD 5.1 data in [5e-database](https://github.com/5e-bits/5e-database) plus the hand-curated `overlay.json`.

```sh
tools/srd-converter/fetch-source.sh
swift run --package-path tools/srd-converter srd-converter
swift test --package-path tools/srd-converter
```

- `fetch-source.sh` downloads a pinned commit into `source/`, which is git-ignored. Never commit it.
- Curation lives only in `overlay.json`: everyday words (chips), display-size overrides, extra aliases, exclusions, and the class features, species traits, actions and rules picked from the SRD. Regenerating never loses it.
- Bump `--version` whenever the generated pack changes, so installed copies update.
- The run fails on an overlay ID that isn't in the pack, a missing section heading, two entries with the same category and name, or a pack the app's validator rejects.

Licensing: the SRD 5.1 text is CC-BY-4.0 (attribution is in the pack's `license` field). 5e-database is MIT, Copyright (c) 2018-2020 Adrian Padua, Christopher Ward.
````

- [ ] **Step 10: Update the spec**

In `docs/superpowers/specs/2026-12-08-rules-lawyer-v1-design.md`, under "Tools outside the app," replace these two lines:
```text
  - Converts SRD 5.1 source data into the pack format. Candidate source: the community `5e-bits/5e-database`, after its license is checked.
```
```text
  - The output is the bundled `srd-5.1.json` pack.
```
with:
```text
  - Converts SRD 5.1 source data into the pack format. Source: the community `5e-bits/5e-database` (MIT), pinned to one commit; the SRD 5.1 text itself is CC-BY-4.0.
```
```text
  - The output is the bundled `content/srd-5.1.json` pack, which is committed.
```

In the "Risks and open questions" table, replace this row:
```text
| License of the `5e-database` source data | Unverified | Check before phase 1; otherwise convert from the SRD 5.1 PDF |
```
with:
```text
| License of the `5e-database` source data | Resolved: MIT for the data project; the SRD 5.1 text is CC-BY-4.0 | Attribution is in the pack's `license` field |
```

- [ ] **Step 11: Commit**

```bash
git add tools/srd-converter content/srd-5.1.json docs/superpowers/specs/2026-12-08-rules-lawyer-v1-design.md
git status --short
git commit -m "Generate the bundled SRD 5.1 pack"
```
Expected: `git status --short` lists no files under `tools/srd-converter/source/` or `.build/`.
