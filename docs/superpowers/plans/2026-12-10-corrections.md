# Corrections Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the table fix the transcriber's recurring mishearings, right from the live transcript:
- **Long-press a word in the strip** to select it, then take in neighbors by tapping them or dragging the handles ("vein on").
- **Treat as…** picks the term the phrase should find (Bane). The picker suggests close and recent terms and searches every enabled pack.
- **Before saving,** the app explains what will happen and warns about phrases that will cause false alarms: everyday words, or a phrase another term already matches. It refuses phrases that contain the wake phrase.
- **On save,** the phrase starts matching right away: the term appears in the feed, and the strip highlights the words that were misheard.
- **Settings → Corrections** lists every correction, with search and swipe to delete.

**Architecture:**
- **`TermMatcher`** (in `Packages/RulesLawyerCore`): `MatchableTerm` gains exact-only phrases, which are matched exactly and never fuzzed or given derivatives. `PhraseIndex.closestCardTerms` ranks card terms by edit distance, for the picker's suggestions.
- **`RulesContent`:** a `Correction` value: a normalized phrase, a `TermKey`, and a creation date.
- **`Feed`:** transcript lines get ids, `TranscriptBuffer.rehighlight` recomputes the strip's highlights after a content change without re-running detection, and `FeedModel.reveal` shows a term even while the feed is held.
- **`PackStore`:** a `v3-corrections` migration adds the `correction` table, with list, add, and delete.
- **`LiveSession`:**
  - `EverydayWords` loads a bundled list of about 15,000 common English words.
  - `CorrectionCheck` decides what the picker says before saving.
  - `ContentLibrary` adds corrections to the index.
  - `SessionModel` holds the strip selection, its text, and the suggestions.
  - `PackManager` saves and deletes corrections.
- **`AppUI`:** the strip's long-press, selection bar, and handles, the "Treat as…" picker and confirm screen, and Settings → Corrections.
- **`tools/everyday-words`:** a pinned Python script that regenerates the word list from wordfreq.
- **No Xcode project file changes.** The word list is a resource of the `LiveSession` package target, and the new UI test file joins its target through the synchronized folder.

**Tech Stack:** Swift 6.4 (Xcode 27.2), SwiftUI, GRDB 7.12.1 (SQLite), Observation, Swift Testing, XCTest UI tests. Python 3 with wordfreq 3.1.1, only to regenerate the word list.

**Depends on:** the [listening responsiveness plan](2026-12-10-listening-responsiveness.md), merged to `main`. This plan modifies files from the [core logic plan](2026-12-08-core-logic.md) (`MatchableTerm`, `PhraseIndex`, `FeedModel`), the [listening and live strip plan](2026-12-09-listening-and-strip.md) and the listening responsiveness plan (`TranscriptBuffer`, `SessionModel`, `StripWords`, the strip views), and the [pack storage and search plan](2026-12-09-pack-storage-and-search.md) (`PackDatabase`, `ContentLibrary`, `PackManager`, `AppRootView`, `SettingsView`).

**Verified:**
- Every block in this plan was applied to a fresh copy of `main`, then built and tested task by task with Xcode 27.2. The intermediate test counts are the ones listed below.
- Final results: `RulesLawyerCore` has 76 `TermMatcher`, 21 `RulesContent`, and 51 `Feed` tests; `Listening` has 18; `PackStore` has 38; `RulesLawyerApp` has 107 `LiveSession` and 4 `AppUI` tests. All pass. 20 repeated runs of each package were all clean. The iOS build has no warnings.
- All 11 UI tests pass on the iPad Pro 13-inch (M5) simulator (iOS 27.2), twice in a row.
- The selection, its handles, the picker, the confirm screen, the strip lighting up after a save, and Settings → Corrections were checked by eye in the simulator.
- Not verifiable in the simulator: real mishearings from real speech, and dragging the handles with a finger. Task 10 covers those by hand.
- Last verified 2026-12-10.

