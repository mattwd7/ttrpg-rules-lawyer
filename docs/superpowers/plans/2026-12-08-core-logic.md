# Core Logic Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the pure-Swift heart of Rules Lawyer: the content pack format and validator, the term matcher (including the "Rules Lawyer, …" voice command and highlight ranges for the live transcript), the feed's behavior, and the live transcript buffer. All of it is fully tested with `swift test` on a Mac, with no iPad, simulator, or speech engine involved.

**Architecture:** One local Swift package, `Packages/RulesLawyerCore`, with three library targets, each depending only on the one before it:
- **`RulesContent`:** pack and entry models, normalization, term keys, validation, and display-size inference.
- **`TermMatcher`:** derivative word forms, a phrase index with exact and fuzzy matching, command parsing, and a stateful `DetectionEngine` that turns each transcript segment into a `ProcessedSegment`: `Detection` events plus highlight ranges in the original text.
- **`Feed`:** a value-type `FeedModel` handling ordering, repeat mentions, freeze and resume, pins, and mute with undo, plus `FeedRows` for grouping chips and `TranscriptBuffer` for the live transcript strip.

Time is always passed in explicitly as a `Date` parameter, so tests are deterministic.

**Tech Stack:** Swift 6.4 (Xcode 27.2), Swift Package Manager, Swift Testing. Foundation is the only framework.

**Verified:** every file block in this plan was extracted into a scratch copy and built with Xcode 27.2. All 89 tests pass, with no warnings (last verified 2026-12-09, after adding token ranges, highlights, and the transcript buffer).

**Spec:** [`docs/superpowers/specs/2026-12-08-rules-lawyer-v1-design.md`](../specs/2026-12-08-rules-lawyer-v1-design.md), sections "Content model and packs," "Matching," "Voice command," and "Interface → Freeze and resume / Feed actions." Also [`docs/superpowers/specs/2026-12-09-live-transcript-design.md`](../specs/2026-12-09-live-transcript-design.md), sections "Highlights" and "Architecture changes." Corrections (exact-only phrases) belong to the later corrections plan, not this one.

## Global Constraints

- Platforms: `.iOS("26.0")` and `.macOS("26.0")`; swift-tools-version 6.0 (Swift 6 language mode, strict concurrency). Every public type is `Sendable`.
- The pack `format` is `"rules-lawyer-pack"`, `schemaVersion` is `1`, and the supported `ruleset` values are `"5e-2014"` and `"any"`.
- The entry `category` values are exactly: `condition, spell, action, rule, classFeature, speciesTrait, weapon, weaponProperty, armor, magicItem, feat, other`.
- **Normalization:** lowercase, fold diacritics, drop apostrophes (straight and curly), turn every other non-alphanumeric character into a space, collapse whitespace.
- **Term key:** `(category, normalized name)`. Mutes and pins use it.
- **Matching:** the longest phrase wins. Ambient detection uses fuzzy matching on `card` terms only; commands use fuzzy matching on every term. Mutes apply to ambient detection only.
- **Highlights** are ranges in the segment's original text, using the transcriber's exact characters and casing. The kinds are `card`, `chip`, `wake`, and `asked`. Muted matches get no highlight. The wake phrase is highlighted only when it starts a command (a request follows it, or it begins the segment). The `asked` highlight covers the matched name only, never filler or category words.
- **Transcript buffer:** keeps 60 seconds of finalized segments plus at most one volatile line. It is for display only and is never persisted.
- **Command follow-up:** if a segment *starts with* the wake phrase and has nothing usable after it, the next segment within **4 seconds** is treated as the request.
- **Feed:** a repeat mention moves the term to the top immediately, with no cooldown. Any touch freezes the feed; it resumes after **20 seconds** idle (configurable) or on "show new." Commands always break through a freeze. Chips never take over the reader. Chips that surface within **60 seconds** of each other group into one row.
- **Naming:** the category type is `TermCategory`, not `Category`, which collides with `ObjectiveC.Category` wherever Foundation is imported. The JSON field is still `category`.
- **Spec deviation (deliberate):** fuzzy matching uses a bounded edit distance with first-letter agreement instead of Double Metaphone. A scratch transcription produced "Eldridge blast" for "eldritch blast." That's three edits apart, and Double Metaphone wouldn't match it either. Curated aliases from phase 0 cover the rest.
- Commit messages: imperative mood, subject under 50 characters, no trailers.
- **Swift Testing gotcha:** `#require` and `#expect` can't wrap a call to a `mutating` method. Store the result in a `let` first.

## File Structure

| Path | Responsibility |
|---|---|
| `Packages/RulesLawyerCore/Package.swift` | Manifest (grows one target per phase) |
| `Sources/RulesContent/Basics.swift` | `TermCategory`, `DisplaySize`, `Fact` |
| `Sources/RulesContent/Normalizer.swift` | Normalization, plus tokenizing with ranges in the original text |
| `Sources/RulesContent/TermKey.swift` | `TermKey` |
| `Sources/RulesContent/Entry.swift` | `Entry` |
| `Sources/RulesContent/Pack.swift` | `Pack` and format constants |
| `Sources/RulesContent/PackValidator.swift` | `PackIssue`, `PackValidationError`, `PackValidator` |
| `Sources/RulesContent/DisplaySizeResolver.swift` | Card or chip inference |
| `Sources/TermMatcher/Derivatives.swift` | `-s`, `-ed`, `-ing` forms of single-word names |
| `Sources/TermMatcher/MatchableTerm.swift` | A term's key, size, and normalized phrases |
| `Sources/TermMatcher/Fuzzy.swift` | Edit distance and the mishearing rule |
| `Sources/TermMatcher/PhraseIndex.swift` | `PhraseIndex`, `PhraseMatch`, `FuzzyScope` |
| `Sources/TermMatcher/CommandParser.swift` | Wake phrase detection and request parsing |
| `Sources/TermMatcher/DetectionEngine.swift` | `Detection`, `Highlight`, `ProcessedSegment`, and `DetectionEngine` |
| `Sources/Feed/FeedItem.swift` | `FeedItemKey` and `FeedItem` |
| `Sources/Feed/FeedModel.swift` | `FeedModel` and `RemovedTerm` |
| `Sources/Feed/FeedRows.swift` | `FeedRow` and `FeedRows` |
| `Sources/Feed/TranscriptBuffer.swift` | Rolling 60-second transcript for the live strip |
| `schema/pack.schema.json` | Published JSON Schema for pack authors |
| `schema/example-pack.json` | Example pack (original homebrew text) |

All `Sources/…` and `Tests/…` paths are relative to `Packages/RulesLawyerCore/`. There is one test file per concern.

---

### Task 1: Package scaffold, normalizer, and term keys

**Files:**
- Create: `Packages/RulesLawyerCore/Package.swift`
- Create: `Packages/RulesLawyerCore/Sources/RulesContent/Basics.swift`
- Create: `Packages/RulesLawyerCore/Sources/RulesContent/Normalizer.swift`
- Create: `Packages/RulesLawyerCore/Sources/RulesContent/TermKey.swift`
- Test: `Packages/RulesLawyerCore/Tests/RulesContentTests/NormalizerTests.swift`
- Test: `Packages/RulesLawyerCore/Tests/RulesContentTests/TermKeyTests.swift`

**Interfaces:**
- Produces:
  - `enum TermCategory: String, Codable, CaseIterable` with the 12 cases above, in that order
  - `enum DisplaySize: String { card, chip }`
  - `struct Fact { label: String; value: String }`
  - `struct Token: Equatable { text: String; range: Range<String.Index> }`. `text` is normalized; `range` points into the original string.
  - `Normalizer.tokenize(_:) -> [Token]`, `Normalizer.tokens(_:) -> [String]`, and `Normalizer.normalize(_:) -> String`. `normalize` and `tokens` are built on `tokenize`, so all three always agree.
  - `struct TermKey: Hashable, Codable, Comparable { category: TermCategory; normalizedName: String; init(category:name:) }`

- [ ] **Step 1: Confirm the toolchain works**

Run: `swift --version`
Expected: `Apple Swift version 6.4.2` (or newer). If you see an Xcode license error, stop and ask the user to run `sudo xcodebuild -license accept`.

- [ ] **Step 2: Create the manifest**

**File: `Packages/RulesLawyerCore/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RulesLawyerCore",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "RulesContent", targets: ["RulesContent"]),
    ],
    targets: [
        .target(name: "RulesContent"),
        .testTarget(name: "RulesContentTests", dependencies: ["RulesContent"]),
    ]
)
```

- [ ] **Step 3: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/RulesContentTests/NormalizerTests.swift`**
```swift
import Testing
@testable import RulesContent

@Suite struct NormalizerTests {
    @Test func lowercasesAndStripsPunctuation() {
        #expect(Normalizer.normalize("Rules, Lawyer! Look up the LIGHT spell.") == "rules lawyer look up the light spell")
    }

    @Test func dropsStraightAndCurlyApostrophes() {
        #expect(Normalizer.normalize("Melf's Acid Arrow") == "melfs acid arrow")
        #expect(Normalizer.normalize("Tasha\u{2019}s Hideous Laughter") == "tashas hideous laughter")
    }

    @Test func turnsHyphensIntoSpacesAndFoldsDiacritics() {
        #expect(Normalizer.normalize("  Énervation   half-orc ") == "enervation half orc")
    }

    @Test func tokensSplitsNormalizedWords() {
        #expect(Normalizer.tokens("Cure-Wounds, 1d8") == ["cure", "wounds", "1d8"])
    }

    @Test func tokenizeKeepsRangesInTheOriginalText() {
        let text = "Rules, Lawyer! Melf's Tasha\u{2019}s Énervation"
        let tokens = Normalizer.tokenize(text)

        #expect(tokens.map(\.text) == ["rules", "lawyer", "melfs", "tashas", "enervation"])
        #expect(tokens.map { String(text[$0.range]) } == ["Rules", "Lawyer", "Melf's", "Tasha\u{2019}s", "Énervation"])
    }
}
```

**File: `Packages/RulesLawyerCore/Tests/RulesContentTests/TermKeyTests.swift`**
```swift
import Foundation
import Testing
@testable import RulesContent

@Suite struct TermKeyTests {
    @Test func spellingVariantsShareAKey() {
        #expect(TermKey(category: .spell, name: "Melf's Acid-Arrow") == TermKey(category: .spell, name: "melfs acid arrow"))
    }

    @Test func sameNameInDifferentCategoriesIsDistinct() {
        #expect(TermKey(category: .spell, name: "Light") != TermKey(category: .weaponProperty, name: "Light"))
    }

    @Test func roundTripsThroughJSON() throws {
        let key = TermKey(category: .condition, name: "Stunned")
        let data = try JSONEncoder().encode(key)
        #expect(try JSONDecoder().decode(TermKey.self, from: data) == key)
    }

    @Test func ordersByCategoryThenName() {
        let keys = [
            TermKey(category: .spell, name: "Light"),
            TermKey(category: .condition, name: "Stunned"),
            TermKey(category: .spell, name: "Fireball"),
        ]
        #expect(keys.sorted().map(\.description) == ["condition:stunned", "spell:fireball", "spell:light"])
    }
}
```

- [ ] **Step 4: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore`
Expected: the build fails with `cannot find 'Normalizer' in scope` (or SwiftPM reports that `RulesContent` has no sources).

- [ ] **Step 5: Implement the basics, the normalizer, and term keys**

**File: `Packages/RulesLawyerCore/Sources/RulesContent/Basics.swift`**
```swift
public enum TermCategory: String, Codable, CaseIterable, Sendable {
    case condition, spell, action, rule, classFeature, speciesTrait, weapon, weaponProperty, armor, magicItem, feat, other
}

public enum DisplaySize: String, Codable, CaseIterable, Sendable {
    case card, chip
}

public struct Fact: Codable, Hashable, Sendable {
    public let label: String
    public let value: String

    public init(label: String, value: String) {
        self.label = label
        self.value = value
    }
}
```

