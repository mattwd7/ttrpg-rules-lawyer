# Phase 0 Speech Evaluation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a macOS command-line tool that transcribes a recorded table session with Apple's on-device `SpeechTranscriber` and scores how well rules terms and the "Rules Lawyer" wake phrase survive transcription. Then use it to make the spec's phase 0 go/no-go call.

**Architecture:** A standalone Swift package at `tools/eval-harness` with two targets:
- **`EvalCore`** is pure logic, fully unit-tested: text normalization, transcript file I/O, a naive phrase matcher, scoring, and report formatting.
- **`EvalHarness`** is a thin `swift-argument-parser` executable with two subcommands. `transcribe` runs audio through `SpeechTranscriber` and writes JSON Lines. `score` compares a transcript against hand labels.

Transcribing and scoring are separate steps, so scoring can be re-run quickly without re-transcribing an hour of audio.

**Tech Stack:** Swift 6.4 (Xcode 27.2), Swift Package Manager, Swift Testing, Apple `Speech` (`SpeechAnalyzer` / `SpeechTranscriber`, macOS 26+), `swift-argument-parser` 1.5+.

**Spec:** [`docs/superpowers/specs/2026-12-08-rules-lawyer-v1-design.md`](../specs/2026-12-08-rules-lawyer-v1-design.md), section "Phase 0: speech recognition test."

## Global Constraints

- Deployment target: macOS 26.0 (`platforms: [.macOS("26.0")]`); swift-tools-version 6.0 (Swift 6 language mode).
- No audio and no transcript of a real session is ever committed. `tools/eval-harness/recordings/` is git-ignored. Recordings may be kept locally for re-scoring.
- The pass bar is copied from the spec: **at least 80% of card terms caught** and **the wake phrase recognized at least 90% of the time**.
- The match tolerance between a labeled mention and a transcript segment is ±10 seconds.
- Normalization rules match the spec: lowercase, fold diacritics, drop apostrophes (straight and curly), turn every other non-alphanumeric character into a space, collapse whitespace.
- Phase 0 uses a deliberately **naive exact-phrase matcher**, with no fuzzy matching. It measures raw transcription quality. The real `TermMatcher` (core logic plan) replaces it later.
- **Deferred to the Listening plan** (they need a running iPad app, not a Mac tool): battery and thermal over one hour, and live finalization latency.
- Commit messages: imperative mood, subject under 50 characters, no trailers.

## Verified API facts (Speech framework, Xcode 27.2 SDK)

These were confirmed against the SDK's `Speech.swiftinterface`, and by a scratch build that transcribed a `say`-generated clip on this Mac.

- `SpeechTranscriber(locale:transcriptionOptions:reportingOptions:attributeOptions:)`. The preset is named `.transcription`. The WWDC25 `.offlineTranscription` name no longer exists.
- `SpeechTranscriber.isAvailable` is a synchronous `static var Bool`. `SpeechTranscriber.supportedLocales` is `static var [Locale] { get async }`.
- `AssetInventory.assetInstallationRequest(supporting: [SpeechModule]) async throws -> AssetInstallationRequest?`, then `downloadAndInstall()`.
- `SpeechAnalyzer(modules:)`; `analyzeSequence(from: AVAudioFile) async throws -> CMTime?`; `finalizeAndFinish(through: CMTime)`; `cancelAndFinishNow()`.
- `SpeechTranscriber.Result` has `range: CMTimeRange` and `text: AttributedString`. The `.audioTimeRange` attribute option is not needed to get segment times.
- `SpeechTranscriber` exposes no custom vocabulary (`contextualStrings` is only documented for `DictationTranscriber`).
- `assetInstallationRequest` returns a request even when the model is already installed. `downloadAndInstall()` is then a fast no-op. In a UI, check `AssetInventory.status(forModules:) != .installed` first, or a "downloading" message shows on every start (seen on an iPad 9th gen with `DictationTranscriber`).
- **Verification:** every file block in this plan was extracted and built in a scratch copy. All 24 tests passed, and the Task 6 smoke runs produced the expected outputs.
- Sample output from the scratch run: `"Rules, lawyer, look up the light spell."` and `"Then I cast fireball, an Eldridge blast."`. Both are useful reminders of why normalization and alias discovery matter.

## File Structure

| Path | Responsibility |
|---|---|
| `tools/eval-harness/Package.swift` | Package manifest |
| `tools/eval-harness/Sources/EvalCore/Normalizer.swift` | Text normalization and tokenizing |
| `tools/eval-harness/Sources/EvalCore/Models.swift` | `TranscriptSegment`, `TermKind`, `TermSpec`, `LabeledMention`, `Labels` |
| `tools/eval-harness/Sources/EvalCore/TranscriptIO.swift` | Read and write transcript JSON Lines |
| `tools/eval-harness/Sources/EvalCore/NaiveMatcher.swift` | Exact, longest-first phrase detection producing `TermDetection` |
| `tools/eval-harness/Sources/EvalCore/Scorer.swift` | `ScoreReport`, `Miss`, `Scorer` |
| `tools/eval-harness/Sources/EvalCore/ReportFormatter.swift` | Human-readable report |
| `tools/eval-harness/Sources/EvalHarness/EvalHarness.swift` | `@main` root command |
| `tools/eval-harness/Sources/EvalHarness/Transcribe.swift` | `transcribe` subcommand (Speech framework) |
| `tools/eval-harness/Sources/EvalHarness/Score.swift` | `score` subcommand |
| `tools/eval-harness/Tests/EvalCoreTests/*.swift` | One test file per `EvalCore` source file |
| `tools/eval-harness/terms.json` | Seed list of terms to evaluate |
| `tools/eval-harness/README.md` | Recording, labeling, and scoring protocol |
| `docs/phase0-results.md` | Results and the go/no-go decision (written in Task 8) |

---

### Task 1: Package scaffold and normalizer

**Files:**
- Create: `tools/eval-harness/Package.swift`
- Create: `tools/eval-harness/Sources/EvalCore/Normalizer.swift`
- Test: `tools/eval-harness/Tests/EvalCoreTests/NormalizerTests.swift`
- Modify: `.gitignore`

**Interfaces:**
- Produces: `Normalizer.normalize(_ text: String) -> String` and `Normalizer.tokens(_ text: String) -> [String]`

- [ ] **Step 1: Confirm the toolchain works**