**Spec:** [`docs/superpowers/specs/2026-12-10-adding-terms-design.md`](../specs/2026-12-10-adding-terms-design.md), build order step 5: [selecting text on the strip](../specs/2026-12-10-adding-terms-design.md#selecting-text-on-the-strip) (without **New term…**, which is step 7), the [storage](../specs/2026-12-10-adding-terms-design.md#storage) `correction` table, and the [matching changes](../specs/2026-12-10-adding-terms-design.md#matching-changes). The picker, the guardrails, matching, and management come from [corrections](../specs/2026-12-09-live-transcript-design.md#corrections-designed-now-built-right-after-the-game-day-must-haves) in the live transcript spec.

**Changes from the spec,** made while building this plan. The specs were updated to match:
- **The everyday-word list** didn't exist yet. It's every English word with a wordfreq Zipf frequency of at least 3.5, about 3 uses per million words: 14,911 words. That keeps "gravel", "vein", and "dagger" and leaves out "fireball", "bane", and "grappled". The data is CC BY-SA 4.0, so the Attributions & licenses screen (step 6) must credit it.
- **The common-word warning** applies when **every** selected word is everyday, not any. Otherwise "tol the dead" would warn because of "the". A single word of four letters or fewer still always warns.
- **Two more blocks** besides the wake phrase: a selection with no words left after punctuation is removed, and a phrase that already finds the chosen term. Saving either would do nothing.
- **Tapping a word of the same line extends the selection** to it, as well as dragging a handle. Tapping a word of another line cancels.
- **The selection bar shows as soon as a word is selected,** not on release.
- **The storage migration is per step.** This plan adds `v3-corrections`; My Entries adds its own later, instead of the one migration the spec describes.

## Global Constraints

> **Superseded in part** by the [follow-ups plan](2026-12-11-corrections-follow-ups.md): the everyday-word list uses Zipf 5.0, the short-word rule is gone, and a selection can span lines.

- **Privacy:** a correction stores only its normalized phrase, its term, and when it was made. Never store the surrounding transcript. The selection lives only in memory.
- **Matching:**
  - Corrections are exact-only phrases of their term. No fuzzy matching and no derivatives: "gravel" must not catch "grovel" or "gravels".
  - A correction counts only while an enabled pack has its term. Otherwise it's kept, but inactive.
  - Muting a term silences its corrections, and voice commands use them ("Rules lawyer, vein on" finds Bane). Both come from the existing rules.
- **Checks before saving:**
  - **Blocks**, which can't be overridden: no words, the wake phrase or one of its accepted mishearings, or a phrase that already finds the term.
  - **Warnings**, which "Save anyway" overrides: every word is everyday or the phrase is one word of four letters or fewer, and the phrase already matching other terms exactly.
- **The strip:**
  - Long-pressing a finalized word selects it, highlighted words included. In-progress words can't be selected.
  - A selection stays within one line. While it's active, the strip doesn't scroll or follow, and tapping words of the line extends it.
  - Tapping a highlighted word when nothing is selected still opens it in the reader.
  - Tapping a word of another line, tapping the feed or the reader, or tapping Cancel ends the selection, and the strip returns to the newest text.
- **On save:** store the correction, rebuild the index, recompute the highlights of the lines still in the strip (without re-running detection), and show the term in the feed and the reader, even if the feed is held.
- **Out of scope:**
  - **New term…** and every other part of My Entries (step 7).
  - Adding corrections by hand in Settings.
  - Exporting corrections.
  - The Attributions & licenses screen (step 6).
- **This plan modifies `Packages/RulesLawyerCore`, `Packages/PackStore`, and `Packages/RulesLawyerApp`.** Don't modify `Packages/Listening`, `content/`, or the Xcode project file. If something there seems wrong, stop and report.
- **File blocks** give a file's complete contents. **Edit blocks** replace the text under "Replace", which appears exactly once in the file, with the text under "With". If the text isn't found exactly once, stop and report.
- Commit messages: imperative mood, subject under 50 characters, no trailers.
- **Swift Testing gotcha:** `#require` and `#expect` can't wrap a call to a `mutating` method. Store the result in a `let` first.

## File Structure

| Path | Responsibility |
|---|---|
| `tools/everyday-words/` | Regenerates the everyday-word list from wordfreq |
| `Sources/LiveSession/Resources/everyday-words-en.txt` | The generated list, bundled with `LiveSession` |
| `Sources/LiveSession/EverydayWords.swift` | Loads the list and answers "is this word common?" |
| `Packages/RulesLawyerCore/Sources/TermMatcher/MatchableTerm.swift` | Exact-only phrases |
| `Packages/RulesLawyerCore/Sources/TermMatcher/PhraseIndex.swift` | Adds `closestCardTerms` |
| `Packages/RulesLawyerCore/Sources/Feed/TranscriptBuffer.swift` | Line ids, `line(id:)`, and `rehighlight` |
| `Packages/RulesLawyerCore/Sources/Feed/FeedModel.swift` | Adds `reveal` |
| `Packages/RulesLawyerCore/Sources/RulesContent/Correction.swift` | The correction value |
| `Packages/PackStore/Sources/PackStore/PackDatabase.swift` | The `v3-corrections` migration |
| `Packages/PackStore/Sources/PackStore/CorrectionStorage.swift` | List, add, and delete corrections |
| `Sources/LiveSession/ContentLibrary.swift` | Adds corrections to the index; term labels |
| `Sources/LiveSession/CorrectionCheck.swift` | Blocks, warnings, and their messages |
| `Sources/LiveSession/StripSelection.swift` | The selected words of one line |
| `Sources/LiveSession/StripWords.swift` | Each finalized word's line and position |
| `Sources/LiveSession/SessionModel.swift` | Selection, rehighlighting, suggestions, and showing a saved correction |
| `Sources/LiveSession/PackManager.swift` | Saves and deletes corrections |
| `Sources/AppUI/AppRootView.swift` | Loads corrections at launch |
| `Sources/AppUI/TranscriptStripView.swift` | Long-press, selection bar, and handles |
| `Sources/AppUI/CorrectionViews.swift` | The picker, the confirm screen, and Settings → Corrections |
| `Sources/AppUI/MainScreen.swift` | Presents the picker; touches elsewhere cancel the selection |
| `Sources/AppUI/SettingsView.swift` | The Corrections link |
| `App/RulesLawyerUITests/CorrectionsUITests.swift` | A correction from the strip, end to end |

`Sources/…` and `Tests/…` paths without a package are relative to `Packages/RulesLawyerApp/`. Commands run from the repository root.

---

### Task 1: The everyday-word list

**Files:**
- Create: `tools/everyday-words/README.md`, `tools/everyday-words/requirements.txt`, `tools/everyday-words/generate.py`
- Generate: `Packages/RulesLawyerApp/Sources/LiveSession/Resources/everyday-words-en.txt`
- Modify: `Packages/RulesLawyerApp/Package.swift`
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/EverydayWords.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/EverydayWordsTests.swift`

**Interfaces:**
- Consumes: `Normalizer.normalize(_:)` from `RulesContent`.
- Produces: `public struct EverydayWords: Sendable`, with `init(_ words: some Sequence<String>)`, `init(text: String)`, `static let english`, `count`, and `contains(_ word: String) -> Bool`.

- [ ] **Step 1: Confirm the starting point**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep "Test run with"; swift test --package-path Packages/PackStore 2>&1 | grep "Test run with"; swift test --package-path Packages/RulesLawyerApp 2>&1 | grep "Test run with"`
Expected: `RulesLawyerCore` passes 68, 21, and 46 tests; `PackStore` passes 29; `RulesLawyerApp` passes 81 and 4. If `docs/superpowers/specs/2026-12-10-adding-terms-design.md` is missing, stop: this plan's spec isn't on this branch. If `Packages/RulesLawyerApp/Sources/LiveSession/EverydayWords.swift` already exists, stop and report.

- [ ] **Step 2: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/EverydayWordsTests.swift`**
```swift
import Testing
@testable import LiveSession

@Suite struct EverydayWordsTests {
    @Test func theBundledListHasCommonWordsAndNotRulesNames() {
        let words = EverydayWords.english
        #expect(words.count == 14911)
        for common in ["gravel", "vein", "main", "on", "the", "dagger", "prone"] {
            #expect(words.contains(common), "\(common)")
        }
        for rare in ["fireball", "bane", "grappled", "longsword", "tol", "eldritch"] {
            #expect(!words.contains(rare), "\(rare)")
        }
    }

    @Test func wordsAreNormalized() {
        let words = EverydayWords(["Don't", "  Gravel "])
        #expect(words.contains("dont"))
        #expect(words.contains("don’t"))
        #expect(words.contains("GRAVEL"))
    }

    @Test func headerAndBlankLinesAreSkipped() {
        let words = EverydayWords(text: "# A header\n\ngravel\n#vein\nmain\n")
        #expect(words.count == 2)
        #expect(!words.contains("vein"))
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep error: | sort -u`
Expected: The build fails with "cannot find 'EverydayWords' in scope."

- [ ] **Step 4: Add the generator**

**File: `tools/everyday-words/README.md`**
````markdown
# Everyday words

Generates `Packages/RulesLawyerApp/Sources/LiveSession/Resources/everyday-words-en.txt`, the list of common English words. The app warns when a correction is made only of these words, because a phrase like "gravel" or "vein on" also comes up in ordinary talk.

A word is on the list when its [wordfreq](https://github.com/rspeer/wordfreq) Zipf frequency is at least 3.5, which is about 3 uses per million words. That keeps "gravel", "vein", and "dagger" and leaves out "fireball", "bane", and "grappled".

## Regenerating

```bash
python3 -m venv /tmp/everyday-words
/tmp/everyday-words/bin/pip install -r tools/everyday-words/requirements.txt
/tmp/everyday-words/bin/python tools/everyday-words/generate.py Packages/RulesLawyerApp/Sources/LiveSession/Resources/everyday-words-en.txt
```

The output is the same every time for the pinned wordfreq version.

## License

The word list is derived from wordfreq data, which is licensed under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The generated file keeps that license and its attribution header. The app's Attributions & licenses screen must credit it.
````

**File: `tools/everyday-words/requirements.txt`**
```text
wordfreq==3.1.1
```

**File: `tools/everyday-words/generate.py`**
```python
"""Writes the everyday-English word list the app uses to warn about common-word corrections.

A word is everyday when its wordfreq Zipf frequency is at least 3.5, about 3 uses per million words.
Words are lowercased, apostrophes are dropped (as the app's Normalizer does), and only letters a-z are kept.

Usage: python3 generate.py <output path>
"""

import re
import sys
from importlib.metadata import version

import wordfreq

THRESHOLD = 3.5
CANDIDATES = 60000

HEADER = """\
# Everyday English words: wordfreq {version} English words with a Zipf frequency of at least {threshold}.
# Generated by tools/everyday-words/generate.py. Don't edit by hand.
# Source: wordfreq by Robyn Speer, https://github.com/rspeer/wordfreq
# License: Creative Commons Attribution-ShareAlike 4.0, https://creativecommons.org/licenses/by-sa/4.0/
"""


def everyday_words():
    words = set()
    for word in wordfreq.top_n_list("en", CANDIDATES):
        if wordfreq.zipf_frequency(word, "en") < THRESHOLD:
            continue
        normalized = word.replace("'", "").replace("\u2019", "")
        if re.fullmatch(r"[a-z]+", normalized):
            words.add(normalized)
    return sorted(words)


def main():
    if len(sys.argv) != 2:
        sys.exit("Usage: python3 generate.py <output path>")
    words = everyday_words()
    with open(sys.argv[1], "w", encoding="utf-8") as file:
        file.write(HEADER.format(version=version("wordfreq"), threshold=THRESHOLD))
        file.write("\n".join(words))
        file.write("\n")
    print(f"Wrote {len(words)} words to {sys.argv[1]}")


if __name__ == "__main__":
    main()
```

- [ ] **Step 5: Generate the list**

```bash
mkdir -p Packages/RulesLawyerApp/Sources/LiveSession/Resources
python3 -m venv /tmp/everyday-words
/tmp/everyday-words/bin/pip install -q -r tools/everyday-words/requirements.txt
/tmp/everyday-words/bin/python tools/everyday-words/generate.py Packages/RulesLawyerApp/Sources/LiveSession/Resources/everyday-words-en.txt
shasum -a 256 Packages/RulesLawyerApp/Sources/LiveSession/Resources/everyday-words-en.txt
```

Expected: "Wrote 14911 words to Packages/RulesLawyerApp/Sources/LiveSession/Resources/everyday-words-en.txt", then the hash `076ad7dbdc7aa4a901f4284a66ee8e8f921d8caf57c39bc574a92a91d916a10a`. The file is 117,040 bytes: a four-line header naming wordfreq 3.1.1 and its CC BY-SA 4.0 license, then one word per line, sorted. If `pip install` fails, or the count or hash differs, stop and report. Don't edit the file by hand.

- [ ] **Step 6: Bundle and load the list**

**Edit: `Packages/RulesLawyerApp/Package.swift`**
Replace:
```swift
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
                .product(name: "PackStore", package: "PackStore"),
            ]
        ),
        .target(
            name: "AppUI",
```
With:
```swift
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
                .product(name: "PackStore", package: "PackStore"),
            ],
            resources: [.copy("Resources/everyday-words-en.txt")]
        ),
        .target(
            name: "AppUI",
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/EverydayWords.swift`**
```swift
import Foundation
import RulesContent

/// Common English words. A correction made only of these, like "gravel" or "vein on", also comes up in ordinary
/// talk, so the app warns before saving it. The bundled list comes from `tools/everyday-words`.
public struct EverydayWords: Sendable {
    private let words: Set<String>

    public init(_ words: some Sequence<String>) {
        self.words = Set(words.map(Normalizer.normalize).filter { !$0.isEmpty })
    }

    /// One word per line. Blank lines and lines starting with `#` are skipped.
    public init(text: String) {
        self.init(text.split(whereSeparator: \.isNewline).map(String.init).filter { !$0.hasPrefix("#") })
    }

    /// The list bundled with the app. Empty if the file is missing, so a packaging mistake only costs warnings.
    public static let english: EverydayWords = {
        guard let url = Bundle.module.url(forResource: "everyday-words-en", withExtension: "txt"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return EverydayWords([]) }
        return EverydayWords(text: text)
    }()

    public var count: Int { words.count }

    /// Whether a single word is common. The word is normalized first, so "Don't" matches "dont".
    public func contains(_ word: String) -> Bool {
        words.contains(Normalizer.normalize(word))
    }
}
```

- [ ] **Step 7: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run with"`
Expected: 84 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

- [ ] **Step 8: Commit**

```bash
git add tools/everyday-words Packages/RulesLawyerApp
git commit -m "Add the everyday-word list"
```

### Task 2: Exact-only phrases

**Files:**
- Modify: `Packages/RulesLawyerCore/Sources/TermMatcher/MatchableTerm.swift`
- Modify: `Packages/RulesLawyerCore/Sources/TermMatcher/PhraseIndex.swift`
- Test: `Packages/RulesLawyerCore/Tests/TermMatcherTests/CorrectionPhraseTests.swift`

**Interfaces:**
- Consumes: `Fuzzy.editDistance`, `MatchableTerm.from(_:displaySize:)`, `PhraseIndex.matches(in:fuzzy:)`, and `DetectionEngine`.
- Produces:
  - `MatchableTerm.init(key:displaySize:phrases:exactOnly: [String] = [])`. Exact-only phrases join `phrases` but not `fuzzyPhrases`, and get no derivatives.
  - `MatchableTerm.adding(exactOnly: [String]) -> MatchableTerm`.
  - `PhraseIndex.closestCardTerms(to phrase: String, limit: Int) -> [TermKey]`, nearest first by edit distance to any name or alias, then by key.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/TermMatcherTests/CorrectionPhraseTests.swift`**
```swift
import Foundation
import RulesContent
import Testing
@testable import TermMatcher

@Suite struct CorrectionPhraseTests {
    static let grappled = TermKey(category: .condition, name: "Grappled")
    static let bane = TermKey(category: .spell, name: "Bane")

    let index = PhraseIndex(terms: [
        Fixtures.term("Grappled", .condition, .card).adding(exactOnly: ["gravel"]),
        Fixtures.term("Bane", .spell, .card).adding(exactOnly: ["vein on"]),
        Fixtures.term("Fireball", .spell, .card),
        Fixtures.term("Help", .action, .chip),
    ])

    func detect(_ text: String, muted: Set<TermKey> = []) -> [Detection] {
        var engine = DetectionEngine(index: index, muted: muted)
        return engine.process(text, at: Date(timeIntervalSinceReferenceDate: 0)).detections
    }

    @Test func aCorrectionMatchesExactly() {
        #expect(detect("We crossed the gravel") == [.heard(keys: [Self.grappled], displaySize: .card)])
    }

    @Test func aMultiWordCorrectionMatches() {
        #expect(detect("I cast vein on the rug.") == [.heard(keys: [Self.bane], displaySize: .card)])
    }

    @Test func aCorrectionNeverFuzzes() {
        #expect(detect("Don't grovel") == [])
    }

    @Test func aCorrectionGetsNoDerivatives() {
        #expect(detect("so many gravels") == [])
    }

    @Test func mutingTheTermSilencesItsCorrections() {
        #expect(detect("the gravel", muted: [Self.grappled]) == [])
    }

    @Test func voiceCommandsUseCorrectionsButNeverFuzzThem() {
        #expect(detect("Rules lawyer, gravel") == [.asked(keys: [Self.grappled])])
        #expect(detect("Rules lawyer, grovel") == [.notFound(query: "grovel")])
    }

    @Test func addingKeepsNamesAliasesAndDerivatives() {
        let original = Fixtures.term("Blinded", .condition, .card, aliases: ["blind"])
        #expect(original.phrases == ["blinded", "blind", "blinde"])
        let corrected = original.adding(exactOnly: ["blinde", "Blind", "bladed"])
        #expect(corrected.fuzzyPhrases == original.fuzzyPhrases)
        #expect(corrected.phrases == original.phrases + ["bladed"])
        #expect(corrected.key == original.key)
        #expect(corrected.displaySize == .card)
    }

    @Test func closestCardTermsAreNearestFirstAndSkipChips() {
        #expect(index.closestCardTerms(to: "gravel", limit: 2).first == Self.grappled)
        #expect(index.closestCardTerms(to: "Bain", limit: 1) == [Self.bane])
        #expect(index.closestCardTerms(to: "help", limit: 10).count == 3)
        #expect(!index.closestCardTerms(to: "help", limit: 10).contains(TermKey(category: .action, name: "Help")))
        #expect(index.closestCardTerms(to: "", limit: 3).isEmpty)
        #expect(index.closestCardTerms(to: "gravel", limit: 0).isEmpty)
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep error: | sort -u`
Expected: The build fails with "value of type 'MatchableTerm' has no member 'adding'."

- [ ] **Step 3: Implement**

**Edit: `Packages/RulesLawyerCore/Sources/TermMatcher/MatchableTerm.swift`**
Replace:
```swift
public struct MatchableTerm: Equatable, Sendable {
    public let key: TermKey
    public let displaySize: DisplaySize
    /// Every phrase that matches exactly: names and aliases, then derivatives.
    public let phrases: [String]
    /// Names and aliases only. These are the only phrases eligible as fuzzy targets.
    public let fuzzyPhrases: [String]

    public init(key: TermKey, displaySize: DisplaySize, phrases: [String], derivatives: [String] = []) {
        self.key = key
        self.displaySize = displaySize
        var seen = Set<String>()
        let names = phrases.map(Normalizer.normalize).filter { !$0.isEmpty && seen.insert($0).inserted }
        let derived = derivatives.map(Normalizer.normalize).filter { !$0.isEmpty && seen.insert($0).inserted }
        self.fuzzyPhrases = names
        self.phrases = names + derived
    }
```
With:
```swift
public struct MatchableTerm: Equatable, Sendable {
    public let key: TermKey
    public let displaySize: DisplaySize
    /// Every phrase that matches exactly: names and aliases, then derivatives and exact-only phrases.
    public let phrases: [String]
    /// Names and aliases only. These are the only phrases eligible as fuzzy targets.
    public let fuzzyPhrases: [String]

    /// `derivatives` and `exactOnly` match only exactly. Exact-only phrases are corrections: a correction is already
    /// a mishearing, so fuzzing it would catch more mishearings of the mishearing ("gravel" would catch "grovel").
    public init(key: TermKey, displaySize: DisplaySize, phrases: [String], derivatives: [String] = [], exactOnly: [String] = []) {
        self.key = key
        self.displaySize = displaySize
        var seen = Set<String>()
        let names = phrases.map(Normalizer.normalize).filter { !$0.isEmpty && seen.insert($0).inserted }
        let derived = (derivatives + exactOnly).map(Normalizer.normalize).filter { !$0.isEmpty && seen.insert($0).inserted }
        self.fuzzyPhrases = names
        self.phrases = names + derived
    }
```

**Edit: `Packages/RulesLawyerCore/Sources/TermMatcher/MatchableTerm.swift`**
Replace:
```swift
            derivatives: Derivatives.forms(of: entry.name)
        )
    }
}
```
With:
```swift
            derivatives: Derivatives.forms(of: entry.name)
        )
    }

    /// The same term with more phrases that match only exactly, such as corrections.
    public func adding(exactOnly extra: [String]) -> MatchableTerm {
        MatchableTerm(key: key, displaySize: displaySize, phrases: fuzzyPhrases, exactOnly: Array(phrases.dropFirst(fuzzyPhrases.count)) + extra)
    }
}
```

**Edit: `Packages/RulesLawyerCore/Sources/TermMatcher/PhraseIndex.swift`**
Replace:
```swift
        return (earliest...range.lowerBound).contains { phraseStarts.contains(tokens[$0...].joined(separator: " ")) }
    }

    public func matches(in tokens: [String], fuzzy scope: FuzzyScope) -> [PhraseMatch] {
        var candidates: [PhraseMatch] = []
        for start in tokens.indices {
```
With:
```swift
        return (earliest...range.lowerBound).contains { phraseStarts.contains(tokens[$0...].joined(separator: " ")) }
    }

    /// Card terms whose names or aliases are closest to `phrase` by edit distance, nearest first, ties by key.
    /// The correction picker suggests these for a misheard selection.
    public func closestCardTerms(to phrase: String, limit: Int) -> [TermKey] {
        let target = Normalizer.normalize(phrase)
        guard !target.isEmpty, limit > 0 else { return [] }
        let ranked: [(distance: Int, key: TermKey)] = terms.values.compactMap { term in
            guard term.displaySize == .card,
                  let distance = term.fuzzyPhrases.map({ Fuzzy.editDistance(target, $0) }).min() else { return nil }
            return (distance, term.key)
        }
        return ranked.sorted { ($0.distance, $0.key) < ($1.distance, $1.key) }.prefix(limit).map(\.key)
    }

    public func matches(in tokens: [String], fuzzy scope: FuzzyScope) -> [PhraseMatch] {
        var candidates: [PhraseMatch] = []
        for start in tokens.indices {
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep -E "warning:|Test run with"`
Expected: 76, 21, and 46 tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add exact-only phrases for corrections"
```

### Task 3: Line ids, rehighlighting, and reveal

**Files:**
- Modify: `Packages/RulesLawyerCore/Sources/Feed/TranscriptBuffer.swift`
- Modify: `Packages/RulesLawyerCore/Sources/Feed/FeedModel.swift`
- Test: `Packages/RulesLawyerCore/Tests/FeedTests/TranscriptBufferTests.swift`, `Packages/RulesLawyerCore/Tests/FeedTests/FeedModelTests.swift`

**Interfaces:**
- Consumes: `ProcessedSegment`, `Highlight`, and `FeedModel.surface(_:at:)`.
- Produces:
  - `TranscriptBuffer.Line.id: Int`, counting up from 0 for each buffer.
  - `TranscriptBuffer.line(id:) -> Line?`.
  - `TranscriptBuffer.rehighlight(_ highlights: (String) -> [Highlight])`. It keeps each line's wake and asked highlights, replaces its card and chip highlights with fresh ones that don't overlap them, and leaves detections alone.
  - `FeedModel.reveal(_ keys: Set<TermKey>, displaySize: DisplaySize, at: Date)`. It surfaces the keys as heard and selects them, even while the feed is frozen.

- [ ] **Step 1: Write the failing tests**

**Edit: `Packages/RulesLawyerCore/Tests/FeedTests/FeedModelTests.swift`**
Replace:
```swift
        #expect(feed.pinned.map(\.id) == [item(fireball)])
        #expect(feed.selection == nil)
    }
}
```
With:
```swift
        #expect(feed.pinned.map(\.id) == [item(fireball)])
        #expect(feed.selection == nil)
    }

    @Test func revealShowsAndOpensATermEvenWhileHeld() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.touch(at: at(1))
        feed.reveal([help], displaySize: .chip, at: at(2))

        #expect(feed.heard.map(\.id) == [item(help), item(fireball)])
        #expect(feed.heard.first?.origin == .heard)
        #expect(feed.selection == item(help))
        #expect(feed.isFrozen)
        #expect(feed.newCount == 0)
    }

    @Test func revealOfAnItemAlreadyInTheFeedMovesItUp() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.reveal([stunned], displaySize: .card, at: at(2))
        #expect(feed.heard.map(\.id) == [item(stunned), item(fireball)])
        #expect(feed.heard.first?.heardCount == 2)
    }
}
```

**Edit: `Packages/RulesLawyerCore/Tests/FeedTests/TranscriptBufferTests.swift`**
Replace:
```swift
        buffer.showPreview(preview)
        #expect(buffer.volatile?.highlights == [])
    }
}
```
With:
```swift
        buffer.showPreview(preview)
        #expect(buffer.volatile?.highlights == [])
    }

    @Test func lineIDsIncreaseAndOutliveOlderLines() {
        var buffer = TranscriptBuffer(window: 10)
        buffer.append(segment("one"), at: at(0))
        buffer.append(segment("two"), at: at(0))
        buffer.append(segment("three"), at: at(11))
        #expect(buffer.lines.map(\.id) == [2])
        #expect(buffer.line(id: 2)?.segment.text == "three")
        #expect(buffer.line(id: 0) == nil)
    }

    @Test func rehighlightAddsNewTermsAndKeepsWakeAndAsked() {
        let bane = TermKey(category: .spell, name: "Bane")
        let light = TermKey(category: .spell, name: "Light")
        let text = "Rules lawyer, light, then vein on"
        let wake = Highlight(range: text.range(of: "Rules lawyer")!, kind: .wake, keys: [])
        let asked = Highlight(range: text.range(of: "light")!, kind: .asked, keys: [light])
        var buffer = TranscriptBuffer()
        buffer.append(ProcessedSegment(text: text, detections: [.asked(keys: [light])], highlights: [wake, asked]), at: at(0))

        buffer.rehighlight { text in [
            Highlight(range: text.range(of: "vein on")!, kind: .card, keys: [bane]),
            Highlight(range: text.range(of: "light")!, kind: .chip, keys: [light]),
            Highlight(range: text.range(of: "Rules")!, kind: .wake, keys: []),
        ] }

        let line = buffer.lines[0]
        #expect(line.id == 0)
        #expect(line.segment.detections == [.asked(keys: [light])])
        #expect(line.segment.highlights == [wake, asked, Highlight(range: text.range(of: "vein on")!, kind: .card, keys: [bane])])
    }

    @Test func rehighlightDropsTermsThatNoLongerMatch() {
        let text = "I cast fireball"
        let fireball = Highlight(range: text.range(of: "fireball")!, kind: .card, keys: [TermKey(category: .spell, name: "Fireball")])
        var buffer = TranscriptBuffer()
        buffer.append(ProcessedSegment(text: text, detections: [], highlights: [fireball]), at: at(0))
        buffer.rehighlight { _ in [] }
        #expect(buffer.lines[0].segment.highlights == [])
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep error: | sort -u`
Expected: The build fails with "value of type 'TranscriptBuffer.Line' has no member 'id'," among others.

- [ ] **Step 3: Implement**

**Edit: `Packages/RulesLawyerCore/Sources/Feed/FeedModel.swift`**
Replace:
```swift
        }
    }

    public mutating func touch(at now: Date) {
        isFrozen = true
        lastTouchAt = now
```
With:
```swift
        }
    }

    /// Puts heard terms at the top of the feed and opens them, even while the feed is held.
    /// Used right after the user saves a correction, so they see it work.
    public mutating func reveal(_ keys: Set<TermKey>, displaySize: DisplaySize, at now: Date) {
        guard !keys.isEmpty else { return }
        surface(.heard(keys: keys, displaySize: displaySize), at: now)
        selection = .terms(keys)
    }

    public mutating func touch(at now: Date) {
        isFrozen = true
        lastTouchAt = now
```

**Edit: `Packages/RulesLawyerCore/Sources/Feed/TranscriptBuffer.swift`**
Replace:
```swift
/// It lives in memory only and is never saved.
public struct TranscriptBuffer: Sendable {
    public struct Line: Equatable, Sendable {
        public let segment: ProcessedSegment
        public let at: Date
    }
```
With:
```swift
/// It lives in memory only and is never saved.
public struct TranscriptBuffer: Sendable {
    public struct Line: Equatable, Sendable {
        /// Unique within the buffer and increasing, so a selection in the strip can refer to its line.
        public let id: Int
        public let segment: ProcessedSegment
        public let at: Date
    }
```

**Edit: `Packages/RulesLawyerCore/Sources/Feed/TranscriptBuffer.swift`**
Replace:
```swift
    public private(set) var lines: [Line] = []
    /// The in-progress text, with highlights on any of it that has already matched.
    public private(set) var volatile: ProcessedSegment?

    public init(window: TimeInterval = 180) {
        self.window = window
    }

    public mutating func append(_ segment: ProcessedSegment, at now: Date) {
        lines.append(Line(segment: segment, at: now))
        volatile = nil
        lines.removeAll { now.timeIntervalSince($0.at) > window }
    }

    /// Replaces the in-progress text, without highlights. Blank text clears it.
    public mutating func setVolatile(_ text: String?) {
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
```
With:
```swift
    public private(set) var lines: [Line] = []
    /// The in-progress text, with highlights on any of it that has already matched.
    public private(set) var volatile: ProcessedSegment?
    private var nextLineID = 0

    public init(window: TimeInterval = 180) {
        self.window = window
    }

    public mutating func append(_ segment: ProcessedSegment, at now: Date) {
        lines.append(Line(id: nextLineID, segment: segment, at: now))
        nextLineID += 1
        volatile = nil
        lines.removeAll { now.timeIntervalSince($0.at) > window }
    }

    public func line(id: Int) -> Line? {
        lines.first { $0.id == id }
    }

    /// Recomputes the term highlights of every kept line after the content changes, so words that match now
    /// light up. Wake-phrase and asked highlights stay as they were, and new term highlights that overlap them
    /// are dropped. Detections don't change, so nothing re-enters the feed.
    public mutating func rehighlight(_ highlights: (String) -> [Highlight]) {
        lines = lines.map { line in
            let kept = line.segment.highlights.filter { $0.kind == .wake || $0.kind == .asked }
            let fresh = highlights(line.segment.text).filter { highlight in
                (highlight.kind == .card || highlight.kind == .chip) && !kept.contains { $0.range.overlaps(highlight.range) }
            }
            let segment = ProcessedSegment(
                text: line.segment.text,
                detections: line.segment.detections,
                highlights: (kept + fresh).sorted { $0.range.lowerBound < $1.range.lowerBound }
            )
            return Line(id: line.id, segment: segment, at: line.at)
        }
    }

    /// Replaces the in-progress text, without highlights. Blank text clears it.
    public mutating func setVolatile(_ text: String?) {
        guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep -E "warning:|Test run with"`
Expected: 76, 21, and 51 tests pass, with no warnings.

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run with"`
Expected: 84 `LiveSession` tests and 4 `AppUI` tests still pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add line ids, rehighlighting, and reveal"
```

### Task 4: Store corrections

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/RulesContent/Correction.swift`
- Modify: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`
- Create: `Packages/PackStore/Sources/PackStore/CorrectionStorage.swift`
- Test: `Packages/PackStore/Tests/PackStoreTests/CorrectionStorageTests.swift`

**Interfaces:**
- Consumes: `TermKey`, `Normalizer`, and `PackDatabase`'s GRDB `DatabaseQueue` and migrator.
- Produces:
  - `public struct Correction: Hashable, Codable, Sendable` with `phrase` (normalized by the initializer), `term: TermKey`, and `createdAt: Date`.
  - The `v3-corrections` migration: a `correction` table with `phrase`, `category`, `normalizedName`, and `createdAt` (seconds since the reference date, so dates round-trip exactly), keyed by phrase, category, and name.
  - `PackDatabase.corrections() throws -> [Correction]`, sorted by phrase, then term.
  - `PackDatabase.add(_ correction: Correction) throws`. Adding an existing phrase and term changes nothing; an empty phrase is ignored.
  - `PackDatabase.delete(_ correction: Correction) throws`.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/PackStore/Tests/PackStoreTests/CorrectionStorageTests.swift`**
```swift
import Foundation
import RulesContent
import Testing
@testable import PackStore

@Suite struct CorrectionStorageTests {
    let database = try! PackDatabase.inMemory()
    let grappled = Fixtures.grappled.termKey
    let fireball = Fixtures.fireball.termKey
    let t0 = Date(timeIntervalSinceReferenceDate: 812_345_678.123456)

    @Test func nothingIsSavedAtFirst() throws {
        #expect(try database.corrections().isEmpty)
    }

    @Test func savedCorrectionsReadBackByPhraseWithExactDates() throws {
        let gravel = Correction(phrase: "Gravel", term: grappled, createdAt: t0)
        let fireBall = Correction(phrase: "fire, ball!", term: fireball, createdAt: t0 + 1)
        try database.add(gravel)
        try database.add(fireBall)
        #expect(try database.corrections() == [fireBall, gravel])
        #expect(try database.corrections().map(\.phrase) == ["fire ball", "gravel"])
        #expect(try database.corrections().last?.createdAt == t0)
    }

    @Test func savingTheSameCorrectionAgainKeepsTheFirst() throws {
        try database.add(Correction(phrase: "gravel", term: grappled, createdAt: t0))
        try database.add(Correction(phrase: "GRAVEL", term: grappled, createdAt: t0 + 60))
        #expect(try database.corrections() == [Correction(phrase: "gravel", term: grappled, createdAt: t0)])
    }

    @Test func onePhraseCanMapToTwoTerms() throws {
        let grapple = Fixtures.grapple.termKey
        try database.add(Correction(phrase: "gravel", term: grappled, createdAt: t0))
        try database.add(Correction(phrase: "gravel", term: grapple, createdAt: t0))
        #expect(try database.corrections().map(\.term) == [grapple, grappled])
    }

    @Test func anEmptyPhraseIsIgnored() throws {
        try database.add(Correction(phrase: " ,. ", term: grappled, createdAt: t0))
        #expect(try database.corrections().isEmpty)
    }

    @Test func deletingRemovesOnlyThatCorrection() throws {
        let gravel = Correction(phrase: "gravel", term: grappled, createdAt: t0)
        let grovel = Correction(phrase: "grovel", term: grappled, createdAt: t0)
        try database.add(gravel)
        try database.add(grovel)
        try database.delete(Correction(phrase: "gravel", term: grappled, createdAt: .distantPast))
        #expect(try database.corrections() == [grovel])
    }

    @Test func correctionsSurviveDeletingTheirTermsPack() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.grappled]))
        try database.add(Correction(phrase: "gravel", term: grappled, createdAt: t0))
        try database.delete(packID: "homebrew")
        #expect(try database.corrections().count == 1)
    }

    @Test func aDatabaseFromBeforeCorrectionsGainsTheTableAndKeepsItsPacks() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "PackStoreTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.sqlite")
        let old = try PackDatabase(url: url)
        try old.install(Fixtures.pack("homebrew", entries: [Fixtures.grappled]))
        try old.queue.write { db in
            try db.execute(sql: "DROP TABLE correction")
            try db.execute(sql: "DELETE FROM grdb_migrations WHERE identifier = 'v3-corrections'")
        }

        let reopened = try PackDatabase(url: url)
        #expect(try reopened.installedPacks().map(\.id) == ["homebrew"])
        try reopened.add(Correction(phrase: "gravel", term: grappled, createdAt: t0))
        #expect(try reopened.corrections().count == 1)
    }

    @Test func correctionsAreKeptInTheDatabaseFile() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "PackStoreTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.sqlite")
        try PackDatabase(url: url).add(Correction(phrase: "gravel", term: grappled, createdAt: t0))
        #expect(try PackDatabase(url: url).corrections() == [Correction(phrase: "gravel", term: grappled, createdAt: t0)])
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/PackStore 2>&1 | grep error: | sort -u`
Expected: The build fails with "cannot find 'Correction' in scope," among others.

- [ ] **Step 3: Implement**

**File: `Packages/PackStore/Sources/PackStore/CorrectionStorage.swift`**
```swift
import Foundation
import GRDB
import RulesContent

/// Corrections, keyed by phrase and term. Like mutes and pins, they don't belong to a pack, so updating,
/// disabling, or deleting packs never removes them.
extension PackDatabase {
    /// Every saved correction, by phrase, then term.
    public func corrections() throws -> [Correction] {
        try queue.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM correction ORDER BY phrase, category, normalizedName").compactMap { row in
                TermCategory(rawValue: row["category"]).map { category in
                    Correction(
                        phrase: row["phrase"],
                        term: TermKey(category: category, name: row["normalizedName"]),
                        createdAt: Date(timeIntervalSinceReferenceDate: row["createdAt"])
                    )
                }
            }
        }
    }

    /// Saves a correction. Saving the same phrase and term again keeps the first one. An empty phrase is ignored.
    public func add(_ correction: Correction) throws {
        guard !correction.phrase.isEmpty else { return }
        try queue.write { db in
            try db.execute(
                sql: "INSERT OR IGNORE INTO correction (phrase, category, normalizedName, createdAt) VALUES (?, ?, ?, ?)",
                arguments: [correction.phrase, correction.term.category.rawValue, correction.term.normalizedName, correction.createdAt.timeIntervalSinceReferenceDate]
            )
        }
    }

    public func delete(_ correction: Correction) throws {
        try queue.write { db in
            try db.execute(
                sql: "DELETE FROM correction WHERE phrase = ? AND category = ? AND normalizedName = ?",
                arguments: [correction.phrase, correction.term.category.rawValue, correction.term.normalizedName]
            )
        }
    }
}
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
    case builtInPack(id: String)
}

/// Packs, their entries, and the user's pins and mutes, in one SQLite database.
/// Priority is a number per pack: lower comes first, and the first pack wins when two share a term.
public final class PackDatabase: Sendable {
    let queue: DatabaseQueue
```
With:
```swift
    case builtInPack(id: String)
}

/// Packs, their entries, and the user's pins, mutes, and corrections, in one SQLite database.
/// Priority is a number per pack: lower comes first, and the first pack wins when two share a term.
public final class PackDatabase: Sendable {
    let queue: DatabaseQueue
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
                t.column("body")
            }
        }
        return migrator
    }()
}
```
With:
```swift
                t.column("body")
            }
        }
        // `createdAt` is seconds since 2001, so a saved date reads back exactly.
        migrator.registerMigration("v3-corrections") { db in
            try db.create(table: "correction") { t in
                t.column("phrase", .text).notNull()
                t.column("category", .text).notNull()
                t.column("normalizedName", .text).notNull()
                t.column("createdAt", .double).notNull()
                t.primaryKey(["phrase", "category", "normalizedName"])
            }
        }
        return migrator
    }()
}
```

**File: `Packages/RulesLawyerCore/Sources/RulesContent/Correction.swift`**
```swift
import Foundation

/// A phrase the transcriber produces, mapped to the term that was meant: "gravel" to Grappled (condition).
/// It's kept on the device apart from packs and keyed by term, so it survives pack updates and reordering.
public struct Correction: Hashable, Codable, Sendable {
    /// Normalized, like a term's name.
    public let phrase: String
    public let term: TermKey
    public let createdAt: Date

    public init(phrase: String, term: TermKey, createdAt: Date) {
        self.phrase = Normalizer.normalize(phrase)
        self.term = term
        self.createdAt = createdAt
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/PackStore 2>&1 | grep -E "warning:|Test run with"`
Expected: 38 tests pass, with no warnings.

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep -E "warning:|Test run with"`
Expected: 76, 21, and 51 tests still pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerCore Packages/PackStore
git commit -m "Store corrections in the pack database"
```

### Task 5: Check corrections before saving

**Files:**
- Modify: `Sources/LiveSession/ContentLibrary.swift`
- Create: `Sources/LiveSession/CorrectionCheck.swift`
- Test: `Tests/LiveSessionTests/CorrectionCheckTests.swift`

**Interfaces:**
- Consumes: Task 1's `EverydayWords`, Task 2's `adding(exactOnly:)`, Task 4's `Correction`, `CommandParser.findWake(in:)`, and `Entry.labelWithCategory`.
- Produces:
  - `ContentLibrary.init(packs:corrections: [Correction] = [])`, `corrections`, `isActive(_ correction:) -> Bool`, and `label(for: TermKey) -> String` ("Grappled (condition)", or the saved name when no enabled pack has the term).
  - `public struct CorrectionCheck: Equatable, Sendable`, with `init(text:term:library:everyday:parser:)`, `phrase`, `term`, `block: Block?`, `warnings: [Warning]` (empty when blocked), and `canSave`.
  - `CorrectionCheck.Block` (`empty`, `wakePhrase`, `alreadyFinds`) and `CorrectionCheck.Warning` (`commonWords`, `alreadyMatches([TermKey])`).
  - `CorrectionCheck.phraseBlock(_ text: String, parser:) -> Block?`, for the blocks that apply whichever term is chosen.
  - Messages: `CorrectionCheck.message(for: Block)`, `blockMessage(library:) -> String?`, and `message(for: Warning, library:)`.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/CorrectionCheckTests.swift`**
```swift
import Foundation
import RulesContent
import TermMatcher
import Testing
@testable import LiveSession

@Suite struct CorrectionCheckTests {
    let library = Fixtures.library
    let everyday = EverydayWords.english

    func check(_ text: String, for term: TermKey = Fixtures.stunned) -> CorrectionCheck {
        CorrectionCheck(text: text, term: term, library: library, everyday: everyday)
    }

    @Test func correctionsJoinTheIndexOnlyForTermsInTheLibrary() {
        let missing = TermKey(category: .condition, name: "Grappled")
        let corrections = [
            Correction(phrase: "stun dead", term: Fixtures.stunned, createdAt: Fixtures.start),
            Correction(phrase: "gravel", term: missing, createdAt: Fixtures.start),
        ]
        let library = ContentLibrary(packs: [Fixtures.pack], corrections: corrections)
        #expect(library.index.matches(in: ["stun", "dead"], fuzzy: .none).map(\.keys) == [[Fixtures.stunned]])
        #expect(library.index.matches(in: ["gravel"], fuzzy: .none).isEmpty)
        #expect(library.corrections == corrections)
        #expect(library.isActive(corrections[0]))
        #expect(!library.isActive(corrections[1]))
    }

    @Test func aRareWordSavesWithoutWarnings() {
        let result = check("Tol the dead")
        #expect(result.phrase == "tol the dead")
        #expect(result.canSave)
        #expect(result.warnings.isEmpty)
    }

    @Test func everyWordCommonWarns() {
        #expect(check("gravel").warnings == [.commonWords])
        #expect(check("vein on").warnings == [.commonWords])
        #expect(check("the main").warnings == [.commonWords])
        #expect(check("gravel").canSave)
    }

    @Test func aShortSingleWordWarnsEvenIfRare() {
        #expect(check("Bain").warnings == [.commonWords])
        #expect(check("Bains").warnings.isEmpty)
    }

    @Test func aPhraseThatMatchesAnotherTermWarns() {
        let result = check("light")
        #expect(result.warnings == [.commonWords, .alreadyMatches([Fixtures.lightSpell])])
        #expect(result.message(for: .alreadyMatches([Fixtures.lightSpell]), library: library) == "“light” already matches Light (spell). Both will show.")
    }

    @Test func aPhraseThatAlreadyFindsTheTermIsBlocked() {
        let result = check("Eldridge blast", for: Fixtures.eldritchBlast)
        #expect(result.block == .alreadyFinds)
        #expect(!result.canSave)
        #expect(result.warnings.isEmpty)
        #expect(result.blockMessage(library: library) == "“eldridge blast” already finds Eldritch Blast (spell).")
    }

    @Test func theWakePhraseAndItsMishearingsAreBlocked() {
        #expect(check("rules lawyer gravel").block == .wakePhrase)
        #expect(check("Rule slayer").block == .wakePhrase)
        #expect(CorrectionCheck.phraseBlock("the rules liar") == .wakePhrase)
        #expect(CorrectionCheck.phraseBlock("gravel") == nil)
    }

    @Test func punctuationAloneIsBlocked() {
        #expect(check(" ,. ").block == .empty)
        #expect(CorrectionCheck.phraseBlock("—") == .empty)
    }

    @Test func messagesReadNaturally() {
        #expect(check("gravel").message(for: .commonWords, library: library) == "“gravel” is a common word. Expect false alarms when it's said for other reasons.")
        #expect(check("vein on").message(for: .commonWords, library: library) == "“vein on” is made of common words. Expect false alarms when it's said for other reasons.")
        #expect(check(" ").blockMessage(library: library) == "Select at least one word.")
        #expect(check("gravel").blockMessage(library: library) == nil)
        #expect(library.label(for: Fixtures.stunned) == "Stunned (condition)")
        let missing = TermKey(category: .condition, name: "Grappled")
        #expect(library.label(for: missing) == "grappled (condition)")
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep error: | sort -u`
Expected: The build fails with "cannot find type 'CorrectionCheck' in scope."

- [ ] **Step 3: Implement**

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`**
Replace:
```swift
public struct ContentLibrary: Sendable {
    public let packs: [Pack]
    public let index: PhraseIndex
    private let sourcesByKey: [TermKey: [SourcedEntry]]

    /// Packs in priority order: when two packs share a term key, the first one's entry is used.
    public init(packs: [Pack]) {
        var sources: [TermKey: [SourcedEntry]] = [:]
        for pack in packs {
            for entry in pack.entries where !(sources[entry.termKey]?.contains { $0.packID == pack.id } ?? false) {
```
With:
```swift
public struct ContentLibrary: Sendable {
    public let packs: [Pack]
    public let index: PhraseIndex
    /// Every saved correction, including inactive ones whose term isn't in any enabled pack.
    public let corrections: [Correction]
    private let sourcesByKey: [TermKey: [SourcedEntry]]

    /// Packs in priority order: when two packs share a term key, the first one's entry is used.
    /// Each correction becomes an exact-only phrase of its term, if an enabled pack has that term.
    public init(packs: [Pack], corrections: [Correction] = []) {
        var sources: [TermKey: [SourcedEntry]] = [:]
        for pack in packs {
            for entry in pack.entries where !(sources[entry.termKey]?.contains { $0.packID == pack.id } ?? false) {
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`**
Replace:
```swift
            }
        }
        let resolver = DisplaySizeResolver(everydayWords: [])
        self.packs = packs
        self.sourcesByKey = sources
        self.index = PhraseIndex(terms: sources.values.map { MatchableTerm.from($0[0].entry, displaySize: resolver.resolve($0[0].entry)) })
    }

    public static func bundled(at url: URL) throws -> ContentLibrary {
```
With:
```swift
            }
        }
        let resolver = DisplaySizeResolver(everydayWords: [])
        let corrected = Dictionary(grouping: corrections, by: \.term).mapValues { $0.map(\.phrase) }
        self.packs = packs
        self.corrections = corrections
        self.sourcesByKey = sources
        self.index = PhraseIndex(terms: sources.values.map { sources in
            let entry = sources[0].entry
            return MatchableTerm.from(entry, displaySize: resolver.resolve(entry)).adding(exactOnly: corrected[entry.termKey] ?? [])
        })
    }

    public static func bundled(at url: URL) throws -> ContentLibrary {
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`**
Replace:
```swift
    public func displaySize(for keys: Set<TermKey>) -> DisplaySize {
        keys.contains { displaySize(for: $0) == .card } ? .card : .chip
    }
}
```
With:
```swift
    public func displaySize(for keys: Set<TermKey>) -> DisplaySize {
        keys.contains { displaySize(for: $0) == .card } ? .card : .chip
    }

    /// A correction matches only while an enabled pack has its term.
    public func isActive(_ correction: Correction) -> Bool {
        entry(for: correction.term) != nil
    }

    /// "Grappled (condition)", or the saved name when no enabled pack has the term.
    public func label(for key: TermKey) -> String {
        entry(for: key)?.labelWithCategory ?? "\(key.normalizedName) (\(key.category.displayName.lowercased()))"
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/CorrectionCheck.swift`**
```swift
import Foundation
import RulesContent
import TermMatcher

/// What the correction picker says before saving a phrase as a correction for a term.
/// Warnings can be overridden with "Save anyway". Blocks can't.
public struct CorrectionCheck: Equatable, Sendable {
    public enum Block: Equatable, Sendable {
        /// Nothing is left once punctuation is removed.
        case empty
        /// The phrase contains the wake phrase or one of its accepted mishearings.
        case wakePhrase
        /// The phrase already finds this term.
        case alreadyFinds
    }

    public enum Warning: Hashable, Sendable {
        /// Every word is an everyday word, or the phrase is one word of four letters or fewer.
        case commonWords
        /// The whole phrase already matches these other terms exactly.
        case alreadyMatches([TermKey])
    }

    /// The normalized phrase that would be saved.
    public let phrase: String
    public let term: TermKey
    public let block: Block?
    public let warnings: [Warning]

    public var canSave: Bool { block == nil }

    /// The blocks that apply whichever term is chosen. The picker shows these before listing terms.
    public static func phraseBlock(_ text: String, parser: CommandParser = CommandParser()) -> Block? {
        let tokens = Normalizer.tokens(text)
        if tokens.isEmpty { return .empty }
        if parser.findWake(in: tokens) != nil { return .wakePhrase }
        return nil
    }

    public init(text: String, term: TermKey, library: ContentLibrary, everyday: EverydayWords, parser: CommandParser = CommandParser()) {
        let tokens = Normalizer.tokens(text)
        phrase = tokens.joined(separator: " ")
        self.term = term
        let matched = Set(library.index.matches(in: tokens, fuzzy: .none)
            .filter { $0.tokenRange == 0..<tokens.count }
            .flatMap(\.keys))
        if let block = Self.phraseBlock(text, parser: parser) {
            self.block = block
        } else if matched.contains(term) {
            block = .alreadyFinds
        } else {
            block = nil
        }
        var warnings: [Warning] = []
        if !tokens.isEmpty, tokens.allSatisfy(everyday.contains) || (tokens.count == 1 && tokens[0].count <= 4) {
            warnings.append(.commonWords)
        }
        let others = matched.subtracting([term])
        if !others.isEmpty {
            warnings.append(.alreadyMatches(others.sorted()))
        }
        self.warnings = block == nil ? warnings : []
    }

    // MARK: Messages

    /// The message for a block that applies whichever term is chosen.
    public static func message(for block: Block) -> String {
        switch block {
        case .empty:
            "Select at least one word."
        case .wakePhrase:
            "A correction can't include “Rules Lawyer” or the ways it gets misheard, because those start a voice command."
        case .alreadyFinds:
            "This phrase already finds that term."
        }
    }

    public func blockMessage(library: ContentLibrary) -> String? {
        guard let block else { return nil }
        if block == .alreadyFinds {
            return "“\(phrase)” already finds \(library.label(for: term))."
        }
        return Self.message(for: block)
    }

    public func message(for warning: Warning, library: ContentLibrary) -> String {
        switch warning {
        case .commonWords:
            let what = phrase.contains(" ") ? "is made of common words" : "is a common word"
            return "“\(phrase)” \(what). Expect false alarms when it's said for other reasons."
        case .alreadyMatches(let terms):
            let names = ListFormatter.localizedString(byJoining: terms.map { library.label(for: $0) })
            return "“\(phrase)” already matches \(names). Both will show."
        }
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run with"`
Expected: 93 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Check corrections before saving"
```

### Task 6: Select strip words

**Files:**
- Modify: `Sources/LiveSession/StripWords.swift`
- Create: `Sources/LiveSession/StripSelection.swift`
- Modify: `Sources/LiveSession/SessionModel.swift`
- Test: `Tests/LiveSessionTests/CorrectionSessionTests.swift`, `Tests/LiveSessionTests/StripWordsTests.swift`

**Interfaces:**
- Consumes: Task 2's `closestCardTerms`, Task 3's line ids, `rehighlight`, and `reveal`, Task 5's `ContentLibrary`, and `DetectionEngine.preview(_:settledTokens:)`.
- Produces:
  - `StripWord.Source: Hashable` (`lineID`, `index`) and `StripWord.source: Source?`, nil for in-progress words.
  - `StripWords.wordRanges(in: String) -> [Range<String.Index>]`, the strip's whitespace-separated words.
  - `public struct StripSelection: Equatable, Sendable` with `lineID`, `words: ClosedRange<Int>`, `contains(_ source:)`, `extend(to:)`, `moveStart(to:)`, and `moveEnd(to:)`. The ends can't cross.
  - On `SessionModel`:
    - `stripSelection`, `beginSelection(at:)`, `tapWhileSelecting(_:)`, `moveSelectionStart(to:)`, `moveSelectionEnd(to:)`, and `cancelSelection()`.
    - `selectedText: String?`, the selected words as the strip shows them, without punctuation at either end.
    - `correctionSuggestions(for:) -> [TermKey]`: up to three closest card terms, then terms surfaced in the last five minutes, newest first, without repeats.
    - `showCorrected(_ term:)`, which ends the selection and reveals the term.
  - `replaceLibrary(_:)` now also rehighlights the strip.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/CorrectionSessionTests.swift`**
```swift
import Feed
import Foundation
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct CorrectionSessionTests {
    let clock = TestClock()

    func makeSession() -> SessionModel {
        SessionModel(library: Fixtures.library, engine: DrivenEngine(), now: { [clock] in clock.now }, sleep: { _ in })
    }

    /// The strip word at `index` among the session's finalized words.
    func word(_ session: SessionModel, _ text: String, line: Int = 0) -> StripWord {
        session.stripWords.first { $0.text == text && $0.source?.lineID == line }!
    }

    @Test func finalizedWordsKnowTheirLineAndPlace() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.handle(.finalized("Fireball!"))
        #expect(session.stripWords.map(\.source) == [
            .init(lineID: 0, index: 0), .init(lineID: 0, index: 1), .init(lineID: 0, index: 2),
            .init(lineID: 0, index: 3), .init(lineID: 0, index: 4), .init(lineID: 0, index: 5),
            .init(lineID: 1, index: 0),
        ])
    }

    @Test func aLongPressSelectsAWordAndHoldsTheFeed() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        #expect(session.stripSelection == StripSelection(lineID: 0, word: 2))
        #expect(session.selectedText == "vein")
        #expect(session.feed.isFrozen)
    }

    @Test func inProgressWordsCantBeSelected() {
        let session = makeSession()
        session.beginSelection(at: StripWord(id: "volatile/0", runs: [StripRun("vein", .volatile)]))
        #expect(session.stripSelection == nil)
        #expect(!session.feed.isFrozen)
    }

    @Test func tappingAWordOfTheLineExtendsTheSelection() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        session.tapWhileSelecting(word(session, "on"))
        #expect(session.selectedText == "vein on")
        session.tapWhileSelecting(word(session, "cast"))
        #expect(session.selectedText == "cast vein on")
        session.tapWhileSelecting(word(session, "vein"))
        #expect(session.selectedText == "cast vein")
    }

    @Test func punctuationAtTheEndsIsLeftOut() {
        let session = makeSession()
        session.handle(.finalized("Then I cast fireball, an Eldridge blast."))
        session.beginSelection(at: word(session, "Eldridge"))
        session.tapWhileSelecting(word(session, "blast."))
        #expect(session.selectedText == "Eldridge blast")
    }

    @Test func tappingAnotherLineCancels() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.handle(.finalized("Fireball!"))
        session.beginSelection(at: word(session, "vein"))
        session.tapWhileSelecting(word(session, "Fireball!", line: 1))
        #expect(session.stripSelection == nil)
    }

    @Test func handlesMoveOneEndAndCantCross() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        session.moveSelectionEnd(to: word(session, "the"))
        #expect(session.selectedText == "vein on the")
        session.moveSelectionStart(to: word(session, "rug."))
        #expect(session.selectedText == "the")
        session.moveSelectionEnd(to: word(session, "I"))
        #expect(session.selectedText == "the")
        session.moveSelectionStart(to: word(session, "I"))
        #expect(session.selectedText == "I cast vein on the")
    }

    @Test func theSelectionEndsWhenItsLineLeavesTheStrip() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        clock.advance(200)
        session.handle(.finalized("Much later."))
        #expect(session.stripSelection == nil)
        #expect(session.selectedText == nil)
    }

    @Test func aNewCorrectionLightsUpTheStripWithoutAddingToTheFeed() {
        let session = makeSession()
        session.handle(.finalized("Rules lawyer, look up the stunned condition."))
        session.handle(.finalized("I cast vein on the rug."))
        let corrections = [Correction(phrase: "vein on", term: Fixtures.stunned, createdAt: clock.now)]
        session.replaceLibrary(ContentLibrary(packs: [Fixtures.pack], corrections: corrections))

        let veinOn = session.stripWords.filter { $0.source?.lineID == 1 && ["vein", "on"].contains($0.text) }
        #expect(veinOn.map(\.runs) == [[StripRun("vein", .card(.condition), keys: [Fixtures.stunned])], [StripRun("on", .card(.condition), keys: [Fixtures.stunned])]])
        #expect(word(session, "Rules").runs == [StripRun("Rules", .wake)])
        #expect(word(session, "stunned").runs == [StripRun("stunned", .asked, keys: [Fixtures.stunned])])
        #expect(session.feed.heard.map(\.heardCount) == [1])
    }

    @Test func showingACorrectionRevealsItsTermEvenWhileHeld() {
        let session = makeSession()
        session.handle(.finalized("I cast vein on the rug."))
        session.beginSelection(at: word(session, "vein"))
        session.showCorrected(Fixtures.stunned)
        #expect(session.stripSelection == nil)
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.stunned])])
        #expect(session.feed.selection == .terms([Fixtures.stunned]))
        #expect(session.feed.isFrozen)
    }

    @Test func suggestionsAreClosestTermsThenRecentOnes() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        clock.advance(400)
        session.handle(.finalized("Light"))
        session.handle(.finalized("Stunned"))
        #expect(session.correctionSuggestions(for: "stund") == [Fixtures.stunned, Fixtures.fireball, Fixtures.eldritchBlast, Fixtures.lightSpell])
    }
}
```

**Edit: `Packages/RulesLawyerApp/Tests/LiveSessionTests/StripWordsTests.swift`**
Replace:
```swift
        #expect(words.dropFirst().allSatisfy { $0.runs == [StripRun($0.text, .volatile)] })
        #expect(words.dropFirst().map(\.id) == ["volatile/0", "volatile/1", "volatile/2"])
        #expect(words.map(\.isInProgress) == [false, true, true, true])
    }

    @Test func matchedInProgressWordsAreHighlighted() {
```
With:
```swift
        #expect(words.dropFirst().allSatisfy { $0.runs == [StripRun($0.text, .volatile)] })
        #expect(words.dropFirst().map(\.id) == ["volatile/0", "volatile/1", "volatile/2"])
        #expect(words.map(\.isInProgress) == [false, true, true, true])
        #expect(words.map(\.source) == [StripWord.Source(lineID: 0, index: 0), nil, nil, nil])
    }

    @Test func matchedInProgressWordsAreHighlighted() {
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep error: | sort -u`
Expected: The build fails with "value of type 'StripWord' has no member 'source'," among others.

- [ ] **Step 3: Implement**

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
Replace:
```swift
    public private(set) var transcript = TranscriptBuffer()
    public private(set) var muteToast: MuteToast?
    public private(set) var device = DeviceConditions()
    public let listening: ListeningController
    public private(set) var library: ContentLibrary
    public var settings = ListeningSettings() {
```
With:
```swift
    public private(set) var transcript = TranscriptBuffer()
    public private(set) var muteToast: MuteToast?
    public private(set) var device = DeviceConditions()
    /// Words selected in the strip for a correction, if any.
    public private(set) var stripSelection: StripSelection?
    public let listening: ListeningController
    public private(set) var library: ContentLibrary
    public var settings = ListeningSettings() {
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
Replace:
```swift
            apply(newDetections, at: at)
            transcript.append(segment, at: at)
            settling.clear()
        }
    }

```
With:
```swift
            apply(newDetections, at: at)
            transcript.append(segment, at: at)
            settling.clear()
            if let stripSelection, transcript.line(id: stripSelection.lineID) == nil {
                self.stripSelection = nil
            }
        }
    }

```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
Replace:
```swift

    /// Switches to new content after packs change. Matching uses the new index, items whose terms are gone
    /// leave the feed, and saved pins reappear, in pin order, once all their terms are available again.
    public func replaceLibrary(_ library: ContentLibrary) {
        self.library = library
        detector.index = library.index
        for item in feed.pinned {
            feed.unpin(item.id)
        }
```
With:
```swift

    /// Switches to new content after packs change. Matching uses the new index, items whose terms are gone
    /// leave the feed, and saved pins reappear, in pin order, once all their terms are available again.
    /// Lines still in the strip get their highlights recomputed, so newly corrected words light up.
    public func replaceLibrary(_ library: ContentLibrary) {
        self.library = library
        detector.index = library.index
        let highlighter = DetectionEngine(index: library.index, muted: preferences.muted, commandsEnabled: settings.commandsEnabled)
        transcript.rehighlight { highlighter.preview($0, settledTokens: .max).highlights }
        for item in feed.pinned {
            feed.unpin(item.id)
        }
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
Replace:
```swift
        }
    }

    // MARK: Pins

    public func isPinned(_ key: FeedItemKey) -> Bool {
```
With:
```swift
        }
    }

    // MARK: Corrections

    /// Long-pressing a finalized word in the strip starts a selection there. Like any touch, it holds the feed.
    /// In-progress words can't be selected.
    public func beginSelection(at word: StripWord) {
        guard let source = word.source else { return }
        stripSelection = StripSelection(lineID: source.lineID, word: source.index)
        touch()
    }

    /// Tapping a word while selecting. A word of the same line extends the selection; anything else cancels it.
    public func tapWhileSelecting(_ word: StripWord) {
        guard var selection = stripSelection, let source = word.source, source.lineID == selection.lineID else {
            cancelSelection()
            return
        }
        selection.extend(to: source.index)
        stripSelection = selection
        touch()
    }

    /// Dragging the selection's start handle onto a word of the same line.
    public func moveSelectionStart(to word: StripWord) {
        guard var selection = stripSelection, let source = word.source, source.lineID == selection.lineID else { return }
        selection.moveStart(to: source.index)
        stripSelection = selection
    }

    /// Dragging the selection's end handle onto a word of the same line.
    public func moveSelectionEnd(to word: StripWord) {
        guard var selection = stripSelection, let source = word.source, source.lineID == selection.lineID else { return }
        selection.moveEnd(to: source.index)
        stripSelection = selection
    }

    public func cancelSelection() {
        stripSelection = nil
    }

    /// The selected words as the strip shows them, without punctuation at either end: "vein on" from "vein on the rug."
    public var selectedText: String? {
        guard let selection = stripSelection, let line = transcript.line(id: selection.lineID) else { return nil }
        let text = line.segment.text
        let ranges = StripWords.wordRanges(in: text)
        guard selection.words.upperBound < ranges.count else { return nil }
        let words = text[ranges[selection.words.lowerBound].lowerBound..<ranges[selection.words.upperBound].upperBound]
        return words.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
    }

    /// What the correction picker suggests before anything is typed: up to three card terms that are closest to
    /// the selection, then terms surfaced in the last five minutes, newest first. No term appears twice.
    public func correctionSuggestions(for text: String) -> [TermKey] {
        let at = now()
        let recent = (feed.heard + feed.pinned)
            .filter { $0.heardCount > 0 && at.timeIntervalSince($0.lastSurfacedAt) <= 300 }
            .sorted { $0.lastSurfacedAt > $1.lastSurfacedAt }
            .flatMap { item -> [TermKey] in
                guard case .terms(let keys) = item.id else { return [] }
                return keys.sorted()
            }
        var seen = Set<TermKey>()
        return (library.index.closestCardTerms(to: text, limit: 3) + recent).filter { seen.insert($0).inserted }
    }

    /// After a correction is saved and the library includes it: the selection ends, and the term appears at the
    /// top of the feed, open in the reader, as if it had just been heard.
    public func showCorrected(_ term: TermKey) {
        stripSelection = nil
        guard library.entry(for: term) != nil else { return }
        feed.reveal([term], displaySize: library.displaySize(for: term), at: now())
    }

    // MARK: Pins

    public func isPinned(_ key: FeedItemKey) -> Bool {
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/StripSelection.swift`**
```swift
/// Words selected in one finalized line of the strip, to save as a correction.
public struct StripSelection: Equatable, Sendable {
    public let lineID: Int
    /// Word positions in the line, first to last.
    public private(set) var words: ClosedRange<Int>

    public init(lineID: Int, word: Int) {
        self.lineID = lineID
        self.words = word...word
    }

    public func contains(_ source: StripWord.Source) -> Bool {
        source.lineID == lineID && words.contains(source.index)
    }

    /// Tapping another word of the line. A word before the selection becomes its first word, a word after it
    /// becomes its last, and a word inside it becomes the new last word.
    public mutating func extend(to index: Int) {
        if index < words.lowerBound {
            words = index...words.upperBound
        } else {
            words = words.lowerBound...index
        }
    }

    /// Dragging the start handle. It can't pass the last word.
    public mutating func moveStart(to index: Int) {
        words = min(index, words.upperBound)...words.upperBound
    }

    /// Dragging the end handle. It can't pass the first word.
    public mutating func moveEnd(to index: Int) {
        words = words.lowerBound...max(index, words.lowerBound)
    }
}
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/StripWords.swift`**
Replace:
```swift
/// One whitespace-separated word. It's split into runs where a highlight starts or ends inside it,
/// so "fireball," underlines "fireball" but not the comma.
public struct StripWord: Equatable, Identifiable, Sendable {
    public let id: String
    public let runs: [StripRun]

    public init(id: String, runs: [StripRun]) {
        self.id = id
        self.runs = runs
    }

    public var text: String { runs.map(\.text).joined() }
```
With:
```swift
/// One whitespace-separated word. It's split into runs where a highlight starts or ends inside it,
/// so "fireball," underlines "fireball" but not the comma.
public struct StripWord: Equatable, Identifiable, Sendable {
    /// Where a finalized word sits, so it can be selected. In-progress words have none and can't be selected.
    public struct Source: Hashable, Sendable {
        public let lineID: Int
        /// The word's position in its line, from 0.
        public let index: Int

        public init(lineID: Int, index: Int) {
            self.lineID = lineID
            self.index = index
        }
    }

    public let id: String
    public let runs: [StripRun]
    public let source: Source?

    public init(id: String, runs: [StripRun], source: Source? = nil) {
        self.id = id
        self.runs = runs
        self.source = source
    }

    public var text: String { runs.map(\.text).joined() }
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/StripWords.swift`**
Replace:
```swift
            previousAt = line.at
            let prefix = "\(line.at.timeIntervalSinceReferenceDate)/\(sameTimeCount)"
            for (index, runs) in wordRuns(in: line.segment).enumerated() {
                words.append(StripWord(id: "\(prefix)/\(index)", runs: runs))
            }
        }
        if let volatile {
```
With:
```swift
            previousAt = line.at
            let prefix = "\(line.at.timeIntervalSinceReferenceDate)/\(sameTimeCount)"
            for (index, runs) in wordRuns(in: line.segment).enumerated() {
                words.append(StripWord(id: "\(prefix)/\(index)", runs: runs, source: StripWord.Source(lineID: line.id, index: index)))
            }
        }
        if let volatile {
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/StripWords.swift`**
Replace:
```swift
    }

    static func wordRuns(in segment: ProcessedSegment) -> [[StripRun]] {
        let text = segment.text
        var result: [[StripRun]] = []
        var start: String.Index?
        var index = text.startIndex
        while index <= text.endIndex {
            let atBreak = index == text.endIndex || text[index].isWhitespace
            if atBreak, let wordStart = start {
                result.append(runs(in: wordStart..<index, of: segment))
                start = nil
            } else if !atBreak, start == nil {
                start = index
```
With:
```swift
    }

    static func wordRuns(in segment: ProcessedSegment) -> [[StripRun]] {
        wordRanges(in: segment.text).map { runs(in: $0, of: segment) }
    }

    /// The whitespace-separated words of a line, as the strip shows them.
    public static func wordRanges(in text: String) -> [Range<String.Index>] {
        var result: [Range<String.Index>] = []
        var start: String.Index?
        var index = text.startIndex
        while index <= text.endIndex {
            let atBreak = index == text.endIndex || text[index].isWhitespace
            if atBreak, let wordStart = start {
                result.append(wordStart..<index)
                start = nil
            } else if !atBreak, start == nil {
                start = index
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run with"`
Expected: 104 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Select strip words for corrections"
```

### Task 7: Save corrections through the pack manager

**Files:**
- Modify: `Sources/LiveSession/PackManager.swift`
- Modify: `Sources/AppUI/AppRootView.swift`
- Test: `Tests/LiveSessionTests/PackManagerTests.swift`

**Interfaces:**
- Consumes: Task 4's storage, Task 5's `ContentLibrary(packs:corrections:)`, and Task 6's `showCorrected`.
- Produces: `PackManager.corrections`, `addCorrection(_ phrase: String, for: TermKey, at: Date = Date())`, and `deleteCorrection(_:)`. Every reload passes the saved corrections to the library, and so does launch.

- [ ] **Step 1: Write the failing tests**

**Edit: `Packages/RulesLawyerApp/Tests/LiveSessionTests/PackManagerTests.swift`**
Replace:
```swift
        #expect(manager.search("fireball") == [Fixtures.fireball])
    }

    @Test func noticesAndPackDetailsReadNaturally() {
        let pending = PendingImport(pack: Self.homebrew(version: 2), installedVersion: 2)
        let older = PendingImport(pack: Self.homebrew(version: 1), installedVersion: 3)
```
With:
```swift
        #expect(manager.search("fireball") == [Fixtures.fireball])
    }

    @Test func aSavedCorrectionMatchesAndShowsItsTerm() {
        manager.addCorrection("Vein on", for: Fixtures.stunned, at: Fixtures.start)
        #expect(manager.corrections == [Correction(phrase: "vein on", term: Fixtures.stunned, createdAt: Fixtures.start)])
        #expect(try! database.corrections() == manager.corrections)
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.stunned])])
        #expect(session.feed.selection == .terms([Fixtures.stunned]))

        session.clearFeed()
        session.handle(.finalized("I cast vein on the rug."))
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.stunned])])
    }

    @Test func deletingACorrectionStopsItMatching() {
        manager.addCorrection("vein on", for: Fixtures.stunned)
        manager.deleteCorrection(manager.corrections[0])
        #expect(manager.corrections.isEmpty)
        session.clearFeed()
        session.handle(.finalized("I cast vein on the rug."))
        #expect(session.feed.heard.isEmpty)
    }

    @Test func aCorrectionIsInactiveWhileItsPackIsOffAndSurvivesUpdates() {
        manager.importPack(Self.data(Self.homebrew()))
        manager.addCorrection("tol the dead", for: Self.tollTheDead.termKey)
        manager.setEnabled(false, packID: "homebrew")
        #expect(!session.library.isActive(manager.corrections[0]))
        session.clearFeed()
        session.handle(.finalized("tol the dead"))
        #expect(session.feed.heard.isEmpty)

        manager.setEnabled(true, packID: "homebrew")
        manager.importPack(Self.data(Self.homebrew(version: 2)))
        #expect(session.library.isActive(manager.corrections[0]))
        session.handle(.finalized("tol the dead"))
        #expect(session.feed.heard.map(\.id) == [.terms([Self.tollTheDead.termKey])])
    }

    @Test func noticesAndPackDetailsReadNaturally() {
        let pending = PendingImport(pack: Self.homebrew(version: 2), installedVersion: 2)
        let older = PendingImport(pack: Self.homebrew(version: 1), installedVersion: 3)
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep error: | sort -u`
Expected: The build fails with "value of type 'PackManager' has no member 'addCorrection'," among others.

- [ ] **Step 3: Implement**

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/AppRootView.swift`**
Replace:
```swift
            } else {
                engine = AppleSpeechEngine.preferred(contextualStrings: SpeechHints.contextualStrings)
            }
            let library = ContentLibrary(packs: try database.enabledPacks())
            let session = SessionModel(library: library, engine: engine, preferences: preferences, chime: Chime.play)
            return LaunchedApp(session: session, packs: PackManager(database: database, session: session))
        }
```
With:
```swift
            } else {
                engine = AppleSpeechEngine.preferred(contextualStrings: SpeechHints.contextualStrings)
            }
            let library = ContentLibrary(packs: try database.enabledPacks(), corrections: try database.corrections())
            let session = SessionModel(library: library, engine: engine, preferences: preferences, chime: Chime.play)
            return LaunchedApp(session: session, packs: PackManager(database: database, session: session))
        }
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
    }
}

/// Imports and manages packs, and keeps the session's content in step with the enabled packs.
@MainActor
@Observable
public final class PackManager {
    /// Installed packs in priority order.
    public private(set) var packs: [InstalledPack] = []
    /// The message to show, if any. Set it to nil once the user has seen it.
    public var notice: PackNotice?
    /// Goes up each time the enabled content changes, so search results know to refresh.
```
With:
```swift
    }
}

/// Imports and manages packs and corrections, and keeps the session's content in step with them.
@MainActor
@Observable
public final class PackManager {
    /// Installed packs in priority order.
    public private(set) var packs: [InstalledPack] = []
    /// Saved corrections, by phrase, including inactive ones.
    public private(set) var corrections: [Correction] = []
    /// The message to show, if any. Set it to nil once the user has seen it.
    public var notice: PackNotice?
    /// Goes up each time the enabled content changes, so search results know to refresh.
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
        self.database = database
        self.session = session
        packs = (try? database.installedPacks()) ?? []
    }

    // MARK: Importing
```
With:
```swift
        self.database = database
        self.session = session
        packs = (try? database.installedPacks()) ?? []
        corrections = (try? database.corrections()) ?? []
    }

    // MARK: Importing
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
        change { try database.delete(packID: packID) }
    }

    // MARK: Searching

    /// Terms in the enabled packs matching the query, best first. Muted terms are included.
```
With:
```swift
        change { try database.delete(packID: packID) }
    }

    // MARK: Corrections

    /// Saves a correction made in the strip, rebuilds matching, and shows the term in the feed.
    public func addCorrection(_ phrase: String, for term: TermKey, at date: Date = Date()) {
        change { try database.add(Correction(phrase: phrase, term: term, createdAt: date)) }
        session.showCorrected(term)
    }

    public func deleteCorrection(_ correction: Correction) {
        change { try database.delete(correction) }
    }

    // MARK: Searching

    /// Terms in the enabled packs matching the query, best first. Muted terms are included.
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
    private func reload() {
        do {
            packs = try database.installedPacks()
            session.replaceLibrary(ContentLibrary(packs: try database.enabledPacks()))
        } catch {
            notice = .failed(error.localizedDescription)
        }
```
With:
```swift
    private func reload() {
        do {
            packs = try database.installedPacks()
            corrections = try database.corrections()
            session.replaceLibrary(ContentLibrary(packs: try database.enabledPacks(), corrections: corrections))
        } catch {
            notice = .failed(error.localizedDescription)
        }
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run with"`
Expected: 107 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Save corrections through the pack manager"
```

### Task 8: The strip selection, picker, and Settings → Corrections

**Files:**
- Modify: `Sources/AppUI/TranscriptStripView.swift`
- Create: `Sources/AppUI/CorrectionViews.swift`
- Modify: `Sources/AppUI/MainScreen.swift`
- Modify: `Sources/AppUI/SettingsView.swift`

**Interfaces:**
- Consumes: everything `SessionModel`, `PackManager`, `CorrectionCheck`, and `ContentLibrary` gained in Tasks 5–7, plus `CategoryTag`, `Theme`, and `TouchObserver`.
- Produces, for the UI test:
  - Strip words are buttons when tapping does something: highlighted words, or any finalized word while a selection is active. Other words stay static text, labeled with the word as shown ("fireball,").
  - `selectedPhrase` (the selection bar's text, in curly quotes), `treatAsButton`, and `cancelSelectionButton`.
  - In the picker: the "Search terms" search field, rows `correctionTerm.<name>`, `saveCorrectionButton` ("Save" or "Save anyway"), and `correctionBlock`.
  - In Settings: `correctionsLink`, and rows `correction.<phrase>` labeled "phrase → Name (category)".

Notes:
- **Tap and long-press:** `StripWordView` uses `onTapGesture` and `onLongPressGesture` instead of a `Button`, so a long press can start a selection on highlighted words too. A tap gesture gives a view the button trait, so words that tapping doesn't affect remove it again.
- **Handles:** each finalized word's frame is recorded in the flow's coordinate space, in a plain class so that recording doesn't redraw the strip. A handle drag picks the selected line's word nearest the finger, preferring the finger's row.
- **The picker sheet lives on `MainScreen`.** The window-wide touch observer cancels the selection on touches over the feed and reader, except while the picker is open, because the sheet sits over that area.

- [ ] **Step 1: The strip**

**File: `Packages/RulesLawyerApp/Sources/AppUI/TranscriptStripView.swift`**
```swift
import LiveSession
import RulesContent
import SwiftUI

/// The live transcript along the bottom of the main screen. It never freezes, even when the feed is held.
/// It follows the newest text until the user scrolls back, and returns when they jump back or the feed resumes.
/// Long-pressing a finalized word selects it, to save as a correction.
struct TranscriptStripView: View {
    let session: SessionModel
    /// Opens the correction picker for the selected phrase.
    let onTreatAs: (String) -> Void
    @AppStorage(SettingsKey.transcriptCollapsed) private var collapsed = false
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 24
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var following = true
    @State private var atBottom = true
    @State private var wordFrames = WordFrames()

    private nonisolated static let flowSpace = "transcriptFlow"

    var body: some View {
        VStack(spacing: 4) {
            handle
            if session.stripSelection != nil {
                selectionBar
            }
            HStack(alignment: .bottom, spacing: 12) {
                transcript
                if !following {
                    Button("Jump to latest", systemImage: "arrow.down.to.line") { jumpToLatest() }
                        .font(.caption)
                        .buttonStyle(.bordered)
                        .tint(Theme.gold)
                        .accessibilityIdentifier("jumpToLatestButton")
                }
                Text(session.engineKind.displayName)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .accessibilityIdentifier("engineLabel")
            }
        }
        .font(.body)
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
        .background(.black.opacity(0.35))
        .overlay(alignment: .top) {
            Rectangle().fill(.white.opacity(0.18)).frame(height: 1)
        }
        .onChange(of: session.feed.isFrozen) { _, frozen in
            if !frozen, session.stripSelection == nil { jumpToLatest() }
        }
        .onChange(of: session.stripSelection == nil) { _, ended in
            if ended { jumpToLatest() }
        }
    }

    private var transcript: some View {
        let words = session.stripWords
        let caretID = words.last?.isInProgress == true ? words.last?.id : nil
        let selection = session.stripSelection
        return ScrollView(.vertical) {
            TranscriptFlow(lineHeight: lineHeight) {
                ForEach(words) { word in
                    StripWordView(
                        word: word,
                        showsCaret: word.id == caretID,
                        isSelected: word.source.map { selection?.contains($0) == true } ?? false,
                        isSelecting: selection != nil,
                        onTap: { tap(word) },
                        onLongPress: { beginSelection(at: word) }
                    )
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.flowSpace)) } action: { frame in
                        if let source = word.source { wordFrames.bySource[source] = frame }
                    }
                }
                if let message = session.statusMessage {
                    Text(message)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("transcriptStatus")
                }
            }
            .coordinateSpace(.named(Self.flowSpace))
            .overlay(alignment: .topLeading) { selectionHandles }
        }
        .scrollDisabled(selection != nil)
        .frame(height: CGFloat(collapsed ? 1 : 3) * lineHeight)
        .scrollPosition($position)
        .defaultScrollAnchor(.bottom, for: .initialOffset)
        .defaultScrollAnchor(.bottom, for: .alignment)
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.visibleRect.maxY >= geometry.contentSize.height - 2
        } action: { _, isAtBottom in
            atBottom = isAtBottom
        }
        .onScrollPhaseChange { _, phase in
            switch phase {
            case .interacting:
                following = false
                session.touch()
            case .idle:
                following = atBottom
            default:
                break
            }
        }
        .onChange(of: words.last?.id) {
            if following { position.scrollTo(edge: .bottom) }
        }
        .onChange(of: words.first?.source?.lineID) { _, firstLineID in
            wordFrames.bySource = wordFrames.bySource.filter { $0.key.lineID >= firstLineID ?? .max }
        }
        .onChange(of: collapsed) {
            if following { position.scrollTo(edge: .bottom) }
        }
        .mask(fade)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("transcriptStrip")
    }

    private func jumpToLatest() {
        following = true
        position.scrollTo(edge: .bottom)
    }

    // MARK: Selection

    private func tap(_ word: StripWord) {
        if session.stripSelection != nil {
            session.tapWhileSelecting(word)
        } else if let keys = word.highlightKeys {
            session.selectHighlight(keys)
        }
    }

    private func beginSelection(at word: StripWord) {
        guard word.source != nil else { return }
        following = false
        session.beginSelection(at: word)
    }

    private var selectionBar: some View {
        HStack(spacing: 12) {
            Text("“\(session.selectedText ?? "")”")
                .font(.callout.weight(.semibold))
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityIdentifier("selectedPhrase")
            Spacer()
            Button("Treat as…") {
                if let text = session.selectedText { onTreatAs(text) }
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.gold)
            .accessibilityIdentifier("treatAsButton")
            Button("Cancel") { session.cancelSelection() }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("cancelSelectionButton")
        }
        .font(.callout)
    }

    @ViewBuilder private var selectionHandles: some View {
        if let selection = session.stripSelection,
           let first = wordFrames.bySource[StripWord.Source(lineID: selection.lineID, index: selection.words.lowerBound)],
           let last = wordFrames.bySource[StripWord.Source(lineID: selection.lineID, index: selection.words.upperBound)] {
            ZStack(alignment: .topLeading) {
                SelectionHandle()
                    .position(x: first.minX - 2, y: first.midY)
                    .gesture(handleDrag { session.moveSelectionStart(to: $0) })
                SelectionHandle()
                    .position(x: last.maxX + 2, y: last.midY)
                    .gesture(handleDrag { session.moveSelectionEnd(to: $0) })
            }
            .accessibilityHidden(true)
        }
    }

    private func handleDrag(_ move: @escaping (StripWord) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.flowSpace)).onChanged { value in
            session.touch()
            guard let source = nearestSelectedLineWord(to: value.location),
                  let word = session.stripWords.first(where: { $0.source == source }) else { return }
            move(word)
        }
    }

    /// The selected line's word nearest a point, preferring words on the point's row.
    private func nearestSelectedLineWord(to point: CGPoint) -> StripWord.Source? {
        guard let lineID = session.stripSelection?.lineID else { return nil }
        let line = wordFrames.bySource.filter { $0.key.lineID == lineID }
        let onRow = line.filter { $0.value.minY...$0.value.maxY ~= point.y }
        let candidates = onRow.isEmpty ? line : onRow
        return candidates.min { lhs, rhs in
            (distance(point, lhs.value), lhs.key.index) < (distance(point, rhs.value), rhs.key.index)
        }?.key
    }

    private func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return dx * dx + dy * dy
    }

    private var handle: some View {
        Capsule()
            .fill(.secondary.opacity(0.5))
            .frame(width: 36, height: 5)
            .padding(.top, 6)
            .frame(maxWidth: .infinity, minHeight: 20)
            .contentShape(Rectangle())
            .onTapGesture { collapsed.toggle() }
            .gesture(DragGesture(minimumDistance: 10).onEnded { value in
                if value.translation.height > 0 { collapsed = true }
                if value.translation.height < 0 { collapsed = false }
            })
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(collapsed ? "Expand live transcript" : "Collapse live transcript")
    }

    private var fade: LinearGradient {
        let top: Color = collapsed ? .black : .black.opacity(0.25)
        return LinearGradient(colors: [top, .black, .black], startPoint: .top, endPoint: .bottom)
    }
}