**File: `Packages/RulesLawyerCore/Sources/RulesContent/Normalizer.swift`**
```swift
import Foundation

public struct Token: Equatable, Sendable {
    public let text: String
    public let range: Range<String.Index>

    public init(text: String, range: Range<String.Index>) {
        self.text = text
        self.range = range
    }
}

public enum Normalizer {
    public static func normalize(_ text: String) -> String {
        tokens(text).joined(separator: " ")
    }

    public static func tokens(_ text: String) -> [String] {
        tokenize(text).map(\.text)
    }

    public static func tokenize(_ text: String) -> [Token] {
        var result: [Token] = []
        var current = String.UnicodeScalarView()
        var start: String.Index?
        var end = text.startIndex

        func finishToken() {
            if let start, !current.isEmpty {
                result.append(Token(text: String(current), range: start..<end))
            }
            current = String.UnicodeScalarView()
            start = nil
        }

        var index = text.startIndex
        while index < text.endIndex {
            let next = text.index(after: index)
            let folded = String(text[index]).lowercased().folding(options: .diacriticInsensitive, locale: posix)
            if folded.unicodeScalars.allSatisfy(apostrophes.contains) {
                index = next
                continue
            }
            if !folded.isEmpty, folded.unicodeScalars.allSatisfy(CharacterSet.alphanumerics.contains) {
                if start == nil { start = index }
                current.append(contentsOf: folded.unicodeScalars)
                end = next
            } else {
                finishToken()
            }
            index = next
        }
        finishToken()
        return result
    }

    private static let posix = Locale(identifier: "en_US_POSIX")
    private static let apostrophes: Set<Unicode.Scalar> = ["'", "\u{2018}", "\u{2019}"]
}
```

**File: `Packages/RulesLawyerCore/Sources/RulesContent/TermKey.swift`**
```swift
public struct TermKey: Hashable, Codable, Comparable, Sendable, CustomStringConvertible {
    public let category: TermCategory
    public let normalizedName: String

    public init(category: TermCategory, name: String) {
        self.category = category
        self.normalizedName = Normalizer.normalize(name)
    }

    public static func < (lhs: TermKey, rhs: TermKey) -> Bool {
        (lhs.category.rawValue, lhs.normalizedName) < (rhs.category.rawValue, rhs.normalizedName)
    }

    public var description: String { "\(category.rawValue):\(normalizedName)" }
}
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore`
Expected: `NormalizerTests` (5) and `TermKeyTests` (4) pass.

- [ ] **Step 7: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add core package with normalizer and term keys"
```

---

### Task 2: Pack format, validator, and published schema

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/RulesContent/Entry.swift`
- Create: `Packages/RulesLawyerCore/Sources/RulesContent/Pack.swift`
- Create: `Packages/RulesLawyerCore/Sources/RulesContent/PackValidator.swift`
- Create: `schema/pack.schema.json`
- Create: `schema/example-pack.json`
- Test: `Packages/RulesLawyerCore/Tests/RulesContentTests/PackValidatorTests.swift`
- Test: `Packages/RulesLawyerCore/Tests/RulesContentTests/PackSchemaTests.swift`

**Interfaces:**
- Consumes: `TermCategory`, `DisplaySize`, `Fact`, `TermKey`
- Produces:
  - `struct Entry: Codable, Identifiable { id, name: String; category: TermCategory; body: String; subtitle: String?; aliases: [String]; displaySize: DisplaySize?; facts: [Fact]; source: String?; var termKey: TermKey }`. Its init gives every optional field a default.
  - `struct Pack: Codable { format: String; schemaVersion: Int; id, name: String; author: String?; version: Int; ruleset: String; license: String?; entries: [Entry] }`, with `init(id:name:author:version:ruleset:license:entries:)`. Also the statics `Pack.formatIdentifier`, `Pack.currentSchemaVersion`, and `Pack.supportedRulesets: [String]`.
  - `struct PackIssue: Equatable { entryID: String?; field: String; message: String }`
  - `struct PackValidationError: Error { issues: [PackIssue] }`
  - `PackValidator.validate(_ data: Data) -> Result<Pack, PackValidationError>`

**Validation rules (and the issue order the tests depend on):**
1. **Decoding failures:**
   - A type mismatch or null value produces `<path> has the wrong type`.
   - A missing required key inside a nested object (such as a fact without a `value`) produces `<path> is required`.
   - Anything else that fails to decode produces `file is not valid JSON`.
   - Paths read like `entries[0].facts[0].value`. An empty path is reported as `file`.
2. **Pack-level checks, in this order:**
   1. `format` must be the format identifier.
   2. `schemaVersion` must be 1.
   3. `id` is required (blank counts as missing).
   4. `name` is required.
   5. `version` must be at least 1.
   6. `ruleset` must be a supported value.
   7. `entries` is required.
3. **Entry-level checks, in this order:**
   1. `id` is required and must be unique.
   2. `name` is required.
   3. `category` is required and must be one of the allowed values.
   4. `body` is required.
   5. `displaySize`, if present, must be `card` or `chip`.
   - An entry without an `id` is labeled `#<1-based index>` in its issues.
4. **Clean-up:** text fields are trimmed, blank optional text becomes `nil`, and blank aliases are dropped. Unknown extra fields are ignored, for forward compatibility.

- [ ] **Step 1: Write the example pack (original homebrew, not SRD text)**

**File: `schema/example-pack.json`**
```json
{
  "format": "rules-lawyer-pack",
  "schemaVersion": 1,
  "id": "com.example.homebrew",
  "name": "Example Homebrew",
  "author": "Rules Lawyer",
  "version": 1,
  "ruleset": "any",
  "license": "Example content written for Rules Lawyer. Free to copy and adapt.",
  "entries": [
    {
      "id": "ember-leap",
      "name": "Ember Leap",
      "category": "spell",
      "subtitle": "1st-level conjuration (homebrew)",
      "aliases": ["ember jump"],
      "facts": [
        {"label": "Casting time", "value": "1 bonus action"},
        {"label": "Range", "value": "Self"},
        {"label": "Components", "value": "V, S"},
        {"label": "Duration", "value": "Instantaneous"}
      ],
      "body": "You vanish in a puff of sparks and reappear in an unoccupied space you can see within 20 feet. Each creature within 5 feet of the space you left takes 1d6 fire damage.\n\n**At Higher Levels.** The distance increases by 10 feet for each slot level above 1st.",
      "source": "Example Homebrew, page 1"
    },
    {
      "id": "steady-hands",
      "name": "Steady Hands",
      "category": "feat",
      "displaySize": "card",
      "body": "- You can take the Use an Object action as a bonus action.\n- You have advantage on checks to pick locks or disarm traps."
    }
  ]
}
```

- [ ] **Step 2: Write the published JSON Schema**

**File: `schema/pack.schema.json`**
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "Rules Lawyer content pack",
  "description": "A JSON file of rules references that Rules Lawyer can import. See schema/example-pack.json.",
  "type": "object",
  "required": ["format", "schemaVersion", "id", "name", "version", "ruleset", "entries"],
  "properties": {
    "format": {"const": "rules-lawyer-pack"},
    "schemaVersion": {"const": 1},
    "id": {"type": "string", "minLength": 1, "description": "Stable, unique pack identifier, e.g. reverse-DNS."},
    "name": {"type": "string", "minLength": 1},
    "author": {"type": "string"},
    "version": {"type": "integer", "minimum": 1, "description": "Increase this to replace an installed copy of the pack."},
    "ruleset": {"enum": ["5e-2014", "any"]},
    "license": {"type": "string", "description": "Attribution and license text shown in the app."},
    "entries": {"type": "array", "items": {"$ref": "#/$defs/entry"}}
  },
  "$defs": {
    "entry": {
      "type": "object",
      "required": ["id", "name", "category", "body"],
      "properties": {
        "id": {"type": "string", "minLength": 1, "description": "Unique within the pack and stable across versions."},
        "name": {"type": "string", "minLength": 1},
        "category": {"enum": ["condition", "spell", "action", "rule", "classFeature", "speciesTrait", "weapon", "weaponProperty", "armor", "magicItem", "feat", "other"]},
        "body": {"type": "string", "minLength": 1, "description": "Markdown subset: paragraphs, bold, italic, bulleted and numbered lists, simple tables."},
        "subtitle": {"type": "string"},
        "aliases": {"type": "array", "items": {"type": "string"}, "description": "Other names people say, such as derivative forms or full spoken names."},
        "displaySize": {"enum": ["card", "chip"], "description": "Omit to let the app infer it."},
        "facts": {
          "type": "array",
          "items": {
            "type": "object",
            "required": ["label", "value"],
            "properties": {"label": {"type": "string"}, "value": {"type": "string"}}
          }
        },
        "source": {"type": "string"}
      }
    }
  }
}
```

- [ ] **Step 3: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/RulesContentTests/PackValidatorTests.swift`**
```swift
import Foundation
import Testing
@testable import RulesContent

let repoRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .deletingLastPathComponent()

@Suite struct PackValidatorTests {
    func issues(_ json: String) -> [PackIssue] {
        switch PackValidator.validate(Data(json.utf8)) {
        case .success: []
        case .failure(let error): error.issues
        }
    }

    @Test func examplePackInRepoIsValid() throws {
        let data = try Data(contentsOf: repoRoot.appendingPathComponent("schema/example-pack.json"))
        let pack = try PackValidator.validate(data).get()

        #expect(pack.id == "com.example.homebrew")
        #expect(pack.ruleset == "any")
        #expect(pack.entries.map(\.name) == ["Ember Leap", "Steady Hands"])
        #expect(pack.entries[0].facts.first == Fact(label: "Casting time", value: "1 bonus action"))
        #expect(pack.entries[0].termKey == TermKey(category: .spell, name: "Ember Leap"))
        #expect(pack.entries[1].displaySize == .card)
        #expect(pack.entries[1].aliases == [])
    }

    @Test func reportsPackLevelProblemsInOrder() {
        #expect(issues(#"{"schemaVersion": 2, "id": " ", "version": 0, "ruleset": "pf2e"}"#) == [
            PackIssue(field: "format", message: "must be \"rules-lawyer-pack\""),
            PackIssue(field: "schemaVersion", message: "must be 1"),
            PackIssue(field: "id", message: "is required"),
            PackIssue(field: "name", message: "is required"),
            PackIssue(field: "version", message: "must be a whole number of at least 1"),
            PackIssue(field: "ruleset", message: "must be one of: 5e-2014, any"),
            PackIssue(field: "entries", message: "is required"),
        ])
    }

    @Test func reportsEntryProblemsByEntryID() {
        let json = """
        {"format": "rules-lawyer-pack", "schemaVersion": 1, "id": "p", "name": "P", "version": 1, "ruleset": "any",
         "entries": [
           {"id": "a", "name": "A", "category": "spell", "body": "ok"},
           {"id": "a", "name": "A2", "category": "potion", "body": "ok"},
           {"name": "No ID", "category": "feat", "body": " ", "displaySize": "huge"}
         ]}
        """
        #expect(issues(json) == [
            PackIssue(entryID: "a", field: "id", message: "is used by more than one entry"),
            PackIssue(entryID: "a", field: "category", message: "must be one of: condition, spell, action, rule, classFeature, speciesTrait, weapon, weaponProperty, armor, magicItem, feat, other"),
            PackIssue(entryID: "#3", field: "id", message: "is required"),
            PackIssue(entryID: "#3", field: "body", message: "is required"),
            PackIssue(entryID: "#3", field: "displaySize", message: "must be \"card\" or \"chip\""),
        ])
    }

    @Test func reportsWrongTypesAndMissingNestedKeysWithPaths() {
        #expect(issues(#"{"format": "rules-lawyer-pack", "version": "3"}"#) == [
            PackIssue(field: "version", message: "has the wrong type"),
        ])
        #expect(issues(#"{"entries": [{"facts": [{"label": "Range"}]}]}"#) == [
            PackIssue(field: "entries[0].facts[0].value", message: "is required"),
        ])
    }

    @Test func rejectsNonJSON() {
        #expect(issues("not json") == [PackIssue(field: "file", message: "is not valid JSON")])
    }

    @Test func trimsTextAndDropsBlankOptionalValues() throws {
        let json = """
        {"format": "rules-lawyer-pack", "schemaVersion": 1, "id": " p ", "name": "P", "version": 2, "ruleset": "5e-2014",
         "author": "  ", "extraField": true,
         "entries": [{"id": "x", "name": " Toll the Dead ", "category": "spell", "body": "Text.", "aliases": ["toll", " "], "subtitle": ""}]}
        """
        let pack = try PackValidator.validate(Data(json.utf8)).get()

        #expect(pack.id == "p")
        #expect(pack.author == nil)
        #expect(pack.entries[0].name == "Toll the Dead")
        #expect(pack.entries[0].aliases == ["toll"])
        #expect(pack.entries[0].subtitle == nil)
    }

    @Test func describesIssuesForDisplay() {
        #expect(PackIssue(entryID: "a", field: "body", message: "is required").description == "Entry \"a\": body is required")
        #expect(PackIssue(field: "ruleset", message: "must be one of: 5e-2014, any").description == "ruleset must be one of: 5e-2014, any")
    }
}
```