Run: `swift --version`
Expected: `Apple Swift version 6.4.2` (or newer), not an Xcode license error. If you see a license error, stop and ask the user to run `sudo xcodebuild -license accept`.

- [ ] **Step 2: Create the package manifest**

**File: `tools/eval-harness/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EvalHarness",
    platforms: [.macOS("26.0")],
    targets: [
        .target(name: "EvalCore"),
        .testTarget(name: "EvalCoreTests", dependencies: ["EvalCore"]),
    ]
)
```

- [ ] **Step 3: Write the failing tests**

**File: `tools/eval-harness/Tests/EvalCoreTests/NormalizerTests.swift`**
```swift
import Testing
@testable import EvalCore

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

    @Test func tokensOfPunctuationOnlyIsEmpty() {
        #expect(Normalizer.tokens(" ... ") == [])
    }
}
```

- [ ] **Step 4: Run the tests to verify they fail**

Run: `swift test --package-path tools/eval-harness --filter NormalizerTests`
Expected: the build fails with `cannot find 'Normalizer' in scope`. (SwiftPM may first complain that target `EvalCore` has no sources. Either failure is fine.)

- [ ] **Step 5: Implement the normalizer**

**File: `tools/eval-harness/Sources/EvalCore/Normalizer.swift`**
```swift
import Foundation

public enum Normalizer {
    public static func normalize(_ text: String) -> String {
        let folded = text.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
        var scalars = String.UnicodeScalarView()
        for scalar in folded.unicodeScalars {
            if apostrophes.contains(scalar) { continue }
            scalars.append(CharacterSet.alphanumerics.contains(scalar) ? scalar : " ")
        }
        return String(scalars).split(separator: " ").joined(separator: " ")
    }

    public static func tokens(_ text: String) -> [String] {
        normalize(text).split(separator: " ").map(String.init)
    }

    private static let apostrophes: Set<Unicode.Scalar> = ["'", "\u{2018}", "\u{2019}"]
}
```

- [ ] **Step 6: Run the tests to verify they pass**

Run: `swift test --package-path tools/eval-harness --filter NormalizerTests`
Expected: `✔ Suite NormalizerTests passed`, with 5 tests.

- [ ] **Step 7: Ignore build output and recordings**

Replace the contents of `.gitignore` with:

**File: `.gitignore`**
```gitignore
.DS_Store
.superpowers/
.build/
.swiftpm/
tools/eval-harness/recordings/
```

- [ ] **Step 8: Commit**

```bash
git add .gitignore tools/eval-harness/Package.swift tools/eval-harness/Sources/EvalCore/Normalizer.swift tools/eval-harness/Tests/EvalCoreTests/NormalizerTests.swift
git commit -m "Add eval harness package and normalizer"
```

---

### Task 2: Models and transcript file I/O

**Files:**
- Create: `tools/eval-harness/Sources/EvalCore/Models.swift`
- Create: `tools/eval-harness/Sources/EvalCore/TranscriptIO.swift`
- Test: `tools/eval-harness/Tests/EvalCoreTests/TranscriptIOTests.swift`

**Interfaces:**
- Consumes: nothing beyond Foundation
- Produces:
  - `struct TranscriptSegment { start: Double; end: Double; text: String }` (Codable)
  - `enum TermKind: String { card, chip, wake }`
  - `struct TermSpec { name: String; kind: TermKind; aliases: [String]?; var phrases: [String] }`
  - `struct LabeledMention { time: Double; term: String }`
  - `struct Labels { windowStart: Double; windowEnd: Double; mentions: [LabeledMention] }`
  - `TranscriptIO.write(_ segments: [TranscriptSegment], to url: URL) throws`
  - `TranscriptIO.read(from url: URL) throws -> [TranscriptSegment]`

- [ ] **Step 1: Write the failing tests**

**File: `tools/eval-harness/Tests/EvalCoreTests/TranscriptIOTests.swift`**
```swift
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
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path tools/eval-harness --filter TranscriptIOTests`
Expected: the build fails with `cannot find 'TranscriptSegment' in scope`.

- [ ] **Step 3: Implement the models**

**File: `tools/eval-harness/Sources/EvalCore/Models.swift`**
```swift
import Foundation

public struct TranscriptSegment: Codable, Equatable, Sendable {
    public let start: Double
    public let end: Double
    public let text: String

    public init(start: Double, end: Double, text: String) {
        self.start = start
        self.end = end
        self.text = text
    }
}

public enum TermKind: String, Codable, Sendable {
    case card, chip, wake
}

public struct TermSpec: Codable, Equatable, Sendable {
    public let name: String
    public let kind: TermKind
    public let aliases: [String]?

    public init(name: String, kind: TermKind, aliases: [String]? = nil) {
        self.name = name
        self.kind = kind
        self.aliases = aliases
    }

    public var phrases: [String] { [name] + (aliases ?? []) }
}

public struct LabeledMention: Codable, Equatable, Sendable {
    public let time: Double
    public let term: String

    public init(time: Double, term: String) {
        self.time = time
        self.term = term
    }
}

public struct Labels: Codable, Equatable, Sendable {
    public let windowStart: Double
    public let windowEnd: Double
    public let mentions: [LabeledMention]

    public init(windowStart: Double, windowEnd: Double, mentions: [LabeledMention]) {
        self.windowStart = windowStart
        self.windowEnd = windowEnd
        self.mentions = mentions
    }
}
```

- [ ] **Step 4: Implement transcript I/O**