/// Finalized words' frames in the flow's coordinate space, for placing and dragging the selection handles.
/// A plain class, so recording a frame doesn't redraw the strip.
private final class WordFrames {
    var bySource: [StripWord.Source: CGRect] = [:]
}

/// A selection end in the strip, like the system's text selection handles.
private struct SelectionHandle: View {
    var body: some View {
        Capsule()
            .fill(Theme.gold)
            .frame(width: 3, height: 26)
            .overlay(alignment: .top) {
                Circle().fill(Theme.gold).frame(width: 10, height: 10).offset(y: -5)
            }
            .frame(width: 32, height: 40)
            .contentShape(Rectangle())
    }
}

extension StripWord {
    /// The terms a tap on this word opens, if it's highlighted.
    var highlightKeys: Set<TermKey>? {
        runs.first(where: { !$0.keys.isEmpty })?.keys
    }
}

struct StripWordView: View {
    let word: StripWord
    var showsCaret = false
    var isSelected = false
    var isSelecting = false
    let onTap: () -> Void
    let onLongPress: () -> Void

    var body: some View {
        let isButton = isSelecting ? word.source != nil : word.highlightKeys != nil
        Text(Self.attributed(word, caret: showsCaret))
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Theme.gold.opacity(0.35))
                        .padding(.horizontal, -2.5)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .onLongPressGesture(minimumDuration: 0.4, perform: onLongPress)
            .accessibilityLabel(word.text)
            .accessibilityRemoveTraits(isButton ? [] : .isButton)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityAction(.default, onTap)
            .accessibilityActions {
                if word.source != nil, !isSelecting {
                    Button("Select for a correction", action: onLongPress)
                }
            }
    }

    static func attributed(_ word: StripWord, caret: Bool) -> AttributedString {
        var text = word.runs.reduce(into: AttributedString()) { result, run in
            var piece = AttributedString(run.text)
            switch run.style {
            case .plain:
                piece.foregroundColor = .primary.opacity(0.85)
            case .card(let category):
                piece.foregroundColor = .white
                piece.font = .body.weight(.semibold)
                piece.underlineStyle = Text.LineStyle(pattern: .solid, color: Theme.color(for: category))
            case .chip:
                piece.foregroundColor = .primary.opacity(0.85)
                piece.underlineStyle = Text.LineStyle(pattern: .dash, color: .gray)
            case .wake:
                piece.foregroundColor = Theme.gold
                piece.font = .body.bold()
            case .asked:
                piece.foregroundColor = .white
                piece.underlineStyle = Text.LineStyle(pattern: .solid, color: Theme.gold)
                piece.backgroundColor = Theme.gold.opacity(0.18)
            case .volatile:
                piece.foregroundColor = .secondary
                piece.font = .body.italic()
            }
            result += piece
        }
        if caret {
            var mark = AttributedString("▍")
            mark.foregroundColor = .secondary
            text += mark
        }
        return text
    }
}
```

- [ ] **Step 2: The picker, the confirm screen, and the corrections list**

**File: `Packages/RulesLawyerApp/Sources/AppUI/CorrectionViews.swift`**
```swift
import LiveSession
import RulesContent
import SwiftUI
import TermMatcher