**File: `Packages/RulesLawyerCore/Tests/RulesContentTests/PackSchemaTests.swift`**
```swift
import Foundation
import Testing
@testable import RulesContent

@Suite struct PackSchemaTests {
    @Test func publishedSchemaMatchesValidatorConstants() throws {
        let data = try Data(contentsOf: repoRoot.appendingPathComponent("schema/pack.schema.json"))
        let schema = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let properties = try #require(schema["properties"] as? [String: Any])
        let ruleset = try #require(properties["ruleset"] as? [String: Any])
        let defs = try #require(schema["$defs"] as? [String: Any])
        let entry = try #require(defs["entry"] as? [String: Any])
        let entryProperties = try #require(entry["properties"] as? [String: Any])
        let category = try #require(entryProperties["category"] as? [String: Any])

        #expect(ruleset["enum"] as? [String] == Pack.supportedRulesets)
        #expect(category["enum"] as? [String] == TermCategory.allCases.map(\.rawValue))
    }
}
```

- [ ] **Step 4: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore`
Expected: the build fails with `cannot find 'PackValidator' in scope`.

- [ ] **Step 5: Implement the models and the validator**

**File: `Packages/RulesLawyerCore/Sources/RulesContent/Entry.swift`**
```swift
public struct Entry: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let category: TermCategory
    public let body: String
    public let subtitle: String?
    public let aliases: [String]
    public let displaySize: DisplaySize?
    public let facts: [Fact]
    public let source: String?

    public init(
        id: String,
        name: String,
        category: TermCategory,
        body: String,
        subtitle: String? = nil,
        aliases: [String] = [],
        displaySize: DisplaySize? = nil,
        facts: [Fact] = [],
        source: String? = nil
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.body = body
        self.subtitle = subtitle
        self.aliases = aliases
        self.displaySize = displaySize
        self.facts = facts
        self.source = source
    }

    public var termKey: TermKey { TermKey(category: category, name: name) }
}
```

**File: `Packages/RulesLawyerCore/Sources/RulesContent/Pack.swift`**
```swift
public struct Pack: Codable, Equatable, Sendable {
    public static let formatIdentifier = "rules-lawyer-pack"
    public static let currentSchemaVersion = 1
    public static let supportedRulesets = ["5e-2014", "any"]

    public let format: String
    public let schemaVersion: Int
    public let id: String
    public let name: String
    public let author: String?
    public let version: Int
    public let ruleset: String
    public let license: String?
    public let entries: [Entry]

    public init(id: String, name: String, author: String? = nil, version: Int, ruleset: String, license: String? = nil, entries: [Entry]) {
        self.format = Pack.formatIdentifier
        self.schemaVersion = Pack.currentSchemaVersion
        self.id = id
        self.name = name
        self.author = author
        self.version = version
        self.ruleset = ruleset
        self.license = license
        self.entries = entries
    }
}
```

**File: `Packages/RulesLawyerCore/Sources/RulesContent/PackValidator.swift`**
```swift
import Foundation

public struct PackIssue: Equatable, Sendable, CustomStringConvertible {
    public let entryID: String?
    public let field: String
    public let message: String

    public init(entryID: String? = nil, field: String, message: String) {
        self.entryID = entryID
        self.field = field
        self.message = message
    }

    public var description: String {
        if let entryID { return "Entry \"\(entryID)\": \(field) \(message)" }
        return "\(field) \(message)"
    }
}

public struct PackValidationError: Error, Equatable, Sendable {
    public let issues: [PackIssue]
}

public enum PackValidator {
    public static func validate(_ data: Data) -> Result<Pack, PackValidationError> {
        let raw: RawPack
        do {
            raw = try JSONDecoder().decode(RawPack.self, from: data)
        } catch DecodingError.typeMismatch(_, let context), DecodingError.valueNotFound(_, let context) {
            return failure(PackIssue(field: path(context.codingPath), message: "has the wrong type"))
        } catch DecodingError.keyNotFound(let key, let context) {
            return failure(PackIssue(field: path(context.codingPath + [key]), message: "is required"))
        } catch {
            return failure(PackIssue(field: "file", message: "is not valid JSON"))
        }

        var issues: [PackIssue] = []
        let id = trimmed(raw.id)
        let name = trimmed(raw.name)
        if raw.format != Pack.formatIdentifier {
            issues.append(PackIssue(field: "format", message: "must be \"\(Pack.formatIdentifier)\""))
        }
        if raw.schemaVersion != Pack.currentSchemaVersion {
            issues.append(PackIssue(field: "schemaVersion", message: "must be \(Pack.currentSchemaVersion)"))
        }
        if id == nil { issues.append(PackIssue(field: "id", message: "is required")) }
        if name == nil { issues.append(PackIssue(field: "name", message: "is required")) }
        if (raw.version ?? 0) < 1 {
            issues.append(PackIssue(field: "version", message: "must be a whole number of at least 1"))
        }
        if !Pack.supportedRulesets.contains(raw.ruleset ?? "") {
            issues.append(PackIssue(field: "ruleset", message: "must be one of: \(Pack.supportedRulesets.joined(separator: ", "))"))
        }
        if raw.entries == nil { issues.append(PackIssue(field: "entries", message: "is required")) }

        var entries: [Entry] = []
        var seenIDs = Set<String>()
        for (index, rawEntry) in (raw.entries ?? []).enumerated() {
            let entryID = trimmed(rawEntry.id)
            let label = entryID ?? "#\(index + 1)"
            var entryIssues: [PackIssue] = []
            func add(_ field: String, _ message: String) {
                entryIssues.append(PackIssue(entryID: label, field: field, message: message))
            }

            if let entryID {
                if !seenIDs.insert(entryID).inserted { add("id", "is used by more than one entry") }
            } else {
                add("id", "is required")
            }
            let entryName = trimmed(rawEntry.name)
            if entryName == nil { add("name", "is required") }
            var category: TermCategory?
            if let rawCategory = rawEntry.category {
                category = TermCategory(rawValue: rawCategory)
                if category == nil {
                    add("category", "must be one of: \(TermCategory.allCases.map(\.rawValue).joined(separator: ", "))")
                }
            } else {
                add("category", "is required")
            }
            let body = trimmed(rawEntry.body)
            if body == nil { add("body", "is required") }
            var displaySize: DisplaySize?
            if let rawSize = rawEntry.displaySize {
                displaySize = DisplaySize(rawValue: rawSize)
                if displaySize == nil { add("displaySize", "must be \"card\" or \"chip\"") }
            }

            if entryIssues.isEmpty, let entryID, let entryName, let category, let body {
                entries.append(Entry(
                    id: entryID,
                    name: entryName,
                    category: category,
                    body: body,
                    subtitle: trimmed(rawEntry.subtitle),
                    aliases: (rawEntry.aliases ?? []).compactMap(trimmed),
                    displaySize: displaySize,
                    facts: rawEntry.facts ?? [],
                    source: trimmed(rawEntry.source)
                ))
            }
            issues += entryIssues
        }

        guard issues.isEmpty, let id, let name, let version = raw.version, let ruleset = raw.ruleset else {
            return .failure(PackValidationError(issues: issues))
        }
        return .success(Pack(id: id, name: name, author: trimmed(raw.author), version: version, ruleset: ruleset, license: trimmed(raw.license), entries: entries))
    }

    private static func failure(_ issue: PackIssue) -> Result<Pack, PackValidationError> {
        .failure(PackValidationError(issues: [issue]))
    }

    private static func trimmed(_ text: String?) -> String? {
        guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    private static func path(_ codingPath: [any CodingKey]) -> String {
        guard !codingPath.isEmpty else { return "file" }
        var result = ""
        for key in codingPath {
            if let index = key.intValue {
                result += "[\(index)]"
            } else {
                result += result.isEmpty ? key.stringValue : ".\(key.stringValue)"
            }
        }
        return result
    }
}

private struct RawPack: Decodable {
    let format: String?
    let schemaVersion: Int?
    let id: String?
    let name: String?
    let author: String?
    let version: Int?
    let ruleset: String?
    let license: String?
    let entries: [RawEntry]?
}

private struct RawEntry: Decodable {
    let id: String?
    let name: String?
    let category: String?
    let body: String?
    let subtitle: String?
    let aliases: [String]?
    let displaySize: String?
    let facts: [Fact]?
    let source: String?
}
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore`
Expected: `PackValidatorTests` (7) and `PackSchemaTests` (1) pass, along with the Task 1 suites.

- [ ] **Step 7: Commit**

```bash
git add Packages/RulesLawyerCore schema
git commit -m "Add pack format, validator, and JSON Schema"
```

---

### Task 3: Display-size inference

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/RulesContent/DisplaySizeResolver.swift`
- Test: `Packages/RulesLawyerCore/Tests/RulesContentTests/DisplaySizeResolverTests.swift`

**Interfaces:**
- Consumes: `Entry`, `DisplaySize`, `Normalizer`
- Produces: `DisplaySizeResolver(everydayWords: Set<String>)` with `resolve(_ entry: Entry) -> DisplaySize`. Sourcing the everyday-word list is the data pipeline plan's job; this type only applies the rule.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/RulesContentTests/DisplaySizeResolverTests.swift`**
```swift
import Testing
@testable import RulesContent

@Suite struct DisplaySizeResolverTests {
    let resolver = DisplaySizeResolver(everydayWords: ["help", "Lucky", "stunned"])

    func entry(_ name: String, size: DisplaySize? = nil) -> Entry {
        Entry(id: name, name: name, category: .feat, body: "Text.", displaySize: size)
    }

    @Test func explicitSizeWins() {
        #expect(resolver.resolve(entry("Stunned", size: .card)) == .card)
    }

    @Test func singleEverydayWordIsChip() {
        #expect(resolver.resolve(entry("Lucky")) == .chip)
        #expect(resolver.resolve(entry("stunned")) == .chip)
    }

    @Test func uncommonSingleWordIsCard() {
        #expect(resolver.resolve(entry("Sharpshooter")) == .card)
    }

    @Test func multiWordNameIsCardEvenWhenWordsAreEveryday() {
        #expect(resolver.resolve(entry("Help Out")) == .card)
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore --filter DisplaySizeResolverTests`
Expected: the build fails with `cannot find 'DisplaySizeResolver' in scope`.

- [ ] **Step 3: Implement the resolver**

**File: `Packages/RulesLawyerCore/Sources/RulesContent/DisplaySizeResolver.swift`**
```swift
public struct DisplaySizeResolver: Sendable {
    private let everydayWords: Set<String>

    public init(everydayWords: Set<String>) {
        self.everydayWords = Set(everydayWords.map(Normalizer.normalize))
    }

    public func resolve(_ entry: Entry) -> DisplaySize {
        if let explicit = entry.displaySize { return explicit }
        let tokens = Normalizer.tokens(entry.name)
        return tokens.count == 1 && everydayWords.contains(tokens[0]) ? .chip : .card
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore --filter DisplaySizeResolverTests`
Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add display size inference"
```

---

### Task 4: Matcher target, derivatives, and matchable terms

**Files:**
- Modify: `Packages/RulesLawyerCore/Package.swift` (full replacement below)
- Create: `Packages/RulesLawyerCore/Sources/TermMatcher/Derivatives.swift`
- Create: `Packages/RulesLawyerCore/Sources/TermMatcher/MatchableTerm.swift`
- Test: `Packages/RulesLawyerCore/Tests/TermMatcherTests/DerivativesTests.swift`

**Interfaces:**
- Consumes: `Normalizer`, `Entry`, `TermKey`, `DisplaySize`
- Produces:
  - `Derivatives.forms(of name: String) -> [String]`. These are extra normalized forms for single-word, letters-only names of 3 or more characters:
    - Names ending in `-ied` add the `-y` form.
    - Other names ending in `-ed` add the base form(s), un-doubling a doubled consonant.
    - Everything else adds `-s`/`-es`, `-ed`/`-d`, and `-ing`.
  - `struct MatchableTerm { key: TermKey; displaySize: DisplaySize; phrases: [String] }`. `phrases` is normalized, de-duplicated, and keeps its order. `MatchableTerm.from(_ entry: Entry, displaySize: DisplaySize)` builds the phrases as the name, then the aliases, then the derivatives.

- [ ] **Step 1: Add the matcher target**

**File: `Packages/RulesLawyerCore/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RulesLawyerCore",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "RulesContent", targets: ["RulesContent"]),
        .library(name: "TermMatcher", targets: ["TermMatcher"]),
    ],
    targets: [
        .target(name: "RulesContent"),
        .target(name: "TermMatcher", dependencies: ["RulesContent"]),
        .testTarget(name: "RulesContentTests", dependencies: ["RulesContent"]),
        .testTarget(name: "TermMatcherTests", dependencies: ["TermMatcher", "RulesContent"]),
    ]
)
```

- [ ] **Step 2: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/TermMatcherTests/DerivativesTests.swift`**
```swift
import Testing
import RulesContent
@testable import TermMatcher

@Suite struct DerivativesTests {
    @Test func addsVerbFormsToPlainWords() {
        #expect(Derivatives.forms(of: "Rage") == ["rages", "raged", "raging"])
        #expect(Derivatives.forms(of: "Dash") == ["dashes", "dashed", "dashing"])
    }

    @Test func addsBaseFormsToPastTenseNames() {
        #expect(Derivatives.forms(of: "Blinded").contains("blind"))
        #expect(Derivatives.forms(of: "Petrified") == ["petrify"])
        #expect(Derivatives.forms(of: "Stunned").contains("stun"))
    }

    @Test func skipsMultiWordShortAndNonLetterNames() {
        #expect(Derivatives.forms(of: "Cure Wounds") == [])
        #expect(Derivatives.forms(of: "Hp") == [])
        #expect(Derivatives.forms(of: "1d8") == [])
    }

    @Test func matchableTermCombinesNameAliasesAndDerivatives() {
        let entry = Entry(id: "blinded", name: "Blinded", category: .condition, body: "Text.", aliases: ["Blind", "can't see"])
        let term = MatchableTerm.from(entry, displaySize: .card)

        #expect(term.key == TermKey(category: .condition, name: "Blinded"))
        #expect(term.displaySize == .card)
        #expect(term.phrases.prefix(3) == ["blinded", "blind", "cant see"])
        #expect(Set(term.phrases).count == term.phrases.count)
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore --filter DerivativesTests`
Expected: the build fails with `cannot find 'Derivatives' in scope` (or SwiftPM reports that `TermMatcher` has no sources).