**File: `tools/eval-harness/Sources/EvalCore/TranscriptIO.swift`**
```swift
import Foundation

public enum TranscriptIO {
    public static func write(_ segments: [TranscriptSegment], to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let lines = try segments.map { String(decoding: try encoder.encode($0), as: UTF8.self) }
        try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    public static func read(from url: URL) throws -> [TranscriptSegment] {
        let decoder = JSONDecoder()
        return try String(contentsOf: url, encoding: .utf8)
            .split(separator: "\n")
            .map { try decoder.decode(TranscriptSegment.self, from: Data($0.utf8)) }
    }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `swift test --package-path tools/eval-harness --filter TranscriptIOTests`
Expected: `✔ Suite TranscriptIOTests passed`, with 3 tests.

- [ ] **Step 6: Commit**

```bash
git add tools/eval-harness/Sources/EvalCore/Models.swift tools/eval-harness/Sources/EvalCore/TranscriptIO.swift tools/eval-harness/Tests/EvalCoreTests/TranscriptIOTests.swift
git commit -m "Add eval models and transcript I/O"
```

---

### Task 3: Naive phrase matcher

**Files:**
- Create: `tools/eval-harness/Sources/EvalCore/NaiveMatcher.swift`
- Test: `tools/eval-harness/Tests/EvalCoreTests/NaiveMatcherTests.swift`

**Interfaces:**
- Consumes: `Normalizer.tokens`, `TermSpec`, `TranscriptSegment`
- Produces:
  - `struct TermDetection { term: String; kind: TermKind; start: Double; end: Double; segmentText: String }`. `term` is the `TermSpec.name`, even when an alias matched.
  - `NaiveMatcher(terms: [TermSpec])` with `detections(in segments: [TranscriptSegment]) -> [TermDetection]`. Detections come back in segment order, then word order. Longer phrases claim words first; a word can be claimed only once.

- [ ] **Step 1: Write the failing tests**

**File: `tools/eval-harness/Tests/EvalCoreTests/NaiveMatcherTests.swift`**
```swift
import Testing
@testable import EvalCore

@Suite struct NaiveMatcherTests {
    let terms = [
        TermSpec(name: "Cure Wounds", kind: .card),
        TermSpec(name: "Mass Cure Wounds", kind: .card),
        TermSpec(name: "Blinded", kind: .card, aliases: ["blind"]),
        TermSpec(name: "Light", kind: .chip),
        TermSpec(name: "Rules Lawyer", kind: .wake, aliases: ["rule lawyer"]),
    ]

    func names(_ text: String) -> [String] {
        NaiveMatcher(terms: terms)
            .detections(in: [TranscriptSegment(start: 0, end: 5, text: text)])
            .map(\.term)
    }

    @Test func longerPhraseClaimsWordsFirst() {
        #expect(names("I cast mass cure wounds, then cure wounds") == ["Mass Cure Wounds", "Cure Wounds"])
    }

    @Test func aliasReportsCanonicalName() {
        #expect(names("he's blind now") == ["Blinded"])
    }

    @Test func matchesAcrossTranscriberPunctuation() {
        #expect(names("Rules, lawyer, look up the light spell.") == ["Rules Lawyer", "Light"])
    }

    @Test func requiresWholeWords() {
        #expect(names("a highlight reel") == [])
    }