/// "Treat as…": picks the term a misheard phrase should find. Suggestions show until the user searches.
struct CorrectionPickerView: View {
    let session: SessionModel
    let packs: PackManager
    let phrase: String
    @State private var query = ""
    @State private var results: [TermKey] = []
    @State private var suggestions: [TermKey] = []
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let block = CorrectionCheck.phraseBlock(phrase) {
                    ContentUnavailableView {
                        Label("Can't save “\(phrase)”", systemImage: "nosign")
                    } description: {
                        Text(CorrectionCheck.message(for: block))
                    }
                } else {
                    termList
                }
            }
            .navigationTitle("Treat “\(phrase)” as…")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .navigationDestination(for: TermKey.self) { key in
                CorrectionConfirmView(
                    check: CorrectionCheck(text: phrase, term: key, library: session.library, everyday: .english),
                    library: session.library
                ) {
                    packs.addCorrection(phrase, for: key)
                    dismiss()
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .onAppear { suggestions = session.correctionSuggestions(for: phrase) }
    }

    private var termList: some View {
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        return List {
            Section(searching ? "Results" : "Suggestions") {
                ForEach(searching ? results : suggestions, id: \.self) { key in
                    if let entry = session.library.entry(for: key) {
                        NavigationLink(value: key) {
                            HStack(spacing: 8) {
                                Text(entry.name).font(.body.weight(.semibold))
                                CategoryTag(category: entry.category)
                            }
                        }
                        .accessibilityIdentifier("correctionTerm.\(entry.name)")
                    }
                }
            }
        }
        .overlay {
            if searching, results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        #if os(iOS)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search terms")
        #else
        .searchable(text: $query, prompt: "Search terms")
        #endif
        .autocorrectionDisabled()
        .onChange(of: query) { results = packs.search(query) }
    }
}

/// Shows what saving will do, with any warnings, before the user saves.
struct CorrectionConfirmView: View {
    let check: CorrectionCheck
    let library: ContentLibrary
    let onSave: () -> Void

    var body: some View {
        Form {
            Section {
                LabeledContent("Heard", value: "“\(check.phrase)”")
                LabeledContent("Treat as", value: library.label(for: check.term))
            } footer: {
                if check.canSave {
                    Text("From now on, “\(check.phrase)” in the transcript finds \(library.label(for: check.term)).")
                }
            }
            if let message = check.blockMessage(library: library) {
                Section {
                    Label(message, systemImage: "nosign")
                        .accessibilityIdentifier("correctionBlock")
                }
            }
            if !check.warnings.isEmpty {
                Section {
                    ForEach(check.warnings, id: \.self) { warning in
                        Label(check.message(for: warning, library: library), systemImage: "exclamationmark.triangle")
                            .foregroundStyle(Theme.gold)
                    }
                }
            }
            Section {
                Button(check.warnings.isEmpty ? "Save" : "Save anyway", action: onSave)
                    .disabled(!check.canSave)
                    .accessibilityIdentifier("saveCorrectionButton")
            }
        }
        .navigationTitle("Correction")
    }
}

/// Settings → Corrections: every saved correction, including inactive ones.
struct CorrectionsListView: View {
    let session: SessionModel
    let packs: PackManager
    @State private var query = ""

    var body: some View {
        List {
            ForEach(shown, id: \.self) { correction in
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(correction.phrase) → \(session.library.label(for: correction.term))")
                    if !session.library.isActive(correction) {
                        Text("Inactive (term not in any enabled pack)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("correction.\(correction.phrase)")
            }
            .onDelete { offsets in
                let shown = shown
                for offset in offsets { packs.deleteCorrection(shown[offset]) }
            }
        }
        .overlay {
            if packs.corrections.isEmpty {
                ContentUnavailableView(
                    "No corrections",
                    systemImage: "text.badge.checkmark",
                    description: Text("Long-press misheard words in the live transcript, then choose Treat as….")
                )
            } else if shown.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, prompt: "Search corrections")
        .navigationTitle("Corrections")
    }

    private var shown: [Correction] {
        let words = Normalizer.tokens(query)
        guard !words.isEmpty else { return packs.corrections }
        return packs.corrections.filter { correction in
            let text = Normalizer.tokens("\(correction.phrase) \(session.library.label(for: correction.term))").joined(separator: " ")
            return words.allSatisfy(text.contains)
        }
    }
}
```

- [ ] **Step 3: Present the picker and link the list**

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
import UIKit
#endif

struct MainScreen: View {
    let session: SessionModel
    let packs: PackManager
```
With:
```swift
import UIKit
#endif

/// The phrase the correction picker was opened for.
private struct CorrectionPhrase: Identifiable {
    let id = UUID()
    let text: String
}

struct MainScreen: View {
    let session: SessionModel
    let packs: PackManager
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
    @State private var showingSettings = false
    @State private var contentFrame = CGRect.zero
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 0) {
```
With:
```swift
    @State private var showingSettings = false
    @State private var contentFrame = CGRect.zero
    @State private var searchText = ""
    @State private var correctionPhrase: CorrectionPhrase?

    var body: some View {
        VStack(spacing: 0) {
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
            }
            .animation(.default, value: session.muteToast)
            if showLiveTranscript {
                TranscriptStripView(session: session)
            }
        }
        #if canImport(UIKit)
        .background { TouchObserver(region: contentFrame) { session.touch() } }
        #endif
        .sheet(isPresented: $showingSettings) { SettingsView(session: session, packs: packs) }
        .modifier(PackNoticePresenter(packs: packs, isActive: !showingSettings))
        .task {
            while !Task.isCancelled {
```
With:
```swift
            }
            .animation(.default, value: session.muteToast)
            if showLiveTranscript {
                TranscriptStripView(session: session) { correctionPhrase = CorrectionPhrase(text: $0) }
            }
        }
        #if canImport(UIKit)
        .background {
            TouchObserver(region: contentFrame) {
                session.touch()
                if correctionPhrase == nil { session.cancelSelection() }
            }
        }
        #endif
        .sheet(isPresented: $showingSettings) { SettingsView(session: session, packs: packs) }
        .sheet(item: $correctionPhrase, onDismiss: { session.cancelSelection() }) { phrase in
            CorrectionPickerView(session: session, packs: packs, phrase: phrase.text)
        }
        .modifier(PackNoticePresenter(packs: packs, isActive: !showingSettings))
        .task {
            while !Task.isCancelled {
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/SettingsView.swift`**
Replace:
```swift
import LiveSession
import SwiftUI

/// Settings: Listening and Content packs. The other sections arrive with the settings step.
struct SettingsView: View {
    let session: SessionModel
    let packs: PackManager
```
With:
```swift
import LiveSession
import SwiftUI

/// Settings: Listening, and Content with packs and corrections. The other sections arrive with the settings step.
struct SettingsView: View {
    let session: SessionModel
    let packs: PackManager
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/SettingsView.swift`**
Replace:
```swift
                Section("Content") {
                    NavigationLink("Content packs") { PackListView(packs: packs) }
                        .accessibilityIdentifier("contentPacksLink")
                }
            }
            .navigationTitle("Settings")
```
With:
```swift
                Section("Content") {
                    NavigationLink("Content packs") { PackListView(packs: packs) }
                        .accessibilityIdentifier("contentPacksLink")
                    NavigationLink("Corrections") { CorrectionsListView(session: session, packs: packs) }
                        .accessibilityIdentifier("correctionsLink")
                }
            }
            .navigationTitle("Settings")
```

- [ ] **Step 4: Build and run the package tests**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run with"`
Expected: 107 `LiveSession` tests and 4 `AppUI` tests still pass, with no warnings.

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/rules-lawyer-dd build 2>&1 | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)"`
Expected: "BUILD SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found."

- [ ] **Step 5: Run the strip's existing UI tests**

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -derivedDataPath /tmp/rules-lawyer-dd test -only-testing:RulesLawyerUITests/LiveStripUITests -only-testing:RulesLawyerUITests/TranscriptScrollUITests 2>&1 | grep -E "error:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)"`
Expected: 4 test cases pass, then "TEST SUCCEEDED". `LiveStripUITests` taps `app.buttons["fireball,"]`, so this proves highlighted words are still buttons.

- [ ] **Step 6: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Select and correct words in the strip"
```

### Task 9: Corrections UI test

**Files:**
- Test: `App/RulesLawyerUITests/CorrectionsUITests.swift`

**Interfaces:**
- Consumes: Task 8's identifiers, the demo line "I cast vein on the rug.", the SRD's Bane, and the launch arguments `-demo`, `-demoFast`, `-resetDemoData`, `-showLiveTranscript`, and `-transcriptStripCollapsed`.

The demo also says "advantage on the attack", so the test picks the "on" on the same row as "vein", just after it.

- [ ] **Step 1: Write the test**

**File: `App/RulesLawyerUITests/CorrectionsUITests.swift`**
```swift
import XCTest

final class CorrectionsUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testACorrectionFromTheStripFindsItsTermAndCanBeDeleted() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-resetDemoData", "-showLiveTranscript", "YES", "-transcriptStripCollapsed", "NO"]
        app.launch()

        app.buttons["listeningButton"].tap()
        let vein = app.staticTexts["vein"]
        XCTAssertTrue(vein.waitForExistence(timeout: 30))
        app.buttons["listeningButton"].tap()

        vein.press(forDuration: 1)
        XCTAssertTrue(app.buttons["treatAsButton"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["selectedPhrase"].label, "“vein”")
        let veinFrame = app.buttons["vein"].frame
        let on = app.buttons.matching(identifier: "on").allElementsBoundByIndex.first {
            abs($0.frame.midY - veinFrame.midY) < 2 && $0.frame.minX > veinFrame.maxX
        }
        XCTAssertNotNil(on)
        on?.tap()
        XCTAssertEqual(app.staticTexts["selectedPhrase"].label, "“vein on”")

        app.buttons["treatAsButton"].tap()
        let search = app.searchFields["Search terms"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("bane")
        let bane = app.buttons["correctionTerm.Bane"]
        XCTAssertTrue(bane.waitForExistence(timeout: 5))
        bane.tap()

        let save = app.buttons["saveCorrectionButton"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        XCTAssertEqual(save.label, "Save anyway")
        XCTAssertTrue(app.staticTexts["“vein on” is made of common words. Expect false alarms when it's said for other reasons."].exists)
        save.tap()

        XCTAssertTrue(app.buttons["feedRow.Bane"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["vein"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["treatAsButton"].exists)

        app.buttons["settingsButton"].tap()
        app.buttons["correctionsLink"].tap()
        let row = app.descendants(matching: .any)["correction.vein on"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertEqual(row.label, "vein on → Bane (spell)")
        row.swipeLeft()
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.staticTexts["No corrections"].waitForExistence(timeout: 5))
        app.navigationBars.buttons["Settings"].tap()
        app.buttons["Done"].tap()

        XCTAssertTrue(app.staticTexts["vein"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["vein"].exists)
    }
}
```

- [ ] **Step 2: Run all UI tests in the iPad simulator**

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -derivedDataPath /tmp/rules-lawyer-dd test 2>&1 | grep -E "error:|warning:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)"`
Expected: 11 test cases pass (1 in `CorrectionsUITests`, 2 in `LiveStripUITests`, 3 in `MainScreenUITests`, 3 in `PacksUITests`, 2 in `TranscriptScrollUITests`), then "TEST SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found." Run it a second time; it must pass again.

- [ ] **Step 3: Commit**

```bash
git add App/RulesLawyerUITests
git commit -m "Add a corrections UI test"
```

### Fixed after the final review

The whole-branch review found these after Tasks 1–9 were executed. They're separate commits on `feat/corrections`, so the blocks above don't include them.

- **Handle drags used the wrong coordinate space** (`a3db9b9`):
  - **The bug:** in `TranscriptStripView`, `.coordinateSpace(.named(flowSpace))` came before `.overlay { selectionHandles }`. The handles weren't inside the named space, so their drag locations fell back to screen coordinates.
  - **When it showed:** only when the selected line wraps onto two or more rows. The handle then picked a word on the wrong row.
  - **The fix:** `.coordinateSpace` now comes after the overlay.
  - **The test:** a new UI test drags the end handle from "vein" onto "on". It passes with or without the fix, because demo lines don't wrap in the simulator, so Task 10 checks a wrapped line by hand.
- **The UI tests wait for the next demo line** before pausing (`a3db9b9`). Otherwise "vein" could still be in progress, and pausing clears in-progress words.
- **A failed save no longer shows the term** (`1c47476`, `8483687`). `PackManager.change` returns whether the operation succeeded, and `addCorrection` reveals the term only after a successful save. The test uses a trigger to make the insert fail. It needs GRDB as a test-only dependency of `LiveSessionTests`, with the same pin as `PackStore`.
- **`ContentLibrary` requires `corrections:`** (`969033c`). Without the default, a new library rebuild can't silently drop corrections. My Entries will add rebuild sites.

**After these fixes:** `RulesLawyerApp` has 108 `LiveSession` and 4 `AppUI` tests, and 12 UI tests pass twice in a row. The other packages are unchanged. The iOS build has only the allowed AppIntents warning.

### Task 10: Check on the iPad (owner, by hand)

An agent can't do this task. Agents executing this plan stop after Task 9 and report.

> **Superseded in part** by the [follow-ups plan](2026-12-11-corrections-follow-ups.md): "vein on" no longer warns, so the button reads **Save**, and a selection can span lines. Do that plan's Task 3 instead of the "Treat as…" step below.

Build and run the `RulesLawyer` scheme on the iPad from Xcode, open the live transcript to three lines, and start listening.

- [ ] **Selecting:** say "I cast vein on the goblin" and pause. Long-press "vein". It's highlighted, with a handle at each end, the bar shows "“vein”", and the feed is held.
- [ ] **Extending:** drag the right handle onto "on". The bar shows "“vein on”". Drag it back, then tap "on" instead; same result. The handles can't cross.
- [ ] **Dragging on a wrapped line:** say a sentence long enough to wrap onto a second row of the strip, or turn the iPad to portrait. Select a word on the second row, then drag the left handle up onto a word on the first row. The selection follows your finger to that word.
- [ ] **Treat as…:** the suggestions list terms heard recently. Search "bane", pick Bane, read the warning that "vein on" is made of common words, and tap **Save anyway**. Bane opens in the reader, and "vein on" is highlighted in the strip.
- [ ] **It matches now:** say "I cast vein on the orc." Bane is heard again. Say "Rules lawyer, vein on." Bane appears marked Asked.
- [ ] **Blocked:** select "Rules lawyer" in a command line and tap **Treat as…**. The picker explains why it can't be saved.
- [ ] **Cancelling:** select a word, then tap the reader. The selection ends, and the strip returns to the newest line. Do it again with **Cancel**.
- [ ] **Highlighted words:** tap a highlighted word; it opens in the reader. Long-press one; it's selected instead.
- [ ] **Settings → Corrections:** "vein on → Bane (spell)" is listed. Turn off the SRD pack in Content packs; the row says it's inactive. Turn the SRD back on, then swipe to delete the row.
- [ ] Note any phrase where the warnings felt wrong, too noisy or too quiet. That's input for tuning the word list.

## Deferred to later steps

| Item | Step |
|---|---|
| The Attributions & licenses screen, crediting wordfreq | 6 |
| **New term…** on the strip, My Entries, pack browsing, and export | 7 |
| Fill with Claude | 8 |
| Adding corrections by hand in Settings, and exporting them | Not planned |