- [ ] **Step 4: Implement derivatives and matchable terms**

**File: `Packages/RulesLawyerCore/Sources/TermMatcher/Derivatives.swift`**
```swift
import RulesContent

public enum Derivatives {
    public static func forms(of name: String) -> [String] {
        let tokens = Normalizer.tokens(name)
        guard tokens.count == 1, let word = tokens.first, word.count >= 3, word.allSatisfy(\.isLetter) else { return [] }

        var forms: [String] = []
        if word.hasSuffix("ied") {
            forms.append(String(word.dropLast(3)) + "y")
        } else if word.hasSuffix("ed") {
            let base = String(word.dropLast(2))
            forms.append(base)
            forms.append(String(word.dropLast()))
            if let last = base.last, base.count >= 2, base.dropLast().last == last, !"aeiou".contains(last) {
                forms.append(String(base.dropLast()))
            }
        } else {
            let sibilant = ["s", "x", "z", "ch", "sh"].contains { word.hasSuffix($0) }
            let silentE = word.hasSuffix("e")
            forms.append(word + (sibilant ? "es" : "s"))
            forms.append(word + (silentE ? "d" : "ed"))
            forms.append((silentE ? String(word.dropLast()) : word) + "ing")
        }

        var seen: Set<String> = [word]
        return forms.filter { seen.insert($0).inserted }
    }
}
```

**File: `Packages/RulesLawyerCore/Sources/TermMatcher/MatchableTerm.swift`**
```swift
import RulesContent

public struct MatchableTerm: Equatable, Sendable {
    public let key: TermKey
    public let displaySize: DisplaySize
    public let phrases: [String]

    public init(key: TermKey, displaySize: DisplaySize, phrases: [String]) {
        self.key = key
        self.displaySize = displaySize
        var seen = Set<String>()
        self.phrases = phrases.map(Normalizer.normalize).filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    public static func from(_ entry: Entry, displaySize: DisplaySize) -> MatchableTerm {
        MatchableTerm(key: entry.termKey, displaySize: displaySize, phrases: [entry.name] + entry.aliases + Derivatives.forms(of: entry.name))
    }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore --filter DerivativesTests`
Expected: 4 tests pass.

- [ ] **Step 6: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add term matcher derivatives and terms"
```

---

### Task 5: Fuzzy matching and the phrase index

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/TermMatcher/Fuzzy.swift`
- Create: `Packages/RulesLawyerCore/Sources/TermMatcher/PhraseIndex.swift`
- Create: `Packages/RulesLawyerCore/Tests/TermMatcherTests/Fixtures.swift`
- Test: `Packages/RulesLawyerCore/Tests/TermMatcherTests/FuzzyTests.swift`
- Test: `Packages/RulesLawyerCore/Tests/TermMatcherTests/PhraseIndexTests.swift`

**Interfaces:**
- Consumes: `MatchableTerm`, `TermKey`, `DisplaySize`
- Produces:
  - `Fuzzy.editDistance(_:_:) -> Int` (internal)
  - `Fuzzy.matches(heard:phrase:) -> Bool` (internal)
  - `enum FuzzyScope { none, cardsOnly, all }`
  - `struct PhraseMatch: Equatable { keys: Set<TermKey>; tokenRange: Range<Int>; isFuzzy: Bool }`
  - `struct PhraseIndex { init(terms: [MatchableTerm]); terms: [TermKey: MatchableTerm]; func matches(in tokens: [String], fuzzy: FuzzyScope) -> [PhraseMatch] }`. The results never overlap and are sorted by position.

**Rules for treating heard words as a mishearing of a phrase:**
- Same token count, not identical, and each token starts with the same letter.
- The edit distance between the joined strings must be within budget:
  - A single-token phrase of 9+ characters gets 2 edits, and 6 to 8 characters get 1. Shorter phrases get 0, meaning no fuzzy match.
  - A multi-token phrase gets `length / 4` edits.

**Resolving overlapping matches:** longer token span first, then exact before fuzzy, then earlier position, then smallest key.

- [ ] **Step 1: Write the shared test fixtures**

**File: `Packages/RulesLawyerCore/Tests/TermMatcherTests/Fixtures.swift`**
```swift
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
```

- [ ] **Step 2: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/TermMatcherTests/FuzzyTests.swift`**
```swift
import Testing
@testable import TermMatcher

@Suite struct FuzzyTests {
    @Test func computesEditDistance() {
        #expect(Fuzzy.editDistance("kitten", "sitting") == 3)
        #expect(Fuzzy.editDistance("eldridge", "eldritch") == 3)
        #expect(Fuzzy.editDistance("", "abc") == 3)
    }

    @Test func acceptsRealTranscriberMishearingOfMultiWordName() {
        #expect(Fuzzy.matches(heard: ["eldridge", "blast"], phrase: ["eldritch", "blast"]))
    }

    @Test func acceptsSmallSlipsInLongSingleWords() {
        #expect(Fuzzy.matches(heard: ["sanctuery"], phrase: ["sanctuary"]))
        #expect(Fuzzy.matches(heard: ["serch"], phrase: ["search"]))
    }

    @Test func requiresMatchingFirstLetters() {
        #expect(!Fuzzy.matches(heard: ["punishment"], phrase: ["banishment"]))
        #expect(!Fuzzy.matches(heard: ["cold", "person"], phrase: ["hold", "person"]))
    }

    @Test func neverFuzzesShortWordsOrIdenticalText() {
        #expect(!Fuzzy.matches(heard: ["lite"], phrase: ["light"]))
        #expect(!Fuzzy.matches(heard: ["fireball"], phrase: ["fireball"]))
    }
}
```

**File: `Packages/RulesLawyerCore/Tests/TermMatcherTests/PhraseIndexTests.swift`**
```swift
import Testing
import RulesContent
@testable import TermMatcher

@Suite struct PhraseIndexTests {
    func match(_ text: String, _ scope: FuzzyScope = .cardsOnly) -> [PhraseMatch] {
        Fixtures.index.matches(in: Normalizer.tokens(text), fuzzy: scope)
    }

    @Test func longestExactPhraseWins() {
        #expect(match("I cast mass cure wounds") == [
            PhraseMatch(keys: [Fixtures.massCureWounds], tokenRange: 2..<5, isFuzzy: false),
        ])
    }

    @Test func sharedPhraseReturnsEveryKey() {
        #expect(match("the room fills with light").map(\.keys) == [[Fixtures.lightSpell, Fixtures.lightProperty]])
    }

    @Test func aliasesAndDerivativesMatch() {
        #expect(match("he's blind").map(\.keys) == [[Fixtures.blinded]])
        #expect(match("you're stunned").map(\.keys) == [[Fixtures.stunned]])
    }

    @Test func fuzzyCatchesMishearingOfCardTerm() {
        #expect(match("then I cast fireball, an Eldridge blast") == [
            PhraseMatch(keys: [Fixtures.fireball], tokenRange: 3..<4, isFuzzy: false),
            PhraseMatch(keys: [Fixtures.eldritchBlast], tokenRange: 5..<7, isFuzzy: true),
        ])
    }

    @Test func noFuzzyScopeSkipsMishearings() {
        #expect(match("an Eldridge blast", .none) == [])
    }

    @Test func cardsOnlyScopeNeverFuzzesChipTerms() {
        #expect(match("I serch the room", .cardsOnly) == [])
        #expect(match("I serch the room", .all).map(\.keys) == [[Fixtures.search]])
    }

    @Test func returnsMatchesInSpokenOrder() {
        #expect(match("blinded and stunned").map(\.keys) == [[Fixtures.blinded], [Fixtures.stunned]])
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore --filter "FuzzyTests|PhraseIndexTests"`
Expected: the build fails with `cannot find 'PhraseIndex' in scope`.

- [ ] **Step 4: Implement fuzzy matching**

**File: `Packages/RulesLawyerCore/Sources/TermMatcher/Fuzzy.swift`**
```swift
enum Fuzzy {
    static func editDistance(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs), b = Array(rhs)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }

    static func matches(heard: [String], phrase: [String]) -> Bool {
        guard heard.count == phrase.count, heard != phrase else { return false }
        guard zip(heard, phrase).allSatisfy({ $0.first == $1.first }) else { return false }
        let target = phrase.joined(separator: " ")
        let spoken = heard.joined(separator: " ")
        let budget = allowedEdits(phraseLength: target.count, tokenCount: phrase.count)
        guard budget > 0, abs(spoken.count - target.count) <= budget else { return false }
        return editDistance(spoken, target) <= budget
    }

    static func allowedEdits(phraseLength: Int, tokenCount: Int) -> Int {
        if tokenCount == 1 {
            return phraseLength >= 9 ? 2 : (phraseLength >= 6 ? 1 : 0)
        }
        return phraseLength / 4
    }
}
```

- [ ] **Step 5: Implement the phrase index**

**File: `Packages/RulesLawyerCore/Sources/TermMatcher/PhraseIndex.swift`**
```swift
import RulesContent

public enum FuzzyScope: Sendable {
    case none, cardsOnly, all
}

public struct PhraseMatch: Equatable, Sendable {
    public let keys: Set<TermKey>
    public let tokenRange: Range<Int>
    public let isFuzzy: Bool