    @Test func carriesSegmentTimingAndText() {
        let detections = NaiveMatcher(terms: terms).detections(in: [
            TranscriptSegment(start: 12, end: 15.5, text: "She's blinded."),
        ])
        #expect(detections == [TermDetection(term: "Blinded", kind: .card, start: 12, end: 15.5, segmentText: "She's blinded.")])
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path tools/eval-harness --filter NaiveMatcherTests`
Expected: the build fails with `cannot find 'NaiveMatcher' in scope`.

- [ ] **Step 3: Implement the matcher**

**File: `tools/eval-harness/Sources/EvalCore/NaiveMatcher.swift`**
```swift
public struct TermDetection: Equatable, Sendable {
    public let term: String
    public let kind: TermKind
    public let start: Double
    public let end: Double
    public let segmentText: String
}

public struct NaiveMatcher: Sendable {
    private let phrases: [(tokens: [String], spec: TermSpec)]

    public init(terms: [TermSpec]) {
        let all = terms.flatMap { spec in
            spec.phrases.map { (tokens: Normalizer.tokens($0), spec: spec) }
        }
        phrases = all.filter { !$0.tokens.isEmpty }.sorted { $0.tokens.count > $1.tokens.count }
    }

    public func detections(in segments: [TranscriptSegment]) -> [TermDetection] {
        segments.flatMap { segment in
            let tokens = Normalizer.tokens(segment.text)
            var claimed = Array(repeating: false, count: tokens.count)
            var hits: [(position: Int, spec: TermSpec)] = []
            for (phraseTokens, spec) in phrases where phraseTokens.count <= tokens.count {
                for start in 0...(tokens.count - phraseTokens.count) {
                    let range = start..<(start + phraseTokens.count)
                    if !claimed[range].contains(true), Array(tokens[range]) == phraseTokens {
                        range.forEach { claimed[$0] = true }
                        hits.append((start, spec))
                    }
                }
            }
            return hits.sorted { $0.position < $1.position }.map {
                TermDetection(term: $0.spec.name, kind: $0.spec.kind, start: segment.start, end: segment.end, segmentText: segment.text)
            }
        }
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path tools/eval-harness --filter NaiveMatcherTests`
Expected: `✔ Suite NaiveMatcherTests passed`, with 5 tests.

- [ ] **Step 5: Commit**

```bash
git add tools/eval-harness/Sources/EvalCore/NaiveMatcher.swift tools/eval-harness/Tests/EvalCoreTests/NaiveMatcherTests.swift
git commit -m "Add naive phrase matcher for eval"
```

---

### Task 4: Scorer

**Files:**
- Create: `tools/eval-harness/Sources/EvalCore/Scorer.swift`
- Test: `tools/eval-harness/Tests/EvalCoreTests/ScorerTests.swift`

**Interfaces:**
- Consumes: `TranscriptSegment`, `TermSpec`, `TermKind`, `Labels`, `LabeledMention`, `TermDetection`, `Normalizer.normalize`
- Produces:
  - `struct Miss { mention: LabeledMention; kind: TermKind; nearbyText: String }`
  - `struct ScoreReport` with stored `cardMentions, cardHits, cardDetections, cardTruePositives, chipDetections, wakeMentions, wakeHits: Int`, `misses: [Miss]`, and `falseAlarms: [TermDetection]`. Computed: `cardRecall: Double?`, `cardPrecision: Double?`, `wakeRecall: Double?`, `passes: Bool`.
  - `Scorer.tolerance: Double` (10)
  - `Scorer.unknownTerms(labels:terms:) -> [String]`
  - `Scorer.score(segments:detections:labels:terms:) -> ScoreReport`

Scoring rules:
- Only detections overlapping `[windowStart, windowEnd]` count.
- A labeled mention is caught by an unused detection of the same term when `detection.start - 10 <= mention.time <= detection.end + 10`.
- Chip mentions are not scored; chip detections are only counted.
- Card detections that catch no mention are false alarms.
- `passes` requires card recall of at least 0.8 and wake recall of at least 0.9. A recall with no mentions (`nil`) counts as failing.

- [ ] **Step 1: Write the failing tests**

**File: `tools/eval-harness/Tests/EvalCoreTests/ScorerTests.swift`**
```swift
import Testing
@testable import EvalCore

@Suite struct ScorerTests {
    let terms = [
        TermSpec(name: "Blinded", kind: .card),
        TermSpec(name: "Fireball", kind: .card),
        TermSpec(name: "Eldritch Blast", kind: .card),
        TermSpec(name: "Shield", kind: .card),
        TermSpec(name: "Light", kind: .chip),
        TermSpec(name: "Help", kind: .chip),
        TermSpec(name: "Dash", kind: .chip),
        TermSpec(name: "Rules Lawyer", kind: .wake),
    ]

    let segments = [
        TranscriptSegment(start: 0, end: 5, text: "The goblin is blinded."),
        TranscriptSegment(start: 5, end: 9, text: "Rules, lawyer, look up the light spell."),
        TranscriptSegment(start: 180, end: 186, text: "I cast Eldridge blast."),
        TranscriptSegment(start: 300, end: 305, text: "I cast fireball."),
        TranscriptSegment(start: 400, end: 404, text: "I help him and dash."),
        TranscriptSegment(start: 450, end: 452, text: "Hold up your shield."),
        TranscriptSegment(start: 900, end: 903, text: "Another fireball, outside the window."),
    ]

    let labels = Labels(windowStart: 0, windowEnd: 600, mentions: [
        LabeledMention(time: 3, term: "Blinded"),
        LabeledMention(time: 6, term: "Rules Lawyer"),
        LabeledMention(time: 183, term: "Eldritch Blast"),
        LabeledMention(time: 302, term: "Fireball"),
        LabeledMention(time: 401, term: "Help"),
    ])

    func report() -> ScoreReport {
        let detections = NaiveMatcher(terms: terms).detections(in: segments)
        return Scorer.score(segments: segments, detections: detections, labels: labels, terms: terms)
    }

    @Test func countsCardRecallAndMisses() {
        let r = report()
        #expect(r.cardMentions == 3)
        #expect(r.cardHits == 2)
        #expect(r.cardRecall == 2.0 / 3.0)
        #expect(r.misses == [Miss(mention: LabeledMention(time: 183, term: "Eldritch Blast"), kind: .card, nearbyText: "I cast Eldridge blast.")])
    }

    @Test func countsPrecisionAndFalseAlarmsInsideWindowOnly() {
        let r = report()
        #expect(r.cardDetections == 3)
        #expect(r.cardTruePositives == 2)
        #expect(r.falseAlarms.map(\.term) == ["Shield"])
    }

    @Test func countsChipDetectionsWithoutScoringChipMentions() {
        #expect(report().chipDetections == 3)
    }

    @Test func scoresWakePhrase() {
        let r = report()
        #expect(r.wakeMentions == 1)
        #expect(r.wakeHits == 1)
        #expect(r.wakeRecall == 1.0)
    }

    @Test func failsWhenCardRecallBelowEightyPercent() {
        #expect(report().passes == false)
    }

    @Test func passesWhenBothBarsAreMet() {
        let passing = Labels(windowStart: 0, windowEnd: 600, mentions: [
            LabeledMention(time: 3, term: "Blinded"),
            LabeledMention(time: 6, term: "Rules Lawyer"),
            LabeledMention(time: 302, term: "Fireball"),
        ])
        let detections = NaiveMatcher(terms: terms).detections(in: segments)
        #expect(Scorer.score(segments: segments, detections: detections, labels: passing, terms: terms).passes)
    }

    @Test func mentionOutsideToleranceIsMissed() {
        let late = Labels(windowStart: 0, windowEnd: 600, mentions: [LabeledMention(time: 320, term: "Fireball")])
        let detections = NaiveMatcher(terms: terms).detections(in: segments)
        #expect(Scorer.score(segments: segments, detections: detections, labels: late, terms: terms).cardHits == 0)
    }

    @Test func reportsLabeledTermsMissingFromTermList() {
        let bad = Labels(windowStart: 0, windowEnd: 60, mentions: [
            LabeledMention(time: 1, term: "Toll the Dead"),
            LabeledMention(time: 2, term: "Fireball"),
            LabeledMention(time: 3, term: "Toll the Dead"),
        ])
        #expect(Scorer.unknownTerms(labels: bad, terms: terms) == ["Toll the Dead"])
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path tools/eval-harness --filter ScorerTests`
Expected: the build fails with `cannot find 'Scorer' in scope`.

- [ ] **Step 3: Implement the scorer**

**File: `tools/eval-harness/Sources/EvalCore/Scorer.swift`**
```swift
public struct Miss: Equatable, Sendable {
    public let mention: LabeledMention
    public let kind: TermKind
    public let nearbyText: String
}

public struct ScoreReport: Equatable, Sendable {
    public let cardMentions: Int
    public let cardHits: Int
    public let cardDetections: Int
    public let cardTruePositives: Int
    public let chipDetections: Int
    public let wakeMentions: Int
    public let wakeHits: Int
    public let misses: [Miss]
    public let falseAlarms: [TermDetection]

    public var cardRecall: Double? { ratio(cardHits, cardMentions) }
    public var cardPrecision: Double? { ratio(cardTruePositives, cardDetections) }
    public var wakeRecall: Double? { ratio(wakeHits, wakeMentions) }
    public var passes: Bool { (cardRecall ?? 0) >= 0.8 && (wakeRecall ?? 0) >= 0.9 }

    private func ratio(_ numerator: Int, _ denominator: Int) -> Double? {
        denominator == 0 ? nil : Double(numerator) / Double(denominator)
    }
}

public enum Scorer {
    public static let tolerance: Double = 10

    public static func unknownTerms(labels: Labels, terms: [TermSpec]) -> [String] {
        let known = Set(terms.map { Normalizer.normalize($0.name) })
        var seen = Set<String>()
        return labels.mentions
            .map(\.term)
            .filter { !known.contains(Normalizer.normalize($0)) && seen.insert($0).inserted }
    }

    public static func score(segments: [TranscriptSegment], detections: [TermDetection], labels: Labels, terms: [TermSpec]) -> ScoreReport {
        let kinds = Dictionary(terms.map { (Normalizer.normalize($0.name), $0.kind) }, uniquingKeysWith: { first, _ in first })
        let inWindow = detections.filter { $0.end >= labels.windowStart && $0.start <= labels.windowEnd }
        var used = Set<Int>()
        var cardMentions = 0, cardHits = 0, wakeMentions = 0, wakeHits = 0
        var misses: [Miss] = []

        for mention in labels.mentions.sorted(by: { $0.time < $1.time }) {
            let name = Normalizer.normalize(mention.term)
            guard let kind = kinds[name], kind != .chip else { continue }
            let match = inWindow.indices.first { i in
                !used.contains(i)
                    && Normalizer.normalize(inWindow[i].term) == name
                    && mention.time >= inWindow[i].start - tolerance
                    && mention.time <= inWindow[i].end + tolerance
            }
            if kind == .card { cardMentions += 1 } else { wakeMentions += 1 }
            if let match {
                used.insert(match)
                if kind == .card { cardHits += 1 } else { wakeHits += 1 }
            } else {
                misses.append(Miss(mention: mention, kind: kind, nearbyText: nearbyText(at: mention.time, in: segments)))
            }
        }

        let cardIndices = inWindow.indices.filter { inWindow[$0].kind == .card }
        let falseAlarms = cardIndices.filter { !used.contains($0) }.map { inWindow[$0] }
        return ScoreReport(
            cardMentions: cardMentions,
            cardHits: cardHits,
            cardDetections: cardIndices.count,
            cardTruePositives: cardIndices.count - falseAlarms.count,
            chipDetections: inWindow.filter { $0.kind == .chip }.count,
            wakeMentions: wakeMentions,
            wakeHits: wakeHits,
            misses: misses,
            falseAlarms: falseAlarms
        )
    }

    static func nearbyText(at time: Double, in segments: [TranscriptSegment]) -> String {
        segments
            .filter { $0.end >= time - tolerance && $0.start <= time + tolerance }
            .map(\.text)
            .joined(separator: " ")
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path tools/eval-harness --filter ScorerTests`
Expected: `✔ Suite ScorerTests passed`, with 8 tests.

- [ ] **Step 5: Commit**

```bash
git add tools/eval-harness/Sources/EvalCore/Scorer.swift tools/eval-harness/Tests/EvalCoreTests/ScorerTests.swift
git commit -m "Add phase 0 scorer"
```

---

### Task 5: Report formatter

**Files:**
- Create: `tools/eval-harness/Sources/EvalCore/ReportFormatter.swift`
- Test: `tools/eval-harness/Tests/EvalCoreTests/ReportFormatterTests.swift`

**Interfaces:**
- Consumes: `ScoreReport`, `Miss`, `TermDetection`, `Labels`
- Produces: `ReportFormatter.format(_ report: ScoreReport, labels: Labels) -> String`

- [ ] **Step 1: Write the failing test**

**File: `tools/eval-harness/Tests/EvalCoreTests/ReportFormatterTests.swift`**
```swift
import Testing
@testable import EvalCore

@Suite struct ReportFormatterTests {
    @Test func formatsMetricsMissesAndFalseAlarms() {
        let report = ScoreReport(
            cardMentions: 4, cardHits: 3,
            cardDetections: 4, cardTruePositives: 3,
            chipDetections: 7,
            wakeMentions: 2, wakeHits: 2,
            misses: [Miss(mention: LabeledMention(time: 192, term: "Eldritch Blast"), kind: .card, nearbyText: "I cast Eldridge blast")],
            falseAlarms: [TermDetection(term: "Shield", kind: .card, start: 340, end: 344, segmentText: "hold up your shield")]
        )

        let text = ReportFormatter.format(report, labels: Labels(windowStart: 0, windowEnd: 900, mentions: []))

        #expect(text == """
        Phase 0 results (window 0:00–15:00)
        Card terms caught: 3/4 (75%)  [target ≥ 80%]
        Card precision: 3/4 (75%)
        Chip detections: 7
        Wake phrase recognized: 2/2 (100%)  [target ≥ 90%]
        Result: FAIL
        Missed mentions:
          [3:12] Eldritch Blast (card): "I cast Eldridge blast"
        False alarms:
          [5:40] Shield: "hold up your shield"
        """)
    }

    @Test func showsNotApplicableWhenNothingWasLabeled() {
        let empty = ScoreReport(cardMentions: 0, cardHits: 0, cardDetections: 0, cardTruePositives: 0, chipDetections: 0, wakeMentions: 0, wakeHits: 0, misses: [], falseAlarms: [])

        let text = ReportFormatter.format(empty, labels: Labels(windowStart: 60, windowEnd: 125, mentions: []))

        #expect(text.contains("Card terms caught: 0/0 (n/a)"))
        #expect(text.contains("(window 1:00–2:05)"))
        #expect(text.contains("Result: FAIL"))
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path tools/eval-harness --filter ReportFormatterTests`
Expected: the build fails with `cannot find 'ReportFormatter' in scope`.

- [ ] **Step 3: Implement the formatter**

**File: `tools/eval-harness/Sources/EvalCore/ReportFormatter.swift`**
```swift
import Foundation

public enum ReportFormatter {
    public static func format(_ report: ScoreReport, labels: Labels) -> String {
        var lines = [
            "Phase 0 results (window \(clock(labels.windowStart))–\(clock(labels.windowEnd)))",
            "Card terms caught: \(ratio(report.cardHits, report.cardMentions, report.cardRecall))  [target ≥ 80%]",
            "Card precision: \(ratio(report.cardTruePositives, report.cardDetections, report.cardPrecision))",
            "Chip detections: \(report.chipDetections)",
            "Wake phrase recognized: \(ratio(report.wakeHits, report.wakeMentions, report.wakeRecall))  [target ≥ 90%]",
            "Result: \(report.passes ? "PASS" : "FAIL")",
        ]
        if !report.misses.isEmpty {
            lines.append("Missed mentions:")
            lines += report.misses.map { "  [\(clock($0.mention.time))] \($0.mention.term) (\($0.kind.rawValue)): \"\($0.nearbyText)\"" }
        }
        if !report.falseAlarms.isEmpty {
            lines.append("False alarms:")
            lines += report.falseAlarms.map { "  [\(clock($0.start))] \($0.term): \"\($0.segmentText)\"" }
        }
        return lines.joined(separator: "\n")
    }

    static func clock(_ seconds: Double) -> String {
        let total = Int(seconds.rounded(.down))
        return "\(total / 60):" + String(format: "%02d", total % 60)
    }

    static func ratio(_ numerator: Int, _ denominator: Int, _ value: Double?) -> String {
        guard let value else { return "\(numerator)/\(denominator) (n/a)" }
        return "\(numerator)/\(denominator) (\(Int((value * 100).rounded()))%)"
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path tools/eval-harness`
Expected: all suites pass (Normalizer 5, TranscriptIO 3, NaiveMatcher 5, Scorer 8, ReportFormatter 2).

- [ ] **Step 5: Commit**

```bash
git add tools/eval-harness/Sources/EvalCore/ReportFormatter.swift tools/eval-harness/Tests/EvalCoreTests/ReportFormatterTests.swift
git commit -m "Add phase 0 report formatter"
```

---

### Task 6: Command-line tool (`transcribe` and `score`)

**Files:**
- Modify: `tools/eval-harness/Package.swift` (full replacement below)
- Create: `tools/eval-harness/Sources/EvalHarness/EvalHarness.swift`
- Create: `tools/eval-harness/Sources/EvalHarness/Transcribe.swift`
- Create: `tools/eval-harness/Sources/EvalHarness/Score.swift`

**Interfaces:**
- Consumes: everything in `EvalCore`; `Speech`, `AVFoundation`, `CoreMedia`; `ArgumentParser`
- Produces:
  - `eval-harness transcribe <audio> -o <transcript.jsonl> [--locale en-US]`
  - `eval-harness score --transcript <file> --labels <file> [--terms terms.json]`

This task glues verified framework calls to tested logic, so it has no unit tests. It's checked with a smoke run on a `say`-generated clip.

- [ ] **Step 1: Add the executable target and dependency**

**File: `tools/eval-harness/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EvalHarness",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "eval-harness", targets: ["EvalHarness"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
    ],
    targets: [
        .target(name: "EvalCore"),
        .executableTarget(
            name: "EvalHarness",
            dependencies: [
                "EvalCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(name: "EvalCoreTests", dependencies: ["EvalCore"]),
    ]
)
```

- [ ] **Step 2: Add the root command**

**File: `tools/eval-harness/Sources/EvalHarness/EvalHarness.swift`**
```swift
import ArgumentParser

@main
struct EvalHarness: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "eval-harness",
        abstract: "Phase 0 speech evaluation for Rules Lawyer.",
        subcommands: [Transcribe.self, Score.self]
    )
}
```

- [ ] **Step 3: Add the `transcribe` subcommand**

**File: `tools/eval-harness/Sources/EvalHarness/Transcribe.swift`**
```swift
import ArgumentParser
import AVFoundation
import CoreMedia
import EvalCore
import Foundation
import Speech

struct Transcribe: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Transcribe an audio file with SpeechTranscriber and write finalized segments as JSON Lines."
    )

    @Argument(help: "Audio file to transcribe (m4a, wav, aiff).")
    var audio: String

    @Option(name: .shortAndLong, help: "Where to write the transcript (.jsonl).")
    var output: String

    @Option(help: "BCP 47 locale identifier.")
    var locale: String = "en-US"

    func run() async throws {
        let locale = Locale(identifier: locale)
        guard SpeechTranscriber.isAvailable else {
            throw ValidationError("SpeechTranscriber isn't available on this Mac.")
        }
        let supported = await SpeechTranscriber.supportedLocales
        guard supported.contains(where: { $0.identifier(.bcp47) == locale.identifier(.bcp47) }) else {
            throw ValidationError("SpeechTranscriber doesn't support \(locale.identifier(.bcp47)).")
        }

        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [], attributeOptions: [])
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            print("Preparing speech model…")
            try await request.downloadAndInstall()
        }

        let file = try AVAudioFile(forReading: URL(fileURLWithPath: audio))
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let started = Date()

        async let collected: [TranscriptSegment] = transcriber.results.reduce(into: []) { segments, result in
            let text = String(result.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                segments.append(TranscriptSegment(start: result.range.start.seconds, end: CMTimeRangeGetEnd(result.range).seconds, text: text))
            }
        }
        if let lastSample = try await analyzer.analyzeSequence(from: file) {
            try await analyzer.finalizeAndFinish(through: lastSample)
        } else {
            await analyzer.cancelAndFinishNow()
        }

        let segments = try await collected
        try TranscriptIO.write(segments, to: URL(fileURLWithPath: output))
        print("Wrote \(segments.count) segments to \(output) in \(Int(Date().timeIntervalSince(started))) s.")
    }
}
```

- [ ] **Step 4: Add the `score` subcommand**

**File: `tools/eval-harness/Sources/EvalHarness/Score.swift`**
```swift
import ArgumentParser
import EvalCore
import Foundation

struct Score: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Score a transcript against hand-labeled mentions and print the phase 0 report."
    )

    @Option(help: "Transcript produced by `transcribe` (.jsonl).")
    var transcript: String

    @Option(help: "Hand labels for the evaluation window (.json).")
    var labels: String

    @Option(help: "Terms to evaluate (.json).")
    var terms: String = "terms.json"

    func run() throws {
        let segments = try TranscriptIO.read(from: URL(fileURLWithPath: transcript))
        let termList = try JSONDecoder().decode([TermSpec].self, from: Data(contentsOf: URL(fileURLWithPath: terms)))
        let labelSet = try JSONDecoder().decode(Labels.self, from: Data(contentsOf: URL(fileURLWithPath: labels)))

        let unknown = Scorer.unknownTerms(labels: labelSet, terms: termList)
        guard unknown.isEmpty else {
            throw ValidationError("Labels mention terms missing from \(terms): \(unknown.joined(separator: ", "))")
        }

        let detections = NaiveMatcher(terms: termList).detections(in: segments)
        let report = Scorer.score(segments: segments, detections: detections, labels: labelSet, terms: termList)
        print(ReportFormatter.format(report, labels: labelSet))
    }
}
```

- [ ] **Step 5: Build**

Run: `swift build --package-path tools/eval-harness`
Expected: `Build complete!`. The first build fetches `swift-argument-parser`.

- [ ] **Step 6: Smoke-test `transcribe` on a generated clip**

Run:
```bash
say -o /tmp/rl-sample.aiff "The goblin is blinded. Rules Lawyer, look up the light spell. Then I cast fireball and eldritch blast."
swift run --package-path tools/eval-harness eval-harness transcribe /tmp/rl-sample.aiff -o /tmp/rl-sample.jsonl
cat /tmp/rl-sample.jsonl
```
Expected:
- The tool prints `Wrote 3 segments to /tmp/rl-sample.jsonl`. The segment count may differ by one.
- The file contains three JSON lines similar to `{"end":1.32,"start":0,"text":"The goblin is blinded."}`.
- The text should include `blinded`, `light spell`, and `fireball`. The synthetic voice previously produced "Eldridge blast"; that's expected and fine.

- [ ] **Step 7: Smoke-test `score`**

Create `/tmp/rl-terms.json`:
```json
[
  {"name": "Blinded", "kind": "card"},
  {"name": "Fireball", "kind": "card"},
  {"name": "Eldritch Blast", "kind": "card"},
  {"name": "Light", "kind": "chip"},
  {"name": "Rules Lawyer", "kind": "wake", "aliases": ["rule lawyer"]}
]
```
Create `/tmp/rl-labels.json`:
```json
{"windowStart": 0, "windowEnd": 10, "mentions": [
  {"time": 1, "term": "Blinded"},
  {"time": 2.5, "term": "Rules Lawyer"},
  {"time": 4.5, "term": "Fireball"},
  {"time": 5.5, "term": "Eldritch Blast"}
]}
```
Run: `swift run --package-path tools/eval-harness eval-harness score --transcript /tmp/rl-sample.jsonl --labels /tmp/rl-labels.json --terms /tmp/rl-terms.json`
Expected: a report with `Card terms caught: 2/3 (67%)` and `Wake phrase recognized: 1/1 (100%)`, followed by `Result: FAIL` and a missed mention for Eldritch Blast. The exact numbers depend on the transcription from Step 6.

- [ ] **Step 8: Commit**

```bash
git add tools/eval-harness/Package.swift tools/eval-harness/Package.resolved tools/eval-harness/Sources/EvalHarness
git commit -m "Add eval-harness transcribe and score commands"
```

---

### Task 7: Seed term list and evaluation protocol

**Files:**
- Create: `tools/eval-harness/terms.json`
- Create: `tools/eval-harness/README.md`
- Test: `tools/eval-harness/Tests/EvalCoreTests/SeedTermsTests.swift`

**Interfaces:**
- Consumes: `TermSpec` decoding
- Produces: the default `terms.json` that `score` reads from `tools/eval-harness/`

- [ ] **Step 1: Write a failing test that the seed list decodes and has exactly one wake term**

**File: `tools/eval-harness/Tests/EvalCoreTests/SeedTermsTests.swift`**
```swift
import Foundation
import Testing
@testable import EvalCore

@Suite struct SeedTermsTests {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("terms.json")

    @Test func decodesWithUniqueNamesAndOneWakeTerm() throws {
        let terms = try JSONDecoder().decode([TermSpec].self, from: Data(contentsOf: url))

        #expect(terms.filter { $0.kind == .wake }.map(\.name) == ["Rules Lawyer"])
        let names = terms.map { Normalizer.normalize($0.name) }
        #expect(Set(names).count == names.count)
        #expect(terms.count >= 60)
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `swift test --package-path tools/eval-harness --filter SeedTermsTests`
Expected: FAIL with a file-not-found error for `terms.json`.

- [ ] **Step 3: Create the seed term list**

Card or chip choices follow the spec's rule (everyday single words are chips). Conditions are always cards.

**File: `tools/eval-harness/terms.json`**
```json
[
  {"name": "Rules Lawyer", "kind": "wake", "aliases": ["rule lawyer", "rules lawyers", "rules liar", "rule liar", "rules layer", "rule slayer"]},

  {"name": "Blinded", "kind": "card", "aliases": ["blind"]},
  {"name": "Charmed", "kind": "card", "aliases": ["charm"]},
  {"name": "Deafened", "kind": "card", "aliases": ["deaf"]},
  {"name": "Exhaustion", "kind": "card", "aliases": ["exhausted"]},
  {"name": "Frightened", "kind": "card", "aliases": ["frighten"]},
  {"name": "Grappled", "kind": "card"},
  {"name": "Incapacitated", "kind": "card"},
  {"name": "Invisible", "kind": "card"},
  {"name": "Paralyzed", "kind": "card", "aliases": ["paralyze", "paralysed"]},
  {"name": "Petrified", "kind": "card"},
  {"name": "Poisoned", "kind": "card"},
  {"name": "Prone", "kind": "card"},
  {"name": "Restrained", "kind": "card", "aliases": ["restrain"]},
  {"name": "Stunned", "kind": "card", "aliases": ["stun"]},
  {"name": "Unconscious", "kind": "card"},

  {"name": "Fireball", "kind": "card", "aliases": ["fire ball"]},
  {"name": "Magic Missile", "kind": "card", "aliases": ["magic missiles"]},
  {"name": "Cure Wounds", "kind": "card"},
  {"name": "Mass Cure Wounds", "kind": "card"},
  {"name": "Healing Word", "kind": "card"},
  {"name": "Eldritch Blast", "kind": "card"},
  {"name": "Hold Person", "kind": "card"},
  {"name": "Guiding Bolt", "kind": "card"},
  {"name": "Sacred Flame", "kind": "card"},
  {"name": "Thunderwave", "kind": "card", "aliases": ["thunder wave"]},
  {"name": "Misty Step", "kind": "card"},
  {"name": "Hunter's Mark", "kind": "card"},
  {"name": "Spiritual Weapon", "kind": "card"},
  {"name": "Counterspell", "kind": "card", "aliases": ["counter spell"]},
  {"name": "Dispel Magic", "kind": "card"},
  {"name": "Invisibility", "kind": "card"},
  {"name": "Fire Bolt", "kind": "card", "aliases": ["firebolt"]},
  {"name": "Ray of Frost", "kind": "card"},
  {"name": "Vicious Mockery", "kind": "card"},
  {"name": "Mage Hand", "kind": "card"},
  {"name": "Prestidigitation", "kind": "card"},
  {"name": "Faerie Fire", "kind": "card", "aliases": ["fairy fire"]},
  {"name": "Lightning Bolt", "kind": "card"},
  {"name": "Haste", "kind": "chip"},
  {"name": "Shield", "kind": "chip"},
  {"name": "Bless", "kind": "chip"},
  {"name": "Sleep", "kind": "chip"},
  {"name": "Fly", "kind": "chip"},
  {"name": "Light", "kind": "chip"},
  {"name": "Command", "kind": "chip"},

  {"name": "Disengage", "kind": "card"},
  {"name": "Dash", "kind": "chip"},
  {"name": "Dodge", "kind": "chip"},
  {"name": "Help", "kind": "chip"},
  {"name": "Hide", "kind": "chip"},
  {"name": "Ready", "kind": "chip"},
  {"name": "Search", "kind": "chip"},

  {"name": "Sneak Attack", "kind": "card"},
  {"name": "Divine Smite", "kind": "card", "aliases": ["smite"]},
  {"name": "Action Surge", "kind": "card"},
  {"name": "Wild Shape", "kind": "card"},
  {"name": "Bardic Inspiration", "kind": "card"},
  {"name": "Lay on Hands", "kind": "card"},
  {"name": "Channel Divinity", "kind": "card"},
  {"name": "Cunning Action", "kind": "card"},
  {"name": "Rage", "kind": "chip"},

  {"name": "Concentration", "kind": "card"},
  {"name": "Opportunity Attack", "kind": "card", "aliases": ["attack of opportunity"]},
  {"name": "Death Saving Throw", "kind": "card", "aliases": ["death save", "death saves"]},
  {"name": "Advantage", "kind": "chip"},
  {"name": "Disadvantage", "kind": "chip"},
  {"name": "Cover", "kind": "chip"},

  {"name": "Bag of Holding", "kind": "card"},
  {"name": "Potion of Healing", "kind": "card", "aliases": ["healing potion"]}
]
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `swift test --package-path tools/eval-harness --filter SeedTermsTests`
Expected: `✔ Suite SeedTermsTests passed`.

- [ ] **Step 5: Write the protocol**

**File: `tools/eval-harness/README.md`**
````markdown
# Phase 0 speech evaluation

Measures how well Apple's on-device `SpeechTranscriber` hears rules terms and the "Rules Lawyer" wake phrase at a real table, before any app UI is built. The go/no-go bar comes from the design spec: **at least 80% of card terms caught** and **the wake phrase recognized at least 90% of the time**.

## Privacy

- Get everyone at the table to agree before recording.
- Recordings and transcripts go in `tools/eval-harness/recordings/`, which is git-ignored. Never commit them.
- Recordings may stay on your computer for re-scoring. They never leave `recordings/`.
- Record with a separate app such as Voice Memos. Rules Lawyer itself never saves audio or transcripts.

## 1. Record a session

1. On the iPad, open **Settings → Apps → Voice Memos** and set **Audio Quality** to **Lossless**. (Menu names can vary by iPadOS version.)
2. Put the iPad **flat in the middle of the table, plugged in**, exactly as Rules Lawyer will be used.
3. Before starting, ask the table to say **"Rules Lawyer, look up …"** naturally about 10 times during the session, for example "Rules Lawyer, look up stunned." Don't use a special voice.
4. Record at least 60 minutes that include combat.
5. AirDrop the `.m4a` to this Mac and move it to `tools/eval-harness/recordings/session.m4a`.

## 2. Transcribe

```bash
swift run --package-path tools/eval-harness eval-harness transcribe \
  tools/eval-harness/recordings/session.m4a \
  -o tools/eval-harness/recordings/session.jsonl
```

The first run downloads Apple's speech model. An hour of audio takes a few minutes.

## 3. Label a 15-minute window

1. Pick a 15-minute stretch with combat. Note its start and end in seconds from the start of the recording.
2. **Listen to the audio**, not the transcript. Write down every mention of a term in `terms.json` and every "Rules Lawyer," with the time in seconds. Use the transcript only to navigate.
3. If someone says a term that isn't in `terms.json`, add it with `"kind": "card"` or `"chip"`. Single everyday words are chips; everything else is a card; conditions are always cards.
4. Save the labels as `tools/eval-harness/recordings/labels.json`:

```json
{
  "windowStart": 1800,
  "windowEnd": 2700,
  "mentions": [
    {"time": 1812.5, "term": "Fireball"},
    {"time": 1840, "term": "Rules Lawyer"},
    {"time": 1841, "term": "Stunned"}
  ]
}
```

## 4. Score

From `tools/eval-harness/`:

```bash
swift run eval-harness score \
  --transcript recordings/session.jsonl \
  --labels recordings/labels.json
```

**Record this first score as the baseline before changing anything.** Then:

- **Missed mentions** show the nearby transcript text, which is how the transcriber actually heard each term (for example "Eldridge blast"). Copy each mishearing into `docs/phase0-results.md` as a candidate alias for the SRD overlay.
- To see how much curated aliases would help, add them to `terms.json` and re-score. Report that number separately from the baseline.

## 5. If it fails

Try these in order, re-recording a shorter session (about 20 minutes) and re-scoring after each:

1. A USB-C conference microphone plugged into the iPad.
2. `DictationTranscriber` with the `farField` content hint and up to 100 contextual strings. This needs a variant of the `transcribe` command.
3. A Whisper-based engine.
````

- [ ] **Step 6: Commit**

```bash
git add tools/eval-harness/terms.json tools/eval-harness/README.md tools/eval-harness/Tests/EvalCoreTests/SeedTermsTests.swift
git commit -m "Add seed terms and phase 0 protocol"
```

---

### Task 8: Run phase 0 and record the decision

This task needs a real session recording from the user. Pause execution here until the user provides `tools/eval-harness/recordings/session.m4a` and `labels.json`.

**Files:**
- Create: `docs/phase0-results.md`

- [ ] **Step 1: Transcribe and score the real session**

Follow `tools/eval-harness/README.md` steps 2 and 4. Save the full report output.

- [ ] **Step 2: Write the results**

Create `docs/phase0-results.md` with these sections, filled in from the actual run:
- **Setup:** iPad model, iPadOS version, microphone (built-in or external), how many people were at the table, background noise, and the window start and end.
- **Baseline report:** the exact `score` output, pasted in a code block.
- **With curated aliases:** the `score` output after adding aliases, plus the list of aliases added.
- **Candidate aliases for the SRD overlay:** each mishearing, mapped to its term.
- **Wake phrase mishearings:** every way "Rules Lawyer" was transcribed.
- **Decision:** PASS (proceed with `SpeechTranscriber`) or FAIL (which fallback to try next), with one paragraph of reasoning.

- [ ] **Step 3: Confirm the recording stays out of git**

Run: `git status --short tools/eval-harness/recordings/`
Expected: no output. The recording and transcript stay on this computer for re-scoring and are never committed.

- [ ] **Step 4: Commit**

```bash
git add docs/phase0-results.md
git commit -m "Record phase 0 speech results"
```