    public init(keys: Set<TermKey>, tokenRange: Range<Int>, isFuzzy: Bool) {
        self.keys = keys
        self.tokenRange = tokenRange
        self.isFuzzy = isFuzzy
    }
}

public struct PhraseIndex: Sendable {
    public let terms: [TermKey: MatchableTerm]
    private let keysByPhrase: [String: Set<TermKey>]
    private let phrases: [IndexedPhrase]
    private let longestPhrase: Int

    private struct IndexedPhrase: Sendable {
        let tokens: [String]
        let keys: Set<TermKey>
    }

    public init(terms: [MatchableTerm]) {
        var byKey: [TermKey: MatchableTerm] = [:]
        var byPhrase: [String: Set<TermKey>] = [:]
        for term in terms {
            if byKey[term.key] == nil { byKey[term.key] = term }
            for phrase in term.phrases { byPhrase[phrase, default: []].insert(term.key) }
        }
        self.terms = byKey
        self.keysByPhrase = byPhrase
        self.phrases = byPhrase.keys.sorted().map { IndexedPhrase(tokens: $0.split(separator: " ").map(String.init), keys: byPhrase[$0] ?? []) }
        self.longestPhrase = phrases.map(\.tokens.count).max() ?? 0
    }

    public func matches(in tokens: [String], fuzzy scope: FuzzyScope) -> [PhraseMatch] {
        var candidates: [PhraseMatch] = []
        for start in tokens.indices {
            let longest = min(longestPhrase, tokens.count - start)
            for length in stride(from: longest, through: 1, by: -1) {
                if let keys = keysByPhrase[tokens[start..<(start + length)].joined(separator: " ")] {
                    candidates.append(PhraseMatch(keys: keys, tokenRange: start..<(start + length), isFuzzy: false))
                    break
                }
            }
        }
        if scope != .none {
            for phrase in phrases where phrase.tokens.count <= tokens.count {
                let keys = scope == .all ? phrase.keys : phrase.keys.filter { terms[$0]?.displaySize == .card }
                guard !keys.isEmpty else { continue }
                for start in 0...(tokens.count - phrase.tokens.count) {
                    let range = start..<(start + phrase.tokens.count)
                    if Fuzzy.matches(heard: Array(tokens[range]), phrase: phrase.tokens) {
                        candidates.append(PhraseMatch(keys: keys, tokenRange: range, isFuzzy: true))
                    }
                }
            }
        }
        return Self.resolveOverlaps(candidates)
    }

    static func resolveOverlaps(_ candidates: [PhraseMatch]) -> [PhraseMatch] {
        let ranked = candidates.sorted { a, b in
            if a.tokenRange.count != b.tokenRange.count { return a.tokenRange.count > b.tokenRange.count }
            if a.isFuzzy != b.isFuzzy { return !a.isFuzzy }
            if a.tokenRange.lowerBound != b.tokenRange.lowerBound { return a.tokenRange.lowerBound < b.tokenRange.lowerBound }
            return (a.keys.min().map(\.description) ?? "") < (b.keys.min().map(\.description) ?? "")
        }
        var chosen: [PhraseMatch] = []
        for candidate in ranked where !chosen.contains(where: { $0.tokenRange.overlaps(candidate.tokenRange) }) {
            chosen.append(candidate)
        }
        return chosen.sorted { $0.tokenRange.lowerBound < $1.tokenRange.lowerBound }
    }
}
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore --filter "FuzzyTests|PhraseIndexTests"`
Expected: `FuzzyTests` (5) and `PhraseIndexTests` (7) pass.

- [ ] **Step 7: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add phrase index with fuzzy matching"
```

---

### Task 6: Command parser

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/TermMatcher/CommandParser.swift`
- Test: `Packages/RulesLawyerCore/Tests/TermMatcherTests/CommandParserTests.swift`

**Interfaces:**
- Consumes: `Normalizer`, `TermCategory`
- Produces:
  - `struct CommandRequest: Equatable { tokens: [String]; category: TermCategory?; fullTokens: [String]; offset: Int; fullOffset: Int; var isEmpty: Bool }`.
    - `tokens` has the category word removed; `fullTokens` keeps it.
    - `offset` and `fullOffset` are the indices in the parsed input where `tokens` and `fullTokens` begin. The detection engine uses them to place the `asked` highlight.
  - `struct CommandParser { static let defaultWakePhrases: [String]; init(wakePhrases:); func findWake(in tokens: [String]) -> Range<Int>?; func parseRequest(_ tokens: [String]) -> CommandRequest }`

Parsing steps:
1. Strip leading fillers repeatedly (`tell me about`, `look up`, `lookup`, `show me`, `pull up`, `what is`, `what does`, `what are`, `whats`, `how does`, `what`, `the`, `a`, `an`, `about`, `please`).
2. Strip trailing fillers repeatedly (`mean`, `do`, `does`, `work`, `please`).
3. A category word at the end (preferred) or start sets `category` and is removed. A preceding qualifier is removed with it (`magic item`, `weapon property`, `class feature`, `species trait`).

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/TermMatcherTests/CommandParserTests.swift`**
```swift
import Testing
import RulesContent
@testable import TermMatcher

@Suite struct CommandParserTests {
    let parser = CommandParser()

    func wake(_ text: String) -> Range<Int>? { parser.findWake(in: Normalizer.tokens(text)) }
    func parse(_ text: String) -> CommandRequest { parser.parseRequest(Normalizer.tokens(text)) }

    @Test func findsWakePhraseAndCommonMishearings() {
        #expect(wake("Rules, lawyer, look up the light spell.") == 0..<2)
        #expect(wake("rule slayer stunned") == 0..<2)
        #expect(wake("she's such a rules lawyer") == 3..<5)
        #expect(wake("rules are rules") == nil)
    }

    @Test func stripsFillersAndCategoryWord() {
        #expect(parse("look up the light spell") == CommandRequest(tokens: ["light"], category: .spell, fullTokens: ["light", "spell"], offset: 3, fullOffset: 3))
        #expect(parse("what does stunned do") == CommandRequest(tokens: ["stunned"], category: nil, fullTokens: ["stunned"], offset: 2, fullOffset: 2))
    }

    @Test func leadingCategoryWordShiftsOffset() {
        #expect(parse("the condition stunned") == CommandRequest(tokens: ["stunned"], category: .condition, fullTokens: ["condition", "stunned"], offset: 2, fullOffset: 1))
    }

    @Test func keepsFullTokensWhenNameEndsInCategoryWord() {
        #expect(parse("spiritual weapon") == CommandRequest(tokens: ["spiritual"], category: .weapon, fullTokens: ["spiritual", "weapon"], offset: 0, fullOffset: 0))
    }

    @Test func removesTwoWordCategoryPhrases() {
        #expect(parse("the light weapon property").tokens == ["light"])
        #expect(parse("the light weapon property").category == .weaponProperty)
        #expect(parse("bag of holding magic item").tokens == ["bag", "of", "holding"])
    }

    @Test func emptyAfterStrippingIsEmpty() {
        #expect(parse("").isEmpty)
        #expect(parse("please").isEmpty)
        #expect(!parse("toll the dead").isEmpty)
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore --filter CommandParserTests`
Expected: the build fails with `cannot find 'CommandParser' in scope`.

- [ ] **Step 3: Implement the parser**

**File: `Packages/RulesLawyerCore/Sources/TermMatcher/CommandParser.swift`**
```swift
import RulesContent

public struct CommandRequest: Equatable, Sendable {
    public let tokens: [String]
    public let category: TermCategory?
    public let fullTokens: [String]
    public let offset: Int
    public let fullOffset: Int

    public init(tokens: [String], category: TermCategory?, fullTokens: [String], offset: Int, fullOffset: Int) {
        self.tokens = tokens
        self.category = category
        self.fullTokens = fullTokens
        self.offset = offset
        self.fullOffset = fullOffset
    }

    public var isEmpty: Bool { fullTokens.isEmpty }
}

public struct CommandParser: Sendable {
    public static let defaultWakePhrases = [
        "rules lawyer", "rule lawyer", "rules lawyers", "rules liar", "rule liar", "rules layer", "rule slayer",
    ]

    private let wakePhrases: [[String]]

    public init(wakePhrases: [String] = CommandParser.defaultWakePhrases) {
        self.wakePhrases = wakePhrases.map(Normalizer.tokens).filter { !$0.isEmpty }.sorted { $0.count > $1.count }
    }

    public func findWake(in tokens: [String]) -> Range<Int>? {
        for start in tokens.indices {
            for phrase in wakePhrases where start + phrase.count <= tokens.count {
                if Array(tokens[start..<(start + phrase.count)]) == phrase {
                    return start..<(start + phrase.count)
                }
            }
        }
        return nil
    }

    public func parseRequest(_ tokens: [String]) -> CommandRequest {
        var full = tokens
        var fullOffset = 0
        while let filler = Self.leadingFillers.first(where: { full.starts(with: $0) }) {
            full.removeFirst(filler.count)
            fullOffset += filler.count
        }
        while let filler = Self.trailingFillers.first(where: { full.hasSuffix($0) }) {
            full.removeLast(filler.count)
        }

        var stripped = full
        var offset = fullOffset
        var category: TermCategory?
        if let last = stripped.last, let found = Self.categoryWords[last] {
            category = found
            stripped.removeLast()
            if let qualifier = Self.categoryQualifiers[found], stripped.last == qualifier { stripped.removeLast() }
        } else if let first = stripped.first, let found = Self.categoryWords[first] {
            category = found
            stripped.removeFirst()
            offset += 1
        }
        return CommandRequest(tokens: stripped, category: category, fullTokens: full, offset: offset, fullOffset: fullOffset)
    }

    private static let leadingFillers: [[String]] = [
        ["tell", "me", "about"], ["look", "up"], ["lookup"], ["show", "me"], ["pull", "up"],
        ["what", "is"], ["what", "does"], ["what", "are"], ["whats"], ["how", "does"],
        ["what"], ["the"], ["a"], ["an"], ["about"], ["please"],
    ]

    private static let trailingFillers: [[String]] = [["mean"], ["do"], ["does"], ["work"], ["please"]]

    private static let categoryWords: [String: TermCategory] = [
        "spell": .spell, "spells": .spell, "cantrip": .spell, "condition": .condition, "action": .action,
        "feat": .feat, "item": .magicItem, "weapon": .weapon, "property": .weaponProperty, "rule": .rule,
        "feature": .classFeature, "trait": .speciesTrait, "armor": .armor,
    ]

    private static let categoryQualifiers: [TermCategory: String] = [
        .magicItem: "magic", .weaponProperty: "weapon", .classFeature: "class", .speciesTrait: "species",
    ]
}

private extension Array where Element: Equatable {
    func hasSuffix(_ suffix: [Element]) -> Bool {
        count >= suffix.count && Array(self[(count - suffix.count)...]) == suffix
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore --filter CommandParserTests`
Expected: 6 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add Rules Lawyer command parser"
```

---

### Task 7: Detection engine (golden fixtures)

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/TermMatcher/DetectionEngine.swift`
- Test: `Packages/RulesLawyerCore/Tests/TermMatcherTests/DetectionEngineTests.swift`

**Interfaces:**
- Consumes: `PhraseIndex`, `CommandParser`, `CommandRequest` (including `offset` and `fullOffset`), `Normalizer.tokenize`, `Token`, `TermKey`, `DisplaySize`
- Produces:
  - `enum Detection: Equatable { heard(keys: Set<TermKey>, displaySize: DisplaySize); asked(keys: Set<TermKey>); notFound(query: String) }`
  - `struct Highlight: Equatable { enum Kind { card, chip, wake, asked }; range: Range<String.Index>; kind: Kind; keys: Set<TermKey> }`. `range` indexes into `ProcessedSegment.text`. `keys` is empty for `wake`.
  - `struct ProcessedSegment: Equatable { text: String; detections: [Detection]; highlights: [Highlight] }`, with a public memberwise init. Highlights are sorted by position.
  - `struct DetectionEngine { var index: PhraseIndex; var muted: Set<TermKey>; var commandsEnabled: Bool; var followUpWindow: TimeInterval; init(index:muted:commandsEnabled:followUpWindow:parser:); mutating func process(_ segment: String, at now: Date) -> ProcessedSegment }`

**Behavior:**
- **Ambient matching** uses `.cardsOnly` fuzzy matching. Muted keys are removed from each match, and matches left with no keys are dropped. A match is shown as a card if any remaining key is a card.
- **When a wake phrase is found:**
  - The words before it are matched as ambient speech, and those results come first.
  - The words after it are parsed as the request, which resolves to `asked` or `notFound`.
  - If the request is empty *and* the wake phrase began the segment, the engine waits up to `followUpWindow` seconds for the next segment, which then becomes the whole request.
- **Resolving a request** uses `.all` fuzzy matching and ignores mutes. The longest match wins (earliest on a tie), filtered to the requested category. If nothing remains and a category was given, the engine retries with `fullTokens` and no category. Otherwise the result is `notFound(query: fullTokens joined by spaces)`.
- **Highlights:**
  - Every ambient detection gets a `card` or `chip` highlight over its matched words, using the detection's size.
  - The wake phrase gets a `wake` highlight when a request follows it, or when it starts the segment (a bare wake that waits for a follow-up).
  - A resolved request gets an `asked` highlight over the matched name only. A follow-up request is highlighted in its own segment.
  - `notFound` gets no highlight of its own.
  - Muted ambient matches and casual mentions of the wake phrase get nothing.

- [ ] **Step 1: Write the failing golden tests**

**File: `Packages/RulesLawyerCore/Tests/TermMatcherTests/DetectionEngineTests.swift`**
```swift
import Foundation
import Testing
import RulesContent
@testable import TermMatcher

@Suite struct DetectionEngineTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 0)
    func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    func process(_ text: String, muted: Set<TermKey> = [], commandsEnabled: Bool = true) -> ProcessedSegment {
        var engine = DetectionEngine(index: Fixtures.index, muted: muted, commandsEnabled: commandsEnabled)
        return engine.process(text, at: t0)
    }

    func detect(_ text: String, muted: Set<TermKey> = [], commandsEnabled: Bool = true) -> [Detection] {
        process(text, muted: muted, commandsEnabled: commandsEnabled).detections
    }

    func highlights(_ segment: ProcessedSegment) -> [String] {
        segment.highlights.map { "\($0.kind):\(segment.text[$0.range])" }
    }

    func highlights(_ text: String, muted: Set<TermKey> = []) -> [String] {
        highlights(process(text, muted: muted))
    }

    @Test func ambientConditionFromDerivative() {
        #expect(detect("She's blinded.") == [.heard(keys: [Fixtures.blinded], displaySize: .card)])
    }

    @Test func ambientLongestSpellOnly() {
        #expect(detect("I cast mass cure wounds on everyone") == [.heard(keys: [Fixtures.massCureWounds], displaySize: .card)])
    }

    @Test func ambientSharedWordIsOneChip() {
        #expect(detect("the room fills with light") == [.heard(keys: [Fixtures.lightSpell, Fixtures.lightProperty], displaySize: .chip)])
    }

    @Test func ambientCatchesMishearingInSpokenOrder() {
        #expect(detect("Then I cast fireball, an Eldridge blast.") == [
            .heard(keys: [Fixtures.fireball], displaySize: .card),
            .heard(keys: [Fixtures.eldritchBlast], displaySize: .card),
        ])
    }

    @Test func mutedTermsLeaveAmbientButNotCommands() {
        #expect(detect("I help him up", muted: [Fixtures.help]) == [])
        #expect(detect("the room fills with light", muted: [Fixtures.lightSpell]) == [.heard(keys: [Fixtures.lightProperty], displaySize: .chip)])
        #expect(detect("Rules lawyer, help action", muted: [Fixtures.help]) == [.asked(keys: [Fixtures.help])])
    }

    @Test func commandNarrowsByCategory() {
        #expect(detect("Rules, lawyer, look up the light spell.") == [.asked(keys: [Fixtures.lightSpell])])
    }

    @Test func commandFallsBackWhenNameEndsInCategoryWord() {
        #expect(detect("Rules lawyer, spiritual weapon") == [.asked(keys: [Fixtures.spiritualWeapon])])
    }

    @Test func commandStripsQuestionWords() {
        #expect(detect("Rules lawyer, what does stunned do?") == [.asked(keys: [Fixtures.stunned])])
    }

    @Test func ambientBeforeCommandComesFirst() {
        #expect(detect("The goblin is stunned. Rules lawyer, stunned.") == [
            .heard(keys: [Fixtures.stunned], displaySize: .card),
            .asked(keys: [Fixtures.stunned]),
        ])
    }

    @Test func unknownCommandIsNotFound() {
        #expect(detect("Rules lawyer, look up toll the dead") == [.notFound(query: "toll the dead")])
    }

    @Test func casualMentionDoesNothing() {
        var engine = DetectionEngine(index: Fixtures.index)
        #expect(engine.process("Don't be such a rules lawyer.", at: at(0)).detections == [])
        #expect(engine.process("Fireball!", at: at(1)).detections == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func bareWakeWaitsForFollowUpWithinWindow() {
        var engine = DetectionEngine(index: Fixtures.index)
        #expect(engine.process("Rules lawyer.", at: at(0)).detections == [])
        #expect(engine.process("Toll the dead.", at: at(2)).detections == [.notFound(query: "toll the dead")])
    }

    @Test func followUpExpiresAfterWindow() {
        var engine = DetectionEngine(index: Fixtures.index)
        #expect(engine.process("Rules lawyer.", at: at(0)).detections == [])
        #expect(engine.process("Fireball.", at: at(10)).detections == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func disabledCommandsTreatEverythingAsAmbient() {
        #expect(detect("Rules lawyer, fireball", commandsEnabled: false) == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func highlightsAmbientMatchesInOriginalText() {
        #expect(highlights("Then I cast Fireball, an Eldridge blast.") == ["card:Fireball", "card:Eldridge blast"])
        #expect(highlights("I help him up") == ["chip:help"])
        #expect(highlights("I cast vein on the rug.") == [])
    }

    @Test func mutedMatchesAreNotHighlighted() {
        #expect(highlights("I help him up", muted: [Fixtures.help]) == [])
    }

    @Test func highlightsWakePhraseAndAskedNameOnly() {
        #expect(highlights("Rules, lawyer, look up the light spell.") == ["wake:Rules, lawyer", "asked:light"])
        #expect(highlights("Rules lawyer, spiritual weapon") == ["wake:Rules lawyer", "asked:spiritual weapon"])
        #expect(highlights("The goblin is stunned. Rules lawyer, stunned.") == ["card:stunned", "wake:Rules lawyer", "asked:stunned"])
        #expect(highlights("Rules lawyer, look up toll the dead") == ["wake:Rules lawyer"])
    }

    @Test func casualWakeMentionIsNotHighlighted() {
        #expect(highlights("Don't be such a rules lawyer.") == [])
    }

    @Test func followUpHighlightsLandInEachSegment() {
        var engine = DetectionEngine(index: Fixtures.index)
        #expect(highlights(engine.process("Rules lawyer.", at: at(0))) == ["wake:Rules lawyer"])
        #expect(highlights(engine.process("The fireball spell.", at: at(2))) == ["asked:fireball"])
    }

    @Test func highlightKeysMatchTheDetection() {
        let segment = process("the room fills with light")
        #expect(segment.highlights.map(\.keys) == [[Fixtures.lightSpell, Fixtures.lightProperty]])
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore --filter DetectionEngineTests`
Expected: the build fails with `cannot find 'DetectionEngine' in scope`.

- [ ] **Step 3: Implement the engine**

**File: `Packages/RulesLawyerCore/Sources/TermMatcher/DetectionEngine.swift`**
```swift
import Foundation
import RulesContent

public enum Detection: Equatable, Sendable {
    case heard(keys: Set<TermKey>, displaySize: DisplaySize)
    case asked(keys: Set<TermKey>)
    case notFound(query: String)
}

public struct Highlight: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case card, chip, wake, asked
    }

    public let range: Range<String.Index>
    public let kind: Kind
    public let keys: Set<TermKey>

    public init(range: Range<String.Index>, kind: Kind, keys: Set<TermKey>) {
        self.range = range
        self.kind = kind
        self.keys = keys
    }
}

public struct ProcessedSegment: Equatable, Sendable {
    public let text: String
    public let detections: [Detection]
    public let highlights: [Highlight]

    public init(text: String, detections: [Detection], highlights: [Highlight]) {
        self.text = text
        self.detections = detections
        self.highlights = highlights
    }
}

public struct DetectionEngine: Sendable {
    public var index: PhraseIndex
    public var muted: Set<TermKey>
    public var commandsEnabled: Bool
    public var followUpWindow: TimeInterval
    public let parser: CommandParser
    private var awaitingRequestSince: Date?

    public init(
        index: PhraseIndex,
        muted: Set<TermKey> = [],
        commandsEnabled: Bool = true,
        followUpWindow: TimeInterval = 4,
        parser: CommandParser = CommandParser()
    ) {
        self.index = index
        self.muted = muted
        self.commandsEnabled = commandsEnabled
        self.followUpWindow = followUpWindow
        self.parser = parser
    }

    public mutating func process(_ segment: String, at now: Date) -> ProcessedSegment {
        var output = Output(tokens: Normalizer.tokenize(segment))
        let words = output.tokens.map(\.text)

        if let since = awaitingRequestSince {
            awaitingRequestSince = nil
            if commandsEnabled, now.timeIntervalSince(since) <= followUpWindow, !words.isEmpty {
                resolve(parser.parseRequest(words), startingAt: 0, into: &output)
                return output.segment(segment)
            }
        }

        guard commandsEnabled, let wake = parser.findWake(in: words) else {
            ambient(words, into: &output)
            return output.segment(segment)
        }
        ambient(Array(words[..<wake.lowerBound]), into: &output)
        let request = parser.parseRequest(Array(words[wake.upperBound...]))
        if !request.isEmpty {
            output.highlight(wake, .wake, [])
            resolve(request, startingAt: wake.upperBound, into: &output)
        } else if wake.lowerBound == 0 {
            output.highlight(wake, .wake, [])
            awaitingRequestSince = now
        }
        return output.segment(segment)
    }

    private func ambient(_ words: [String], into output: inout Output) {
        for match in index.matches(in: words, fuzzy: .cardsOnly) {
            let keys = match.keys.subtracting(muted)
            guard !keys.isEmpty else { continue }
            let size: DisplaySize = keys.contains { index.terms[$0]?.displaySize == .card } ? .card : .chip
            output.detections.append(.heard(keys: keys, displaySize: size))
            output.highlight(match.tokenRange, size == .card ? .card : .chip, keys)
        }
    }

    private func resolve(_ request: CommandRequest, startingAt start: Int, into output: inout Output) {
        if let best = bestMatch(request.tokens, category: request.category) {
            output.detections.append(.asked(keys: best.keys))
            output.highlight(best.range.shifted(by: start + request.offset), .asked, best.keys)
        } else if request.category != nil, let best = bestMatch(request.fullTokens, category: nil) {
            output.detections.append(.asked(keys: best.keys))
            output.highlight(best.range.shifted(by: start + request.fullOffset), .asked, best.keys)
        } else {
            output.detections.append(.notFound(query: request.fullTokens.joined(separator: " ")))
        }
    }

    private func bestMatch(_ words: [String], category: TermCategory?) -> (range: Range<Int>, keys: Set<TermKey>)? {
        let candidates: [(range: Range<Int>, keys: Set<TermKey>)] = index.matches(in: words, fuzzy: .all).compactMap { match in
            let keys = category.map { wanted in match.keys.filter { $0.category == wanted } } ?? match.keys
            return keys.isEmpty ? nil : (match.tokenRange, keys)
        }
        return candidates.max { $0.range.count < $1.range.count }
    }

    private struct Output {
        let tokens: [Token]
        var detections: [Detection] = []
        var highlights: [Highlight] = []

        mutating func highlight(_ tokenRange: Range<Int>, _ kind: Highlight.Kind, _ keys: Set<TermKey>) {
            let range = tokens[tokenRange.lowerBound].range.lowerBound..<tokens[tokenRange.upperBound - 1].range.upperBound
            highlights.append(Highlight(range: range, kind: kind, keys: keys))
        }

        func segment(_ text: String) -> ProcessedSegment {
            ProcessedSegment(text: text, detections: detections, highlights: highlights.sorted { $0.range.lowerBound < $1.range.lowerBound })
        }
    }
}

private extension Range where Bound == Int {
    func shifted(by offset: Int) -> Range<Int> {
        (lowerBound + offset)..<(upperBound + offset)
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore --filter DetectionEngineTests`
Expected: 20 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add detection engine with highlights"
```

---

### Task 8: Feed model

**Files:**
- Modify: `Packages/RulesLawyerCore/Package.swift` (full replacement below)
- Create: `Packages/RulesLawyerCore/Sources/Feed/FeedItem.swift`
- Create: `Packages/RulesLawyerCore/Sources/Feed/FeedModel.swift`
- Test: `Packages/RulesLawyerCore/Tests/FeedTests/FeedModelTests.swift`

**Interfaces:**
- Consumes: `Detection`, `TermKey`, `DisplaySize`
- Produces:
  - `enum FeedItemKey: Hashable { terms(Set<TermKey>); notFound(String) }`
  - `struct FeedItem: Identifiable { id: FeedItemKey; displaySize: DisplaySize; origin: Origin; lastSurfacedAt: Date; heardCount: Int }`, where `enum Origin { heard, asked, notFound }`. Properties are publicly read-only.
  - `struct FeedModel` with:
    - Read-only state: `resumeAfter`, `pinned: [FeedItem]`, `heard: [FeedItem]` (newest first), `isFrozen`, `selection: FeedItemKey?`, and `newCount: Int`.
    - Methods: `apply(_:at:)`, `touch(at:)`, `select(_:at:)`, `tick(now:)`, `showNew()`, `pin(_:displaySize:at:)`, `unpin(_:)`, `removeTerm(_:) -> RemovedTerm?`, `undoRemove(_:)`, and `clear()`.
  - `struct RemovedTerm: Equatable { term: TermKey }`. Opaque otherwise; it's handed back to `undoRemove`.

**Behavior:**
- **Surfacing**
  - A detection's item moves to the top of `heard`, its count increments, and an `asked` origin is kept. A chip becomes a card if either the old or new size was a card.
  - A pinned item updates in place instead of moving.
  - The reader selection follows a surfaced item if it's a card or a command result; heard chips never take the reader.
- **Freezing**
  - `touch` and `select` freeze the feed.
  - While frozen, `heard` detections queue up, and `newCount` counts the distinct items waiting. `asked` and `notFound` surface immediately.
  - `tick` resumes the feed once `resumeAfter` seconds have passed since the last touch. `showNew` resumes immediately. Resuming applies the queue in order.
- **Pins**
  - `pin` moves the item from `heard` to the end of `pinned`. If the item has never been heard, `pin` creates it with `heardCount` 0.
  - `unpin` puts the item back into `heard` by recency. A pin that was never heard is dropped.
- **Removing a term (mute)**
  - `removeTerm` strips the term from queued detections and from `heard` items; pinned items are left alone. An item left with no terms is removed. An item left with other terms keeps the rest, unless another item already has exactly those terms, in which case the first item is removed.
  - `undoRemove` restores the removed or changed items.
- **Clearing:** `clear` empties `heard` and the queue and keeps pins. The selection is kept only if it's pinned.

- [ ] **Step 1: Add the feed target**

**File: `Packages/RulesLawyerCore/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RulesLawyerCore",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "RulesContent", targets: ["RulesContent"]),
        .library(name: "TermMatcher", targets: ["TermMatcher"]),
        .library(name: "Feed", targets: ["Feed"]),
    ],
    targets: [
        .target(name: "RulesContent"),
        .target(name: "TermMatcher", dependencies: ["RulesContent"]),
        .target(name: "Feed", dependencies: ["RulesContent", "TermMatcher"]),
        .testTarget(name: "RulesContentTests", dependencies: ["RulesContent"]),
        .testTarget(name: "TermMatcherTests", dependencies: ["TermMatcher", "RulesContent"]),
        .testTarget(name: "FeedTests", dependencies: ["Feed", "TermMatcher", "RulesContent"]),
    ]
)
```

- [ ] **Step 2: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/FeedTests/FeedModelTests.swift`**
```swift
import Foundation
import Testing
import RulesContent
import TermMatcher
@testable import Feed

let fireball = TermKey(category: .spell, name: "Fireball")
let stunned = TermKey(category: .condition, name: "Stunned")
let help = TermKey(category: .action, name: "Help")
let concentration = TermKey(category: .rule, name: "Concentration")
let lightSpell = TermKey(category: .spell, name: "Light")
let lightProperty = TermKey(category: .weaponProperty, name: "Light")

let t0 = Date(timeIntervalSinceReferenceDate: 0)
func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }
func heard(_ keys: TermKey..., size: DisplaySize = .card) -> Detection { .heard(keys: Set(keys), displaySize: size) }
func item(_ keys: TermKey...) -> FeedItemKey { .terms(Set(keys)) }

@Suite struct FeedModelTests {
    @Test func cardSurfacesAtTopAndTakesReader() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))

        #expect(feed.heard.map(\.id) == [item(fireball), item(stunned)])
        #expect(feed.selection == item(fireball))
    }

    @Test func chipSurfacesWithoutTakingReader() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(help, size: .chip), at: at(1))

        #expect(feed.heard.map(\.id) == [item(help), item(fireball)])
        #expect(feed.selection == item(fireball))
    }

    @Test func repeatMentionMovesToTopImmediatelyAndCounts() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.apply(heard(stunned), at: at(2))

        #expect(feed.heard.map(\.id) == [item(stunned), item(fireball)])
        #expect(feed.heard[0].heardCount == 2)
        #expect(feed.heard[0].lastSurfacedAt == at(2))
    }

    @Test func touchFreezesAndQueuesHeardTerms() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.touch(at: at(10))
        feed.apply(heard(stunned), at: at(11))
        feed.apply(heard(help, size: .chip), at: at(12))
        feed.apply(heard(stunned), at: at(13))

        #expect(feed.isFrozen)
        #expect(feed.heard.map(\.id) == [item(fireball), item(stunned)])
        #expect(feed.newCount == 2)
    }

    @Test func resumesAfterIdleAndAppliesQueueInOrder() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.touch(at: at(10))
        feed.apply(heard(stunned), at: at(11))

        feed.tick(now: at(29))
        #expect(feed.isFrozen)

        feed.tick(now: at(30))
        #expect(!feed.isFrozen)
        #expect(feed.heard.map(\.id) == [item(stunned), item(fireball)])
        #expect(feed.newCount == 0)
        #expect(feed.selection == item(stunned))
    }

    @Test func touchingAgainExtendsTheFreeze() {
        var feed = FeedModel(resumeAfter: 20)
        feed.touch(at: at(0))
        feed.touch(at: at(15))
        feed.tick(now: at(25))
        #expect(feed.isFrozen)
        feed.tick(now: at(35))
        #expect(!feed.isFrozen)
    }

    @Test func showNewAppliesQueueImmediately() {
        var feed = FeedModel()
        feed.touch(at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.showNew()

        #expect(!feed.isFrozen)
        #expect(feed.heard.map(\.id) == [item(fireball)])
    }

    @Test func commandResultsBreakThroughFreeze() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.touch(at: at(1))
        feed.apply(.asked(keys: [lightSpell]), at: at(2))
        feed.apply(.notFound(query: "toll the dead"), at: at(3))

        #expect(feed.isFrozen)
        #expect(feed.heard.map(\.id) == [.notFound("toll the dead"), item(lightSpell), item(fireball)])
        #expect(feed.heard[1].origin == .asked)
        #expect(feed.heard[1].displaySize == .card)
        #expect(feed.selection == .notFound("toll the dead"))
    }

    @Test func askedOriginSurvivesLaterAmbientMention() {
        var feed = FeedModel()
        feed.apply(.asked(keys: [stunned]), at: at(0))
        feed.apply(heard(stunned), at: at(5))

        #expect(feed.heard[0].origin == .asked)
        #expect(feed.heard[0].heardCount == 2)
    }

    @Test func selectFreezesAndSetsReader() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.select(item(stunned), at: at(2))

        #expect(feed.isFrozen)
        #expect(feed.selection == item(stunned))
    }

    @Test func pinnedItemsStayPinnedWhenHeardAgain() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(stunned), at: at(1))
        feed.pin(item(fireball), displaySize: .card, at: at(2))
        feed.apply(heard(fireball), at: at(3))

        #expect(feed.pinned.map(\.id) == [item(fireball)])
        #expect(feed.pinned[0].heardCount == 2)
        #expect(feed.heard.map(\.id) == [item(stunned)])
    }

    @Test func pinCanRestoreAnUnheardTermAndUnpinDropsIt() {
        var feed = FeedModel()
        feed.pin(item(concentration), displaySize: .card, at: at(0))
        #expect(feed.pinned.map(\.id) == [item(concentration)])
        #expect(feed.pinned[0].heardCount == 0)

        feed.unpin(item(concentration))
        #expect(feed.pinned.isEmpty)
        #expect(feed.heard.isEmpty)
    }

    @Test func unpinReturnsItemByRecency() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(stunned), at: at(5))
        feed.apply(heard(help, size: .chip), at: at(10))
        feed.pin(item(stunned), displaySize: .card, at: at(11))
        feed.unpin(item(stunned))

        #expect(feed.heard.map(\.id) == [item(help), item(stunned), item(fireball)])
    }

    @Test func removeTermDropsItemAndUndoRestoresPosition() throws {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(help, size: .chip), at: at(1))
        feed.apply(heard(stunned), at: at(2))

        let result = feed.removeTerm(help)
        let removed = try #require(result)
        #expect(removed.term == help)
        #expect(feed.heard.map(\.id) == [item(stunned), item(fireball)])

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(stunned), item(help), item(fireball)])
    }

    @Test func removeTermNarrowsSharedItemAndUndoWidensIt() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty, size: .chip), at: at(0))

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        #expect(feed.heard.map(\.id) == [item(lightProperty)])

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(lightSpell, lightProperty)])
    }

    @Test func removeTermAlsoDropsQueuedMentions() {
        var feed = FeedModel()
        feed.touch(at: at(0))
        feed.apply(heard(help, size: .chip), at: at(1))
        _ = feed.removeTerm(help)
        #expect(feed.newCount == 0)
        feed.showNew()
        #expect(feed.heard.isEmpty)
    }

    @Test func removeTermIgnoresPinnedItems() {
        var feed = FeedModel()
        feed.apply(heard(help, size: .chip), at: at(0))
        feed.pin(item(help), displaySize: .chip, at: at(1))
        let result = feed.removeTerm(help)
        #expect(result == nil)
        #expect(feed.pinned.map(\.id) == [item(help)])
    }

    @Test func clearKeepsPins() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(stunned), at: at(1))
        feed.pin(item(fireball), displaySize: .card, at: at(2))
        feed.clear()

        #expect(feed.heard.isEmpty)
        #expect(feed.pinned.map(\.id) == [item(fireball)])
        #expect(feed.selection == nil)
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore --filter FeedModelTests`
Expected: the build fails with `cannot find 'FeedModel' in scope` (or SwiftPM reports that `Feed` has no sources).

- [ ] **Step 4: Implement the feed item**

**File: `Packages/RulesLawyerCore/Sources/Feed/FeedItem.swift`**
```swift
import Foundation
import RulesContent

public enum FeedItemKey: Hashable, Sendable {
    case terms(Set<TermKey>)
    case notFound(String)
}

public struct FeedItem: Equatable, Identifiable, Sendable {
    public enum Origin: Equatable, Sendable {
        case heard, asked, notFound
    }

    public internal(set) var id: FeedItemKey
    public internal(set) var displaySize: DisplaySize
    public internal(set) var origin: Origin
    public internal(set) var lastSurfacedAt: Date
    public internal(set) var heardCount: Int
}
```

- [ ] **Step 5: Implement the feed model**

**File: `Packages/RulesLawyerCore/Sources/Feed/FeedModel.swift`**
```swift
import Foundation
import RulesContent
import TermMatcher

public struct RemovedTerm: Equatable, Sendable {
    public let term: TermKey
    let changes: [Change]

    struct Change: Equatable, Sendable {
        let original: FeedItem
        let index: Int
        let narrowedID: FeedItemKey?
    }
}

public struct FeedModel: Sendable {
    public var resumeAfter: TimeInterval
    public private(set) var pinned: [FeedItem] = []
    public private(set) var heard: [FeedItem] = []
    public private(set) var isFrozen = false
    public private(set) var selection: FeedItemKey?
    private var queued: [QueuedDetection] = []
    private var lastTouchAt: Date?

    private struct QueuedDetection: Sendable {
        let detection: Detection
        let at: Date
    }

    public init(resumeAfter: TimeInterval = 20) {
        self.resumeAfter = resumeAfter
    }

    public var newCount: Int {
        Set(queued.compactMap { Self.key(for: $0.detection) }).count
    }

    public mutating func apply(_ detection: Detection, at now: Date) {
        if case .heard = detection, isFrozen {
            queued.append(QueuedDetection(detection: detection, at: now))
        } else {
            surface(detection, at: now)
        }
    }

    public mutating func touch(at now: Date) {
        isFrozen = true
        lastTouchAt = now
    }

    public mutating func select(_ key: FeedItemKey, at now: Date) {
        touch(at: now)
        selection = key
    }

    public mutating func tick(now: Date) {
        guard isFrozen, let lastTouchAt, now.timeIntervalSince(lastTouchAt) >= resumeAfter else { return }
        resume()
    }

    public mutating func showNew() {
        resume()
    }

    public mutating func pin(_ key: FeedItemKey, displaySize: DisplaySize, at now: Date) {
        guard !pinned.contains(where: { $0.id == key }) else { return }
        if let index = heard.firstIndex(where: { $0.id == key }) {
            pinned.append(heard.remove(at: index))
        } else {
            pinned.append(FeedItem(id: key, displaySize: displaySize, origin: .heard, lastSurfacedAt: now, heardCount: 0))
        }
    }

    public mutating func unpin(_ key: FeedItemKey) {
        guard let index = pinned.firstIndex(where: { $0.id == key }) else { return }
        let item = pinned.remove(at: index)
        guard item.heardCount > 0 else { return }
        let position = heard.firstIndex(where: { $0.lastSurfacedAt < item.lastSurfacedAt }) ?? heard.endIndex
        heard.insert(item, at: position)
    }

    public mutating func removeTerm(_ term: TermKey) -> RemovedTerm? {
        queued = queued.compactMap { queuedItem in
            guard case .heard(let keys, let size) = queuedItem.detection else { return queuedItem }
            let remaining = keys.subtracting([term])
            return remaining.isEmpty ? nil : QueuedDetection(detection: .heard(keys: remaining, displaySize: size), at: queuedItem.at)
        }

        var changes: [RemovedTerm.Change] = []
        var index = 0
        while index < heard.count {
            let original = heard[index]
            guard case .terms(let keys) = original.id, keys.contains(term) else {
                index += 1
                continue
            }
            let remaining = keys.subtracting([term])
            let narrowed = FeedItemKey.terms(remaining)
            if !remaining.isEmpty, !heard.contains(where: { $0.id == narrowed }) {
                heard[index].id = narrowed
                changes.append(RemovedTerm.Change(original: original, index: index, narrowedID: narrowed))
                if selection == original.id { selection = narrowed }
                index += 1
            } else {
                heard.remove(at: index)
                changes.append(RemovedTerm.Change(original: original, index: index, narrowedID: nil))
                if selection == original.id { selection = nil }
            }
        }
        return changes.isEmpty ? nil : RemovedTerm(term: term, changes: changes)
    }

    public mutating func undoRemove(_ removed: RemovedTerm) {
        for change in removed.changes.reversed() {
            if let narrowedID = change.narrowedID, let index = heard.firstIndex(where: { $0.id == narrowedID }) {
                heard[index] = change.original
            } else if !heard.contains(where: { $0.id == change.original.id }) {
                heard.insert(change.original, at: min(change.index, heard.count))
            }
        }
    }

    public mutating func clear() {
        heard = []
        queued = []
        if let selection, !pinned.contains(where: { $0.id == selection }) {
            self.selection = nil
        }
    }

    private mutating func resume() {
        isFrozen = false
        lastTouchAt = nil
        let pending = queued
        queued = []
        for queuedItem in pending {
            surface(queuedItem.detection, at: queuedItem.at)
        }
    }

    private mutating func surface(_ detection: Detection, at now: Date) {
        guard let key = Self.key(for: detection) else { return }
        let size: DisplaySize = switch detection {
        case .heard(_, let displaySize): displaySize
        case .asked, .notFound: .card
        }
        let origin: FeedItem.Origin = switch detection {
        case .heard: .heard
        case .asked: .asked
        case .notFound: .notFound
        }

        if let index = pinned.firstIndex(where: { $0.id == key }) {
            pinned[index].heardCount += 1
            pinned[index].lastSurfacedAt = now
            if origin != .heard { pinned[index].origin = origin }
        } else {
            var item = FeedItem(id: key, displaySize: size, origin: origin, lastSurfacedAt: now, heardCount: 1)
            if let index = heard.firstIndex(where: { $0.id == key }) {
                let existing = heard.remove(at: index)
                item.heardCount = existing.heardCount + 1
                if origin == .heard { item.origin = existing.origin }
                if existing.displaySize == .card { item.displaySize = .card }
            }
            heard.insert(item, at: 0)
        }

        if origin != .heard || size == .card {
            selection = key
        }
    }

    static func key(for detection: Detection) -> FeedItemKey? {
        switch detection {
        case .heard(let keys, _), .asked(let keys):
            keys.isEmpty ? nil : .terms(keys)
        case .notFound(let query):
            .notFound(query)
        }
    }
}
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore --filter FeedModelTests`
Expected: 18 tests pass.

- [ ] **Step 7: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add feed model with freeze, pins, and mute"
```

---

### Task 9: Feed rows (chip grouping)

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/Feed/FeedRows.swift`
- Test: `Packages/RulesLawyerCore/Tests/FeedTests/FeedRowsTests.swift`

**Interfaces:**
- Consumes: `FeedItem`, `FeedItemKey`
- Produces:
  - `enum FeedRow: Identifiable { item(FeedItem); chipGroup([FeedItem]) }`. Its `id` is the item's key, or the group's first item's key.
  - `FeedRows.chipGroupWindow` (60 seconds)
  - `FeedRows.build(_ items: [FeedItem]) -> [FeedRow]`
- **Grouping rule:** consecutive *heard* chips are grouped together while each one surfaced within 60 seconds of the group's first (newest) item. Cards and command results are always their own rows.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/FeedTests/FeedRowsTests.swift`**
```swift
import Foundation
import Testing
import RulesContent
@testable import Feed

@Suite struct FeedRowsTests {
    func feedItem(_ key: TermKey, _ size: DisplaySize, _ seconds: TimeInterval, origin: FeedItem.Origin = .heard) -> FeedItem {
        FeedItem(id: .terms([key]), displaySize: size, origin: origin, lastSurfacedAt: at(seconds), heardCount: 1)
    }

    @Test func groupsConsecutiveChipsWithinAMinute() {
        let items = [
            feedItem(help, .chip, 100),
            feedItem(lightSpell, .chip, 90),
            feedItem(fireball, .card, 80),
            feedItem(stunned, .chip, 70),
        ]

        #expect(FeedRows.build(items) == [
            .chipGroup([items[0], items[1]]),
            .item(items[2]),
            .chipGroup([items[3]]),
        ])
    }

    @Test func startsNewGroupAfterTheWindow() {
        let items = [
            feedItem(help, .chip, 200),
            feedItem(lightSpell, .chip, 150),
            feedItem(lightProperty, .chip, 130),
        ]

        #expect(FeedRows.build(items) == [
            .chipGroup([items[0], items[1]]),
            .chipGroup([items[2]]),
        ])
    }

    @Test func askedItemsAreNeverGrouped() {
        let items = [
            feedItem(help, .chip, 100),
            feedItem(lightSpell, .chip, 95, origin: .asked),
        ]

        #expect(FeedRows.build(items) == [.chipGroup([items[0]]), .item(items[1])])
    }

    @Test func rowIDsComeFromFirstItem() {
        let items = [feedItem(help, .chip, 10), feedItem(lightSpell, .chip, 5)]
        #expect(FeedRows.build(items).map(\.id) == [.terms([help])])
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore --filter FeedRowsTests`
Expected: the build fails with `cannot find 'FeedRows' in scope`.

- [ ] **Step 3: Implement feed rows**

**File: `Packages/RulesLawyerCore/Sources/Feed/FeedRows.swift`**
```swift
import Foundation
import RulesContent

public enum FeedRow: Equatable, Identifiable, Sendable {
    case item(FeedItem)
    case chipGroup([FeedItem])

    public var id: FeedItemKey {
        switch self {
        case .item(let item): item.id
        case .chipGroup(let items): items[0].id
        }
    }
}

public enum FeedRows {
    public static let chipGroupWindow: TimeInterval = 60

    public static func build(_ items: [FeedItem]) -> [FeedRow] {
        var rows: [FeedRow] = []
        var group: [FeedItem] = []
        for item in items {
            let groupable = item.displaySize == .chip && item.origin == .heard
            if groupable, let first = group.first, first.lastSurfacedAt.timeIntervalSince(item.lastSurfacedAt) <= chipGroupWindow {
                group.append(item)
                continue
            }
            if !group.isEmpty {
                rows.append(.chipGroup(group))
                group = []
            }
            if groupable {
                group = [item]
            } else {
                rows.append(.item(item))
            }
        }
        if !group.isEmpty { rows.append(.chipGroup(group)) }
        return rows
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore --filter FeedRowsTests`
Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add chip grouping for feed rows"
```

---

### Task 10: Transcript buffer for the live strip

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/Feed/TranscriptBuffer.swift`
- Test: `Packages/RulesLawyerCore/Tests/FeedTests/TranscriptBufferTests.swift`

**Interfaces:**
- Consumes: `ProcessedSegment` (from Task 7)
- Produces: `struct TranscriptBuffer { struct Line: Equatable { segment: ProcessedSegment; at: Date }; var window: TimeInterval (default 60); lines: [Line] (oldest first, read-only); volatile: String? (read-only); mutating func append(_ segment: ProcessedSegment, at now: Date); mutating func setVolatile(_ text: String?); mutating func prune(now: Date) }`

**Behavior:**
- `append` adds the finalized line, clears the volatile line (its final text has just arrived), and prunes relative to `now`.
- `setVolatile` replaces the in-progress line. Blank or `nil` text clears it.
- `prune` drops lines more than `window` seconds older than `now`. A line exactly `window` seconds old stays.
- The buffer lives in memory only. Nothing here is written anywhere.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/FeedTests/TranscriptBufferTests.swift`**
```swift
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
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore --filter TranscriptBufferTests`
Expected: the build fails with `cannot find 'TranscriptBuffer' in scope`.

- [ ] **Step 3: Implement the buffer**

**File: `Packages/RulesLawyerCore/Sources/Feed/TranscriptBuffer.swift`**
```swift
import Foundation
import TermMatcher

public struct TranscriptBuffer: Sendable {
    public struct Line: Equatable, Sendable {
        public let segment: ProcessedSegment
        public let at: Date
    }

    public var window: TimeInterval
    public private(set) var lines: [Line] = []
    public private(set) var volatile: String?

    public init(window: TimeInterval = 60) {
        self.window = window
    }

    public mutating func append(_ segment: ProcessedSegment, at now: Date) {
        lines.append(Line(segment: segment, at: now))
        volatile = nil
        prune(now: now)
    }

    public mutating func setVolatile(_ text: String?) {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        volatile = trimmed.isEmpty ? nil : text
    }

    public mutating func prune(now: Date) {
        lines.removeAll { now.timeIntervalSince($0.at) > window }
    }
}
```

- [ ] **Step 4: Run the full suite**

Run: `swift test --package-path Packages/RulesLawyerCore`
Expected: every suite passes, 89 tests in total: Normalizer 5, TermKey 4, PackValidator 7, PackSchema 1, DisplaySizeResolver 4, Derivatives 4, Fuzzy 5, PhraseIndex 7, CommandParser 6, DetectionEngine 20, FeedModel 18, FeedRows 4, and TranscriptBuffer 4.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add transcript buffer for the live strip"
```
