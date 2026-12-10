# Listening Responsiveness Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make listening feel immediate, and let the table look back at what was said:
- **Terms appear while people are still talking.** Today a term reaches the feed only when the transcriber finalizes text. Apple Dictation (the engine on the owner's iPad) finalizes only after a pause or about every 60 seconds, so in nonstop table talk a card can arrive half a minute late. Now words of the in-progress text are matched once they've stopped changing for 1 second. On the combat test script, streamed through Dictation in real time, this caught 47 of 50 mentions, a median of about 29 seconds sooner, with no wrong terms.
- **Apple Speech finalizes sooner** with its `fastResults` option.
- **The strip keeps the last 3 minutes and scrolls.** Lines no longer vanish on a timer; they stay until newer speech pushes them out. The strip stays 1 or 3 lines tall. Scrolling back stops it following and holds the feed. "Jump to latest", or the feed resuming, brings it back.

**Architecture:**
- **`TermMatcher`** (in `Packages/RulesLawyerCore`) gains:
  - `SettledText`, which tracks how much of the in-progress text has stopped changing.
  - `PhraseIndex.couldExtend`, which says whether the words at the end could still become a longer term.
  - `DetectionEngine.preview(_:settledTokens:)`, which matches the settled words without changing the engine's state.
- **`Feed`:** `TranscriptBuffer` keeps lines within 3 minutes of its newest line, and its in-progress line becomes a `ProcessedSegment` that can carry the preview's highlights. `prune(now:)` goes away.
- **`LiveSession`:** `SessionModel` previews in-progress text on every update and on its once-a-second tick. It applies new detections early and skips them when the finalized text confirms them. `StripWords` draws in-progress highlights.
- **`Listening`:** `AppleSpeechEngine` adds `fastResults`. Dictation's settings don't change.
- **`AppUI`:** the strip becomes a scroll view. `BottomAnchoredFlow` is renamed `TranscriptFlow` and lays rows out top to bottom.
- **No Xcode project file changes.** The new UI test file joins its target through the synchronized folder.

**Tech Stack:** Swift 6.4 (Xcode 27.2), SwiftUI (`ScrollPosition`, `onScrollGeometryChange`, `onScrollPhaseChange`, `defaultScrollAnchor`), Speech, Observation, Swift Testing, XCTest UI tests.

**Depends on:** the [pack storage and search plan](2026-12-09-pack-storage-and-search.md), merged to `main`. This plan modifies files from the [core logic plan](2026-12-08-core-logic.md) (`PhraseIndex`, `DetectionEngine`, `TranscriptBuffer`) and the [listening and live strip plan](2026-12-09-listening-and-strip.md) (`AppleSpeechEngine`, `SessionModel`, `StripWords`, the strip views, and `LiveStripUITests`).

**Verified:**
- Every block in this plan was applied to a fresh copy of `main`, then built and tested task by task with Xcode 27.2. The intermediate test counts are the ones listed below.
- Final results: `RulesLawyerCore` has 68 `TermMatcher`, 21 `RulesContent`, and 46 `Feed` tests; `Listening` has 18; `RulesLawyerApp` has 81 `LiveSession` and 4 `AppUI` tests. All pass. 20 repeated runs of each package were all clean. The iOS build has no warnings.
- All 10 UI tests pass on the iPad Pro 13-inch (M5) simulator (iOS 27.2), twice in a row.
- Early highlights on in-progress text, following, scrolling back, "Jump to latest", the collapsed strip, and portrait were checked by eye in the simulator.
- Not verifiable in the simulator: real speech through Dictation or Apple Speech. Task 8 covers that by hand.
- Last verified 2026-12-10.

**Spec:** [`docs/superpowers/specs/2026-12-10-listening-responsiveness-design.md`](../specs/2026-12-10-listening-responsiveness-design.md), all of it. Build order step 4b in [`docs/superpowers/specs/2026-12-09-live-transcript-design.md`](../specs/2026-12-09-live-transcript-design.md#build-order-and-game-day-line).

## Global Constraints

- **Privacy:** the transcript lives only in memory, about the last 3 minutes, and is cleared when the app quits. Never write transcript text or audio to disk, the database, logs, or anywhere else.
- **Settled words:** a word of the in-progress text is settled once it and every word before it have kept the same normalized text for 1 second. Changes in case or punctuation don't count. A changed word restarts it and everything after it.
- **What runs early:**
  - Ambient matches (`heard`) and resolved voice commands (`asked`) from the settled words.
  - Until the whole in-progress text is settled, an ambient match waits while the words at the end could still grow into a longer term ("shield" before "of faith"), and a voice command waits for a settled word after the name ("light" before "spell").
  - "Couldn't find" (`notFound`) and follow-up requests after a bare "Rules lawyer" wait for the finalized text.
  - A preview never changes the detection engine's state.
- **Never twice:**
  - Each early detection is applied once and remembered for 90 seconds.
  - Finalized text that contains a remembered detection uses up that entry instead of applying it again.
  - An early term that the finalized text drops stays in the feed.
  - The wake chime plays once per voice command.
- **The strip:**
  - It stays 1 or 3 lines tall, and the handle works as before.
  - It follows the newest text while scrolled to the bottom.
  - Scrolling counts as a touch, so it holds the feed. Once the user scrolls away from the bottom, "Jump to latest" appears.
  - It returns to the newest text on "Jump to latest", when the user scrolls back to the bottom, or when the feed resumes.
- **Apple Speech** adds `fastResults` to its reporting options. Don't change Dictation's options or presets.
- **Out of scope:** corrections (step 5), Settings changes (step 6), and changing the 1-second settle delay or the 3-minute window from Settings.
- **This plan modifies `Packages/RulesLawyerCore` and `Packages/Listening`.** Don't modify `Packages/PackStore`, `content/`, or the Xcode project file. If something there seems wrong, stop and report.
- **File blocks** give a file's complete contents. **Edit blocks** replace the text under "Replace", which appears exactly once in the file, with the text under "With". If the text isn't found exactly once, stop and report.
- Commit messages: imperative mood, subject under 50 characters, no trailers.
- **Swift Testing gotcha:** `#require` and `#expect` can't wrap a call to a `mutating` method. Store the result in a `let` first.

## File Structure

| Path | Responsibility |
|---|---|
| `Packages/RulesLawyerCore/Sources/TermMatcher/SettledText.swift` | How much of the in-progress text has settled |
| `Packages/RulesLawyerCore/Sources/TermMatcher/PhraseIndex.swift` | Adds `couldExtend` |
| `Packages/RulesLawyerCore/Sources/TermMatcher/DetectionEngine.swift` | Adds `preview` |
| `Packages/RulesLawyerCore/Sources/Feed/TranscriptBuffer.swift` | The 3-minute window and the in-progress preview |
| `Packages/Listening/Sources/Listening/AppleSpeechEngine.swift` | Adds `fastResults` |
| `Sources/LiveSession/SessionModel.swift` | Early detection and the remembered detections |
| `Sources/LiveSession/StripWords.swift` | In-progress highlights |
| `Sources/AppUI/TranscriptFlow.swift` | Renamed from `BottomAnchoredFlow.swift`; rows top to bottom |
| `Sources/AppUI/TranscriptStripView.swift` | The scrolling strip and "Jump to latest" |
| `App/RulesLawyerUITests/TranscriptScrollUITests.swift` | Scrolling back and returning |

`Sources/…` and `Tests/…` paths without a package are relative to `Packages/RulesLawyerApp/`. Commands run from the repository root.

---

### Task 1: Settled words

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/TermMatcher/SettledText.swift`
- Test: `Packages/RulesLawyerCore/Tests/TermMatcherTests/SettledTextTests.swift`

**Interfaces:**
- Consumes: `Normalizer.tokens(_:)` from `RulesContent`.
- Produces: `public struct SettledText: Sendable`, with `init(delay: TimeInterval = 1)`, `update(_ text: String, at: Date)`, `clear()`, and `settledCount(at: Date) -> Int`.

- [ ] **Step 1: Confirm the starting point**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep "Test run"`
Expected: three passing runs, with 50, 21, and 45 tests. If `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift` is missing, stop: the pack storage plan must be merged first. If `SettledText.swift` already exists, stop and report.

- [ ] **Step 2: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/TermMatcherTests/SettledTextTests.swift`**
```swift
import Foundation
import Testing
@testable import TermMatcher

@Suite struct SettledTextTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 0)
    func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    @Test func wordsSettleAfterOneSecond() {
        var text = SettledText()
        text.update("I cast fireball", at: at(0))
        #expect(text.settledCount(at: at(0.9)) == 0)
        #expect(text.settledCount(at: at(1)) == 3)
    }

    @Test func newWordsSettleOnTheirOwnClock() {
        var text = SettledText()
        text.update("I cast", at: at(0))
        text.update("I cast fireball at", at: at(0.6))
        #expect(text.settledCount(at: at(1)) == 2)
        #expect(text.settledCount(at: at(1.6)) == 4)
    }

    @Test func aChangedWordRestartsItAndEverythingAfterIt() {
        var text = SettledText()
        text.update("I cast fire ball at them", at: at(0))
        text.update("I cast fireball at them", at: at(0.5))
        #expect(text.settledCount(at: at(1.2)) == 2)
        #expect(text.settledCount(at: at(1.5)) == 5)
    }

    @Test func caseAndPunctuationChangesKeepTheWordsSettled() {
        var text = SettledText()
        text.update("rules lawyer what does dash", at: at(0))
        text.update("Rules lawyer, what does Dash do?", at: at(0.8))
        #expect(text.settledCount(at: at(1)) == 5)
    }

    @Test func aDifferentStartBeginsUnsettled() {
        var text = SettledText()
        text.update("fireball and stunned", at: at(0))
        text.update("stunned now", at: at(2))
        #expect(text.settledCount(at: at(2.5)) == 0)
        #expect(text.settledCount(at: at(3)) == 2)
    }

    @Test func clearForgetsTheText() {
        var text = SettledText()
        text.update("I cast fireball", at: at(0))
        text.clear()
        #expect(text.settledCount(at: at(5)) == 0)
    }

    @Test func theDelayIsAdjustable() {
        var text = SettledText(delay: 0.5)
        text.update("fireball", at: at(0))
        #expect(text.settledCount(at: at(0.5)) == 1)
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore`
Expected: the build fails with "cannot find 'SettledText' in scope."

- [ ] **Step 4: Implement**

Each token remembers when it took its current value. An update keeps the ages of the tokens it shares with the previous text, from the start, and gives the rest the current time. The settled count is the run of old-enough tokens from the start, so it never skips an unsettled word.

**File: `Packages/RulesLawyerCore/Sources/TermMatcher/SettledText.swift`**
```swift
import Foundation
import RulesContent

/// Tracks how much of the in-progress (volatile) text has stopped changing.
/// A token is settled once it, and every token before it, has kept the same normalized text for `delay` seconds.
public struct SettledText: Sendable {
    public let delay: TimeInterval
    private var tokens: [String] = []
    /// When each token took its current value.
    private var since: [Date] = []

    public init(delay: TimeInterval = 1) {
        self.delay = delay
    }

    /// Records the latest in-progress text. Tokens that match the previous text's keep their age.
    public mutating func update(_ text: String, at now: Date) {
        let newTokens = Normalizer.tokens(text)
        let kept = zip(tokens, newTokens).prefix { $0.0 == $0.1 }.count
        since = Array(since.prefix(kept)) + Array(repeating: now, count: newTokens.count - kept)
        tokens = newTokens
    }

    /// Forgets the in-progress text, for example once it's finalized.
    public mutating func clear() {
        tokens = []
        since = []
    }

    /// How many leading tokens have been unchanged for at least `delay` seconds.
    public func settledCount(at now: Date) -> Int {
        since.prefix { now.timeIntervalSince($0) >= delay }.count
    }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep -E "warning:|Test run"`
Expected: 57, 21, and 45 tests pass, with no warnings.

- [ ] **Step 6: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Track settled in-progress words"
```

### Task 2: Previewing in-progress text

**Files:**
- Modify: `Packages/RulesLawyerCore/Sources/TermMatcher/PhraseIndex.swift`
- Modify: `Packages/RulesLawyerCore/Sources/TermMatcher/DetectionEngine.swift`
- Test: `Packages/RulesLawyerCore/Tests/TermMatcherTests/DetectionPreviewTests.swift`

**Interfaces:**
- Consumes: `Fixtures.term` and `Fixtures.fireball` from the existing `TermMatcherTests`.
- Produces:
  - `PhraseIndex.couldExtend(_ range: Range<Int>, in tokens: [String]) -> Bool`.
  - `DetectionEngine.preview(_ text: String, settledTokens: Int) -> ProcessedSegment`. It's not `mutating`. The text counts as fully settled when `settledTokens` reaches its token count.
  - `process(_:at:)` behaves exactly as before.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/TermMatcherTests/DetectionPreviewTests.swift`**
```swift
import Foundation
import Testing
import RulesContent
@testable import TermMatcher

@Suite struct DetectionPreviewTests {
    static let shield = TermKey(category: .spell, name: "Shield")
    static let shieldOfFaith = TermKey(category: .spell, name: "Shield of Faith")

    static let index = PhraseIndex(terms: [
        Fixtures.term("Fireball", .spell, .card),
        Fixtures.term("Stunned", .condition, .card),
        Fixtures.term("Light", .spell, .chip),
        Fixtures.term("Light", .weaponProperty, .chip),
        Fixtures.term("Shield", .spell, .chip),
        Fixtures.term("Shield of Faith", .spell, .card),
    ])

    func engine(muted: Set<TermKey> = []) -> DetectionEngine {
        DetectionEngine(index: Self.index, muted: muted)
    }

    func preview(_ text: String, settled: Int, muted: Set<TermKey> = []) -> [Detection] {
        engine(muted: muted).preview(text, settledTokens: settled).detections
    }

    @Test func onlySettledWordsAreMatched() {
        #expect(preview("I cast fireball at them", settled: 2) == [])
        #expect(preview("I cast fireball at them", settled: 3) == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func aMatchWaitsWhileALongerTermCouldStillForm() {
        #expect(preview("I cast shield of faith", settled: 3) == [])
        #expect(preview("I cast shield of faith", settled: 4) == [])
        #expect(preview("I cast shield of faith", settled: 5) == [.heard(keys: [Self.shieldOfFaith], displaySize: .card)])
        #expect(preview("I cast shield and run", settled: 4) == [.heard(keys: [Self.shield], displaySize: .chip)])
    }

    @Test func fullySettledTextMatchesEverything() {
        #expect(preview("I cast shield", settled: 3) == [.heard(keys: [Self.shield], displaySize: .chip)])
    }

    @Test func aVoiceCommandWaitsForAWordAfterTheName() {
        let text = "Rules lawyer, look up the light spell and"
        #expect(preview(text, settled: 6) == [])
        #expect(preview(text, settled: 7) == [.asked(keys: [Fixtures.lightSpell])])
    }

    @Test func aFinishedVoiceCommandResolves() {
        #expect(preview("Rules lawyer, what does stunned do?", settled: 6) == [.asked(keys: [Fixtures.stunned])])
        #expect(preview("Rules lawyer, stunned", settled: 3) == [.asked(keys: [Fixtures.stunned])])
    }

    @Test func couldNotFindWaitsForFinalizedText() {
        #expect(preview("Rules lawyer, look up toll the dead", settled: 8) == [])
    }

    @Test func mutedTermsStaySilent() {
        #expect(preview("I cast fireball", settled: 3, muted: [Fixtures.fireball]) == [])
    }

    @Test func highlightsCoverOnlyWhatMatched() {
        let segment = engine().preview("Rules lawyer, what does stunned do? Fireball", settledTokens: 6)
        #expect(segment.highlights.map { "\($0.kind):\(segment.text[$0.range])" } == ["wake:Rules lawyer", "asked:stunned"])
    }

    @Test func previewLeavesTheFollowUpStateAlone() {
        var engine = engine()
        _ = engine.preview("Rules lawyer.", settledTokens: 2)
        #expect(engine.process("Fireball.", at: Date()).detections == [.heard(keys: [Fixtures.fireball], displaySize: .card)])
    }

    @Test func aFollowUpRequestWaitsForFinalizedText() {
        var engine = engine()
        _ = engine.process("Rules lawyer.", at: Date())
        #expect(engine.preview("Fireball", settledTokens: 1).detections == [])
    }

    @Test func couldExtendLooksForLongerPhrases() {
        let tokens = Normalizer.tokens("I cast shield of")
        #expect(Self.index.couldExtend(2..<3, in: Array(tokens.prefix(3))))
        #expect(Self.index.couldExtend(2..<3, in: tokens))
        #expect(Self.index.couldExtend(2..<3, in: Normalizer.tokens("I cast shield and")) == false)
        #expect(Self.index.couldExtend(2..<3, in: Normalizer.tokens("I cast fireball")) == false)
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore`
Expected: the build fails with "value of type 'DetectionEngine' has no member 'preview'."

- [ ] **Step 3: Implement**

`couldExtend` looks at the words from the match's start, or from a few words earlier, through the end of the settled words. If any of those runs is the start of a longer exact phrase, more words could still turn it into that phrase. It only looks back as far as the longest phrase allows. `preview` reuses `ambient` with a filter, and the request lookup that `resolve` used moves into `requestMatch` so both can share it.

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
    private let fuzzyPhrases: [IndexedPhrase]
    private let longestPhrase: Int
    /// Every proper start of an exact phrase: "shield" and "shield of" for "shield of faith".
    private let phraseStarts: Set<String>

    private struct IndexedPhrase: Sendable {
        let tokens: [String]
        let keys: Set<TermKey>
    }

    public init(terms: [MatchableTerm]) {
        var byKey: [TermKey: MatchableTerm] = [:]
        var byPhrase: [String: Set<TermKey>] = [:]
        var fuzzyByPhrase: [String: Set<TermKey>] = [:]
        for term in terms {
            if byKey[term.key] == nil { byKey[term.key] = term }
            for phrase in term.phrases { byPhrase[phrase, default: []].insert(term.key) }
            for phrase in term.fuzzyPhrases { fuzzyByPhrase[phrase, default: []].insert(term.key) }
        }
        self.terms = byKey
        self.keysByPhrase = byPhrase
        self.fuzzyPhrases = fuzzyByPhrase.keys.sorted().map { IndexedPhrase(tokens: $0.split(separator: " ").map(String.init), keys: fuzzyByPhrase[$0] ?? []) }
        self.longestPhrase = byPhrase.keys.map { $0.split(separator: " ").count }.max() ?? 0
        var starts: Set<String> = []
        for phrase in byPhrase.keys {
            let words = phrase.split(separator: " ")
            for length in 1..<max(words.count, 1) {
                starts.insert(words[..<length].joined(separator: " "))
            }
        }
        self.phraseStarts = starts
    }

    /// Whether more words could still turn a match into a longer phrase: some phrase starts with the tokens
    /// from `range`, or from a little before it, through the end of `tokens`. "shield" at the end of the
    /// tokens could become "shield of faith".
    public func couldExtend(_ range: Range<Int>, in tokens: [String]) -> Bool {
        let earliest = max(0, tokens.count - longestPhrase + 1)
        guard earliest <= range.lowerBound, range.lowerBound < tokens.count else { return false }
        return (earliest...range.lowerBound).contains { phraseStarts.contains(tokens[$0...].joined(separator: " ")) }
    }

    public func matches(in tokens: [String], fuzzy scope: FuzzyScope) -> [PhraseMatch] {
        var candidates: [PhraseMatch] = []
        for start in tokens.indices {
            let longest = min(longestPhrase, tokens.count - start)
            for length in stride(from: longest, through: 1, by: -1) {
                if let keys = keysByPhrase[tokens[start..<(start + length)].joined(separator: " ")] {
                    candidates.append(PhraseMatch(keys: keys, tokenRange: start..<(start + length), isFuzzy: false))
                }
            }
        }
        if scope != .none {
            for phrase in fuzzyPhrases where phrase.tokens.count <= tokens.count {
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
                let request = parser.parseRequest(words)
                if !request.isEmpty {
                    resolve(request, startingAt: 0, into: &output)
                    return output.segment(segment)
                }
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

    /// Matches the settled start of in-progress text, without changing the engine's state.
    ///
    /// Only the first `settledTokens` tokens are matched. Until every token is settled, a match waits while more
    /// words could still make it a longer term ("shield" before "of faith"), and a voice command waits for a word
    /// after the requested name, which may be a category word ("light" before "spell"). "Couldn't find" and
    /// follow-up requests after a bare wake phrase wait for the finalized text.
    public func preview(_ text: String, settledTokens: Int) -> ProcessedSegment {
        let tokens = Normalizer.tokenize(text)
        let count = min(max(settledTokens, 0), tokens.count)
        var output = Output(tokens: tokens)
        guard count > 0, awaitingRequestSince == nil else { return output.segment(text) }
        let words = tokens[..<count].map(\.text)
        let isComplete = count == tokens.count
        let ready: (Range<Int>) -> Bool = { range in isComplete || !index.couldExtend(range, in: words) }

        guard commandsEnabled, let wake = parser.findWake(in: words) else {
            ambient(words, into: &output, where: ready)
            return output.segment(text)
        }
        ambient(Array(words[..<wake.lowerBound]), into: &output, where: ready)
        let request = parser.parseRequest(Array(words[wake.upperBound...]))
        if !request.isEmpty, let match = requestMatch(request) {
            let range = match.range.shifted(by: wake.upperBound)
            if isComplete || (range.upperBound < count && ready(range)) {
                output.highlight(wake, .wake, [])
                output.detections.append(.asked(keys: match.keys))
                output.highlight(range, .asked, match.keys)
            }
        }
        return output.segment(text)
    }

    private func ambient(_ words: [String], into output: inout Output, where accept: (Range<Int>) -> Bool = { _ in true }) {
        for match in index.matches(in: words, fuzzy: .cardsOnly) where accept(match.tokenRange) {
            let keys = match.keys.subtracting(muted)
            guard !keys.isEmpty else { continue }
            let size: DisplaySize = keys.contains { index.terms[$0]?.displaySize == .card } ? .card : .chip
            output.detections.append(.heard(keys: keys, displaySize: size))
            output.highlight(match.tokenRange, size == .card ? .card : .chip, keys)
        }
    }

    private func resolve(_ request: CommandRequest, startingAt start: Int, into output: inout Output) {
        if let match = requestMatch(request) {
            output.detections.append(.asked(keys: match.keys))
            output.highlight(match.range.shifted(by: start), .asked, match.keys)
        } else {
            output.detections.append(.notFound(query: request.fullTokens.joined(separator: " ")))
        }
    }

    /// The requested term and its range within the request's words, if anything matches.
    private func requestMatch(_ request: CommandRequest) -> (range: Range<Int>, keys: Set<TermKey>)? {
        if let best = bestMatch(request.tokens, category: request.category) {
            return (best.range.shifted(by: request.offset), best.keys)
        }
        if request.category != nil, let best = bestMatch(request.fullTokens, category: nil) {
            return (best.range.shifted(by: request.fullOffset), best.keys)
        }
        return nil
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

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep -E "warning:|Test run"`
Expected: 68, 21, and 45 tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Preview settled in-progress text"
```

### Task 3: Keep three minutes of transcript

**Files:**
- Modify: `Packages/RulesLawyerCore/Sources/Feed/TranscriptBuffer.swift`
- Test: `Packages/RulesLawyerCore/Tests/FeedTests/TranscriptBufferTests.swift`
- Modify: `Packages/RulesLawyerApp/Sources/LiveSession/StripWords.swift`
- Modify: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift` (stops pruning)
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/StripWordsTests.swift`, `Packages/RulesLawyerApp/Tests/LiveSessionTests/SessionModelTests.swift`

**Interfaces:**
- Consumes: Task 2's `preview`, which the strip word tests use to make in-progress segments.
- Produces:
  - `TranscriptBuffer.init(window: TimeInterval = 180)`. `append(_:at:)` drops lines more than `window` seconds older than the line it adds. `prune(now:)` is removed.
  - `TranscriptBuffer.volatile` is now a `ProcessedSegment?`. `setVolatile(_ text: String?)` sets it without highlights, and blank text clears it.
  - `TranscriptBuffer.showPreview(_ preview: ProcessedSegment)` puts a preview's highlights on the in-progress line, but only if the preview is for the same text.
  - `StripWords.build(lines:volatile: ProcessedSegment?)` and `StripWord.isInProgress`.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/FeedTests/TranscriptBufferTests.swift`**
```swift
import Foundation
import RulesContent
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
        #expect(buffer.volatile?.text == "everybody in that room make a")
        #expect(buffer.volatile?.highlights == [])

        buffer.append(segment("Everybody in that room, make a dex save."), at: at(1))
        #expect(buffer.volatile == nil)

        buffer.setVolatile("  ")
        #expect(buffer.volatile == nil)
    }

    @Test func keepsThreeMinutesBeforeTheNewestLine() {
        var buffer = TranscriptBuffer()
        buffer.append(segment("one"), at: at(0))
        buffer.append(segment("two"), at: at(100))
        buffer.append(segment("three"), at: at(180))
        #expect(buffer.lines.map(\.segment.text) == ["one", "two", "three"])

        buffer.append(segment("four"), at: at(181))
        #expect(buffer.lines.map(\.segment.text) == ["two", "three", "four"])
    }

    @Test func windowIsAdjustable() {
        var buffer = TranscriptBuffer(window: 10)
        buffer.append(segment("old"), at: at(0))
        buffer.append(segment("new"), at: at(11))
        #expect(buffer.lines.map(\.segment.text) == ["new"])
    }

    @Test func previewHighlightsApplyOnlyToTheSameText() {
        let key = TermKey(category: .spell, name: "Fireball")
        var buffer = TranscriptBuffer()
        buffer.setVolatile("I cast fireball at")
        let text = "I cast fireball at"
        let highlight = Highlight(range: text.range(of: "fireball")!, kind: .card, keys: [key])
        let preview = ProcessedSegment(text: text, detections: [.heard(keys: [key], displaySize: .card)], highlights: [highlight])

        buffer.showPreview(preview)
        #expect(buffer.volatile == preview)

        buffer.setVolatile("I cast fireball at the")
        buffer.showPreview(preview)
        #expect(buffer.volatile?.highlights == [])
    }
}
```

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/StripWordsTests.swift`**
```swift
import Feed
import Foundation
import RulesContent
import TermMatcher
import Testing
@testable import LiveSession

@Suite struct StripWordsTests {
    func line(_ text: String, at: Date = Fixtures.start) -> TranscriptBuffer.Line {
        var engine = DetectionEngine(index: Fixtures.library.index)
        var buffer = TranscriptBuffer()
        buffer.append(engine.process(text, at: at), at: at)
        return buffer.lines[0]
    }

    @Test func highlightsSplitOffPunctuation() {
        let words = StripWords.build(lines: [line("Then I cast fireball, an Eldridge blast.")], volatile: nil)
        #expect(words.map(\.text) == ["Then", "I", "cast", "fireball,", "an", "Eldridge", "blast."])
        #expect(words[0].runs == [StripRun("Then")])
        #expect(words[3].runs == [StripRun("fireball", .card(.spell), keys: [Fixtures.fireball]), StripRun(",")])
        #expect(words[5].runs == [StripRun("Eldridge", .card(.spell), keys: [Fixtures.eldritchBlast])])
        #expect(words[6].runs == [StripRun("blast", .card(.spell), keys: [Fixtures.eldritchBlast]), StripRun(".")])
    }

    @Test func wakePhraseAndAskedTermHaveTheirOwnStyles() {
        let words = StripWords.build(lines: [line("Rules, lawyer, look up the light spell.")], volatile: nil)
        #expect(words.map(\.runs) == [
            [StripRun("Rules,", .wake)],
            [StripRun("lawyer", .wake), StripRun(",")],
            [StripRun("look")],
            [StripRun("up")],
            [StripRun("the")],
            [StripRun("light", .asked, keys: [Fixtures.lightSpell])],
            [StripRun("spell.")],
        ])
    }

    @Test func chipMatchesUseTheChipStyle() {
        let words = StripWords.build(lines: [line("I need some light here")], volatile: nil)
        #expect(words[3].runs == [StripRun("light", .chip, keys: [Fixtures.lightSpell])])
    }

    @Test func unmatchedTextIsPlain() {
        let words = StripWords.build(lines: [line("I cast vein on the rug.")], volatile: nil)
        #expect(words.allSatisfy { $0.runs.count == 1 && $0.runs[0].style == .plain })
    }

    func inProgress(_ text: String, settled: Int = 0) -> ProcessedSegment {
        DetectionEngine(index: Fixtures.library.index).preview(text, settledTokens: settled)
    }

    @Test func volatileTextComesLastAndIsDimmed() {
        let words = StripWords.build(lines: [line("Fireball!")], volatile: inProgress("and then  the"))
        #expect(words.map(\.text) == ["Fireball!", "and", "then", "the"])
        #expect(words.dropFirst().allSatisfy { $0.runs == [StripRun($0.text, .volatile)] })
        #expect(words.dropFirst().map(\.id) == ["volatile/0", "volatile/1", "volatile/2"])
        #expect(words.map(\.isInProgress) == [false, true, true, true])
    }

    @Test func matchedInProgressWordsAreHighlighted() {
        let words = StripWords.build(lines: [], volatile: inProgress("I cast fireball, and", settled: 4))
        #expect(words.map(\.runs) == [
            [StripRun("I", .volatile)],
            [StripRun("cast", .volatile)],
            [StripRun("fireball", .card(.spell), keys: [Fixtures.fireball]), StripRun(",", .volatile)],
            [StripRun("and", .volatile)],
        ])
    }

    @Test func idsAreUniqueEvenForLinesWithTheSameTime() {
        let words = StripWords.build(lines: [line("one two"), line("one two"), line("three", at: Fixtures.start + 1)], volatile: inProgress("four"))
        #expect(Set(words.map(\.id)).count == words.count)
    }
}
```

The session test that checked pruning now checks that lines survive silence:

**Edit: `Packages/RulesLawyerApp/Tests/LiveSessionTests/SessionModelTests.swift`**
Replace:
```swift
    @Test func tickResumesTheFeedAndPrunesTheStrip() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.touch()
        #expect(session.feed.isFrozen)

        clock.advance(20)
        session.tick()
        #expect(session.feed.isFrozen == false)
        #expect(session.transcript.lines.count == 1)

        clock.advance(41)
        session.tick()
        #expect(session.transcript.lines.isEmpty)
    }
```
With:
```swift
    @Test func tickResumesTheFeedAndKeepsTheStripThroughSilence() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.touch()
        #expect(session.feed.isFrozen)

        clock.advance(20)
        session.tick()
        #expect(session.feed.isFrozen == false)

        clock.advance(600)
        session.tick()
        #expect(session.transcript.lines.map(\.segment.text) == ["Fireball"])
    }
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerCore`
Expected: the build fails with "value of type 'TranscriptBuffer' has no member 'showPreview'."

- [ ] **Step 3: Implement the buffer**

**File: `Packages/RulesLawyerCore/Sources/Feed/TranscriptBuffer.swift`**
```swift
import Foundation
import TermMatcher

/// What the live transcript strip shows: recent finalized lines, then the in-progress line.
/// It lives in memory only and is never saved.
public struct TranscriptBuffer: Sendable {
    public struct Line: Equatable, Sendable {
        public let segment: ProcessedSegment
        public let at: Date
    }

    /// Seconds of speech to keep, counted back from the newest line, so nothing disappears during silence.
    public var window: TimeInterval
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
            volatile = nil
            return
        }
        volatile = ProcessedSegment(text: text, detections: [], highlights: [])
    }

    /// Shows a preview's highlights on the in-progress text. Ignored if that text has changed since.
    public mutating func showPreview(_ preview: ProcessedSegment) {
        guard preview.text == volatile?.text, preview != volatile else { return }
        volatile = preview
    }
}
```

- [ ] **Step 4: Update the strip words and the session**

In-progress words keep the same `volatile/<index>` IDs. Plain runs are dimmed, and highlighted runs keep their highlight style.

**File: `Packages/RulesLawyerApp/Sources/LiveSession/StripWords.swift`**
```swift
import Feed
import Foundation
import RulesContent
import TermMatcher

public enum StripStyle: Equatable, Sendable {
    case plain
    case card(TermCategory)
    case chip
    case wake
    case asked
    case volatile
}

public struct StripRun: Equatable, Sendable {
    public let text: String
    public let style: StripStyle
    /// The highlighted item's terms. Empty for plain, wake, and volatile text.
    public let keys: Set<TermKey>

    public init(_ text: String, _ style: StripStyle = .plain, keys: Set<TermKey> = []) {
        self.text = text
        self.style = style
        self.keys = keys
    }
}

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

    /// True for a word of the in-progress line.
    public var isInProgress: Bool { id.hasPrefix("volatile/") }
}

public enum StripWords {
    /// Finalized lines in order, then the in-progress line, as a flat list of words for the strip to wrap.
    /// In-progress words are dimmed, except where they have already matched.
    public static func build(lines: [TranscriptBuffer.Line], volatile: ProcessedSegment?) -> [StripWord] {
        var words: [StripWord] = []
        var previousAt: Date?
        var sameTimeCount = 0
        for line in lines {
            sameTimeCount = line.at == previousAt ? sameTimeCount + 1 : 0
            previousAt = line.at
            let prefix = "\(line.at.timeIntervalSinceReferenceDate)/\(sameTimeCount)"
            for (index, runs) in wordRuns(in: line.segment).enumerated() {
                words.append(StripWord(id: "\(prefix)/\(index)", runs: runs))
            }
        }
        if let volatile {
            for (index, runs) in wordRuns(in: volatile).enumerated() {
                let dimmed = runs.map { $0.style == .plain ? StripRun($0.text, .volatile) : $0 }
                words.append(StripWord(id: "volatile/\(index)", runs: dimmed))
            }
        }
        return words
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
            }
            guard index < text.endIndex else { break }
            index = text.index(after: index)
        }
        return result
    }

    private static func runs(in word: Range<String.Index>, of segment: ProcessedSegment) -> [StripRun] {
        var cuts = Set([word.lowerBound, word.upperBound])
        for highlight in segment.highlights {
            for bound in [highlight.range.lowerBound, highlight.range.upperBound] where word.contains(bound) {
                cuts.insert(bound)
            }
        }
        let sorted = cuts.sorted()
        return zip(sorted, sorted.dropFirst()).map { lower, upper in
            let text = String(segment.text[lower..<upper])
            guard let highlight = segment.highlights.first(where: { $0.range.contains(lower) }) else {
                return StripRun(text)
            }
            return StripRun(text, style(for: highlight), keys: highlight.keys)
        }
    }

    private static func style(for highlight: Highlight) -> StripStyle {
        switch highlight.kind {
        case .card: .card(highlight.keys.min()?.category ?? .other)
        case .chip: .chip
        case .wake: .wake
        case .asked: .asked
        }
    }
}
```

The session's tick no longer prunes the strip:

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
Replace:
```swift
    /// Call about once a second: resumes a held feed after the idle period, drops old transcript lines,
    /// and hides the mute message after five seconds.
    public func tick() {
        let at = now()
        feed.tick(now: at)
        transcript.prune(now: at)
```
With:
```swift
    /// Call about once a second: resumes a held feed after the idle period and hides the mute message
    /// after five seconds.
    public func tick() {
        let at = now()
        feed.tick(now: at)
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep -E "warning:|Test run"`
Expected: 68, 21, and 46 tests pass, with no warnings.

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run"`
Expected: 74 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

- [ ] **Step 6: Commit**

```bash
git add Packages/RulesLawyerCore Packages/RulesLawyerApp
git commit -m "Keep three minutes of transcript"
```

### Task 4: Apply terms before they're finalized

**Files:**
- Modify: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/EarlyDetectionTests.swift`

**Interfaces:**
- Consumes: Task 1's `SettledText`, Task 2's `preview`, Task 3's `showPreview`, and `TestClock`, `DrivenEngine`, and `Fixtures` from the existing `LiveSessionTests`.
- Produces: no new public API. `handle(.volatile)` and `tick()` now apply settled terms, and `SessionModel.unconfirmedLifetime` (90 seconds, internal) is how long an early detection is remembered.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/EarlyDetectionTests.swift`**
```swift
import Feed
import Foundation
import RulesContent
import Testing
@testable import LiveSession

@MainActor
final class ChimeCounter {
    var count = 0
}

/// Terms in in-progress text reach the feed once they settle, and finalized text never applies them twice.
@MainActor
@Suite struct EarlyDetectionTests {
    let clock = TestClock()
    let chimes = ChimeCounter()

    func makeSession() -> SessionModel {
        SessionModel(library: Fixtures.library, engine: DrivenEngine(), now: { [clock] in clock.now }, sleep: { _ in }, chime: { [chimes] in chimes.count += 1 })
    }

    func heardCount(_ session: SessionModel, _ term: TermKey) -> Int? {
        session.feed.heard.first { $0.id == .terms([term]) }?.heardCount
    }

    @Test func aSettledTermReachesTheFeedBeforeItIsFinalized() {
        let session = makeSession()
        session.handle(.volatile("I cast fireball at the"))
        #expect(session.feed.heard.isEmpty)

        clock.advance(1)
        session.tick()
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.transcript.volatile?.highlights.map(\.keys) == [[Fixtures.fireball]])
    }

    @Test func wordsKeepSettlingWhileTheSpeakerTalks() {
        let session = makeSession()
        session.handle(.volatile("I cast"))
        clock.advance(0.5)
        session.handle(.volatile("I cast fireball"))
        clock.advance(0.5)
        session.handle(.volatile("I cast fireball and"))
        #expect(session.feed.heard.isEmpty)

        clock.advance(0.5)
        session.handle(.volatile("I cast fireball and then"))
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
    }

    @Test func finalizedTextDoesNotApplyAnEarlyTermAgain() {
        let session = makeSession()
        session.handle(.volatile("Fireball and stunned"))
        clock.advance(1)
        session.tick()
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball])])

        clock.advance(5)
        session.handle(.finalized("Fireball and stunned."))
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball])])
        #expect(heardCount(session, Fixtures.fireball) == 1)
        #expect(heardCount(session, Fixtures.stunned) == 1)
        #expect(session.transcript.lines.map(\.segment.text) == ["Fireball and stunned."])
    }

    @Test func aPartlyFinalizedLineDoesNotReapplyWhatIsStillInProgress() {
        let session = makeSession()
        session.handle(.volatile("fireball and stunned now"))
        clock.advance(1)
        session.tick()
        session.handle(.finalized("Fireball and"))

        session.handle(.volatile("stunned now"))
        clock.advance(1)
        session.tick()
        session.handle(.finalized("stunned now."))
        #expect(heardCount(session, Fixtures.fireball) == 1)
        #expect(heardCount(session, Fixtures.stunned) == 1)
    }

    @Test func anUnconfirmedTermIsNotReappliedForNinetySeconds() {
        let session = makeSession()
        session.handle(.volatile("fireball now"))
        clock.advance(1)
        session.tick()
        session.handle(.finalized("Never mind."))

        clock.advance(30)
        session.handle(.volatile("fireball again"))
        clock.advance(1)
        session.tick()
        #expect(heardCount(session, Fixtures.fireball) == 1)
        session.handle(.finalized("Never mind."))

        clock.advance(60)
        session.handle(.volatile("fireball again"))
        clock.advance(1)
        session.tick()
        #expect(heardCount(session, Fixtures.fireball) == 2)
    }

    @Test func anEarlyVoiceCommandChimesOnce() {
        let session = makeSession()
        session.handle(.volatile("Rules lawyer, what does stunned do"))
        clock.advance(1)
        session.tick()
        #expect(session.feed.heard.first?.id == .terms([Fixtures.stunned]))
        #expect(session.feed.heard.first?.origin == .asked)
        #expect(chimes.count == 1)

        session.handle(.finalized("Rules lawyer, what does stunned do?"))
        #expect(chimes.count == 1)
        #expect(heardCount(session, Fixtures.stunned) == 1)
    }

    @Test func mutedTermsStaySilentEarly() {
        let session = makeSession()
        session.mute([Fixtures.fireball])
        session.handle(.volatile("I cast fireball"))
        clock.advance(1)
        session.tick()
        #expect(session.feed.heard.isEmpty)
        #expect(session.transcript.volatile?.highlights == [])
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "✘|Test run"`
Expected: the tests build, but several `EarlyDetectionTests` fail, including "Test aSettledTermReachesTheFeedBeforeItIsFinalized() recorded an issue". Two of them already pass, because today's session also never applies a term twice and keeps muted terms silent. The other suites pass.

- [ ] **Step 3: Implement**

`previewInProgress()` runs on every in-progress update and on every tick, because words settle while nothing new arrives. It compares the preview's detections against a copy of the remembered list, so a term said twice in one line counts twice. Finalized text uses up remembered entries the same way. In-progress text is cleared together with the settling state whenever the status leaves listening, on pause, and when the device pauses listening.

**File: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
```swift
import Feed
import Foundation
import Listening
import Observation
import RulesContent
import TermMatcher

/// The settings in Settings → Listening that change how a session behaves.
public struct ListeningSettings: Equatable, Sendable {
    public var commandsEnabled: Bool
    public var chimeEnabled: Bool
    /// Seconds without a touch before a held feed resumes.
    public var resumeAfter: TimeInterval

    public init(commandsEnabled: Bool = true, chimeEnabled: Bool = true, resumeAfter: TimeInterval = 20) {
        self.commandsEnabled = commandsEnabled
        self.chimeEnabled = chimeEnabled
        self.resumeAfter = resumeAfter
    }
}

/// The live pipeline: transcript events go to the matcher, detections go to the feed, and segments go to the strip.
@MainActor
@Observable
public final class SessionModel {
    public private(set) var feed = FeedModel()
    public private(set) var transcript = TranscriptBuffer()
    public private(set) var muteToast: MuteToast?
    public private(set) var device = DeviceConditions()
    public let listening: ListeningController
    public private(set) var library: ContentLibrary
    public var settings = ListeningSettings() {
        didSet { applySettings() }
    }
    private var preferences: TermPreferences
    @ObservationIgnored private var detector: DetectionEngine
    @ObservationIgnored private var settling = SettledText()
    /// Detections applied from in-progress text that finalized text hasn't confirmed yet, with when they were applied.
    @ObservationIgnored private var unconfirmed: [(detection: Detection, at: Date)] = []
    @ObservationIgnored private let store: any TermPreferencesStore
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private let chime: @MainActor () -> Void

    public init(
        library: ContentLibrary,
        engine: any TranscriptionEngine,
        preferences store: any TermPreferencesStore = NoPreferencesStore(),
        now: @escaping @MainActor () -> Date = { Date() },
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
        chime: @escaping @MainActor () -> Void = {}
    ) {
        let saved = store.load()
        self.library = library
        self.store = store
        self.preferences = saved
        self.detector = DetectionEngine(index: library.index, muted: saved.muted)
        self.listening = ListeningController(engine: engine, sleep: sleep)
        self.now = now
        self.chime = chime
        restorePins()
        applySettings()
        listening.onEvent = { [weak self] event in self?.handle(event) }
        listening.onStatusChange = { [weak self] status in
            // In-progress text from a session that ended (pause, interruption, restart) must not reappear later.
            if status != .listening { self?.clearInProgress() }
        }
    }

    /// How long an early detection waits to be confirmed by finalized text. Longer than Dictation's 60-second limit.
    static let unconfirmedLifetime: TimeInterval = 90

    public func handle(_ event: TranscriptEvent) {
        switch event {
        case .volatile(let text):
            transcript.setVolatile(text)
            if transcript.volatile == nil {
                settling.clear()
            } else {
                settling.update(text, at: now())
            }
            previewInProgress()
        case .finalized(let text):
            let at = now()
            let segment = detector.process(text, at: at)
            dropExpired(at: at)
            var newDetections: [Detection] = []
            for detection in segment.detections {
                if let index = unconfirmed.firstIndex(where: { $0.detection == detection }) {
                    unconfirmed.remove(at: index)
                } else {
                    newDetections.append(detection)
                }
            }
            apply(newDetections, at: at)
            transcript.append(segment, at: at)
            settling.clear()
        }
    }

    /// Applies what has already settled in the in-progress text, so terms appear without waiting for the
    /// transcriber to finalize. Each detection is applied once: finalized text that confirms it is skipped.
    private func previewInProgress() {
        guard let text = transcript.volatile?.text else { return }
        let at = now()
        let preview = detector.preview(text, settledTokens: settling.settledCount(at: at))
        transcript.showPreview(preview)
        dropExpired(at: at)
        var waiting = unconfirmed.map(\.detection)
        var newDetections: [Detection] = []
        for detection in preview.detections {
            if let index = waiting.firstIndex(of: detection) {
                waiting.remove(at: index)
            } else {
                newDetections.append(detection)
                unconfirmed.append((detection, at))
            }
        }
        apply(newDetections, at: at)
    }

    private func apply(_ detections: [Detection], at: Date) {
        for detection in detections {
            feed.apply(detection, at: at)
        }
        if settings.chimeEnabled, detections.contains(where: { if case .asked = $0 { true } else { false } }) {
            chime()
        }
    }

    private func dropExpired(at now: Date) {
        unconfirmed.removeAll { now.timeIntervalSince($0.at) > Self.unconfirmedLifetime }
    }

    private func clearInProgress() {
        transcript.setVolatile(nil)
        settling.clear()
    }

    /// Call about once a second: resumes a held feed after the idle period, matches in-progress text that has
    /// settled since the last update, and hides the mute message after five seconds.
    public func tick() {
        let at = now()
        feed.tick(now: at)
        previewInProgress()
        if let muteToast, at.timeIntervalSince(muteToast.shownAt) >= MuteToast.duration {
            self.muteToast = nil
        }
    }

    public func performListeningAction() async {
        switch ListeningAction(status: listening.status) {
        case .start, .resume, .retry:
            listening.start()
        case .pause:
            await listening.pause()
            clearInProgress()
        }
    }

    // MARK: Feed

    /// Opens an item in the reader. Like any touch, this holds the feed.
    public func select(_ key: FeedItemKey) {
        feed.select(key, at: now())
    }

    /// Tapping a highlighted span in the strip.
    public func selectHighlight(_ keys: Set<TermKey>) {
        guard !keys.isEmpty else { return }
        select(.terms(keys))
    }

    /// Opens a search result. It joins the top of the feed like an asked term, even a muted one,
    /// and holds the feed so it stays open for reading.
    public func openSearchResult(_ term: TermKey) {
        let at = now()
        feed.apply(.asked(keys: [term]), at: at)
        feed.select(.terms([term]), at: at)
    }

    /// Any touch on the list or reader holds the feed.
    public func touch() {
        feed.touch(at: now())
    }

    public func showNew() {
        feed.showNew()
    }

    /// Removes everything except pinned items.
    public func clearFeed() {
        feed.clear()
    }

    // MARK: Content

    /// Switches to new content after packs change. Matching uses the new index, items whose terms are gone
    /// leave the feed, and saved pins reappear, in pin order, once all their terms are available again.
    public func replaceLibrary(_ library: ContentLibrary) {
        self.library = library
        detector.index = library.index
        for item in feed.pinned {
            feed.unpin(item.id)
        }
        let gone = Set(feed.heard.flatMap { item -> [TermKey] in
            guard case .terms(let keys) = item.id else { return [] }
            return keys.filter { library.entry(for: $0) == nil }
        })
        for term in gone.sorted() {
            _ = feed.removeTerm(term)
        }
        restorePins()
    }

    /// Shows each saved pin whose terms are all in the library. The others stay saved but hidden.
    private func restorePins() {
        let at = now()
        for keys in preferences.pinned where keys.allSatisfy({ library.entry(for: $0) != nil }) {
            feed.pin(.terms(keys), displaySize: library.displaySize(for: keys), at: at)
        }
    }

    // MARK: Pins

    public func isPinned(_ key: FeedItemKey) -> Bool {
        feed.pinned.contains { $0.id == key }
    }

    public func pin(_ key: FeedItemKey) {
        guard case .terms(let keys) = key, !isPinned(key) else { return }
        feed.pin(key, displaySize: library.displaySize(for: keys), at: now())
        preferences.pinned.removeAll { $0 == keys }
        preferences.pinned.append(keys)
        store.save(preferences)
    }

    public func unpin(_ key: FeedItemKey) {
        guard case .terms(let keys) = key else { return }
        feed.unpin(key)
        preferences.pinned.removeAll { $0 == keys }
        store.save(preferences)
    }

    // MARK: Mutes

    public func isMuted(_ term: TermKey) -> Bool {
        preferences.muted.contains(term)
    }

    /// Stops automatic detection of these terms and removes them from the feed. Voice commands still find them.
    public func mute(_ terms: Set<TermKey>) {
        let newTerms = terms.subtracting(preferences.muted)
        guard !newTerms.isEmpty else { return }
        var removed: [RemovedTerm] = []
        for term in newTerms.sorted() {
            if let record = feed.removeTerm(term) { removed.append(record) }
        }
        preferences.muted.formUnion(newTerms)
        detector.muted = preferences.muted
        store.save(preferences)
        let names = library.entries(for: newTerms).map(\.labelWithCategory)
        muteToast = MuteToast(
            message: "Muted \(ListFormatter.localizedString(byJoining: names)) for automatic detection.",
            terms: newTerms,
            removed: removed,
            shownAt: now()
        )
    }

    /// Undoes the mute in the current mute message.
    public func undoMute() {
        guard let muteToast else { return }
        for record in muteToast.removed.reversed() {
            feed.undoRemove(record)
        }
        unmute(muteToast.terms)
        self.muteToast = nil
    }

    public func unmute(_ terms: Set<TermKey>) {
        preferences.muted.subtract(terms)
        detector.muted = preferences.muted
        store.save(preferences)
    }

    // MARK: Device

    /// Shows battery and heat banners, and pauses listening when the iPad is critically hot.
    public func updateDevice(_ conditions: DeviceConditions) async {
        device = conditions
        if conditions.requiresPause, listening.isActive {
            await listening.pause()
            clearInProgress()
        }
    }

    // MARK: Presentation

    public var stripWords: [StripWord] {
        StripWords.build(lines: transcript.lines, volatile: listening.status == .listening ? transcript.volatile : nil)
    }

    public var statusMessage: String? {
        StatusMessage.text(for: listening.status)
    }

    public var indicator: IndicatorState {
        IndicatorState(status: listening.status, feedFrozen: feed.isFrozen)
    }

    public var problem: ListeningProblem? {
        ListeningProblem(status: listening.status)
    }

    /// The engine named in the strip's label: the running one once known, otherwise the configured one.
    public var engineKind: EngineKind {
        listening.info?.kind ?? listening.engine.kind
    }

    /// A list row's name: "Fireball", or "Light / Light" for an ambiguous item.
    public func title(for key: FeedItemKey) -> String {
        switch key {
        case .terms(let keys): library.readerEntries(for: keys).map(\.name).joined(separator: " / ")
        case .notFound(let query): "Couldn't find “\(query)”"
        }
    }

    private func applySettings() {
        detector.commandsEnabled = settings.commandsEnabled
        feed.resumeAfter = settings.resumeAfter
    }
}

/// For tests and previews: remembers nothing.
public struct NoPreferencesStore: TermPreferencesStore {
    public init() {}
    public func load() -> TermPreferences { TermPreferences() }
    public func save(_ preferences: TermPreferences) {}
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run"`
Expected: 81 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Apply terms from settled in-progress text"
```

### Task 5: Faster results from Apple Speech

**Files:**
- Modify: `Packages/Listening/Sources/Listening/AppleSpeechEngine.swift`

**Interfaces:** no changes. On iPads that use Apple Speech, finalized text arrives about every 2 seconds instead of every 4, with the same accuracy. Dictation is unchanged.

- [ ] **Step 1: Add the reporting option**

**Edit: `Packages/Listening/Sources/Listening/AppleSpeechEngine.swift`**
Replace:
```swift
            let transcriber = SpeechTranscriber(locale: supported, transcriptionOptions: [], reportingOptions: [.volatileResults], attributeOptions: [])
```
With:
```swift
            // `fastResults` finalizes sooner without costing accuracy.
            let transcriber = SpeechTranscriber(locale: supported, transcriptionOptions: [], reportingOptions: [.volatileResults, .fastResults], attributeOptions: [])
```

- [ ] **Step 2: Run the tests and build for iOS**

Run: `swift test --package-path Packages/Listening 2>&1 | grep -E "warning:|Test run"`
Expected: 18 tests pass, with no warnings.

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/rules-lawyer-dd build 2>&1 | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)"`
Expected: "BUILD SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found."

- [ ] **Step 3: Commit**

```bash
git add Packages/Listening
git commit -m "Use fast results for Apple Speech"
```

### Task 6: The scrolling strip

**Files:**
- Rename: `Packages/RulesLawyerApp/Sources/AppUI/BottomAnchoredFlow.swift` to `TranscriptFlow.swift`
- Rename: `Packages/RulesLawyerApp/Tests/AppUITests/BottomAnchoredFlowTests.swift` to `TranscriptFlowTests.swift`
- Modify: `Packages/RulesLawyerApp/Sources/AppUI/TranscriptStripView.swift`

**Interfaces:**
- Consumes: Task 3's `StripWord.isInProgress`; `SessionModel.touch()` and `feed.isFrozen`.
- Produces, for Task 7's UI tests:
  - The `transcriptStrip` identifier is now on the strip's scroll view, so UI tests find it with `app.scrollViews`. Task 7 updates `LiveStripUITests` for this.
  - A "Jump to latest" button with the identifier `jumpToLatestButton`, shown only while the strip isn't following.

- [ ] **Step 1: Rename the layout and its tests**

```bash
git mv Packages/RulesLawyerApp/Sources/AppUI/BottomAnchoredFlow.swift Packages/RulesLawyerApp/Sources/AppUI/TranscriptFlow.swift
git mv Packages/RulesLawyerApp/Tests/AppUITests/BottomAnchoredFlowTests.swift Packages/RulesLawyerApp/Tests/AppUITests/TranscriptFlowTests.swift
```

- [ ] **Step 2: Update the tests**

The line-breaking tests are the same, under the new name.

**File: `Packages/RulesLawyerApp/Tests/AppUITests/TranscriptFlowTests.swift`**
```swift
@testable import AppUI
import Testing

struct TranscriptFlowTests {
    @Test func fillsEachRowBeforeWrapping() {
        let rows = TranscriptFlow.rows(for: [40, 40, 40, 40], width: 100, spacing: 5)
        #expect(rows == [[0, 1], [2, 3]])
    }

    @Test func spacingCountsTowardTheRowWidth() {
        #expect(TranscriptFlow.rows(for: [50, 50], width: 100, spacing: 5) == [[0], [1]])
        #expect(TranscriptFlow.rows(for: [50, 50], width: 105, spacing: 5) == [[0, 1]])
    }

    @Test func anItemWiderThanTheRowGetsARowToItself() {
        let rows = TranscriptFlow.rows(for: [30, 300, 30], width: 100, spacing: 5)
        #expect(rows == [[0], [1], [2]])
    }

    @Test func noItemsMeansNoRows() {
        #expect(TranscriptFlow.rows(for: [], width: 100, spacing: 5).isEmpty)
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "cannot find 'TranscriptFlow' in scope."

- [ ] **Step 4: Implement**

The layout now lays every row out from the top, and its height is the row count times `lineHeight`. The scroll view clips it to 1 or 3 lines. `defaultScrollAnchor(.bottom, for: .alignment)` keeps short content at the bottom of the strip, as before.

**File: `Packages/RulesLawyerApp/Sources/AppUI/TranscriptFlow.swift`**
```swift
import SwiftUI

/// Wraps its subviews into rows like text, top to bottom, each row `lineHeight` tall.
/// The strip puts it in a scroll view, so every kept line can be scrolled back to.
struct TranscriptFlow: Layout {
    var lineHeight: CGFloat
    var spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 600
        let rows = Self.rows(for: subviews.map { $0.sizeThatFits(.unspecified).width }, width: width, spacing: spacing)
        return CGSize(width: width, height: CGFloat(rows.count) * lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = Self.rows(for: subviews.map { $0.sizeThatFits(.unspecified).width }, width: bounds.width, spacing: spacing)
        for (rowIndex, row) in rows.enumerated() {
            let y = bounds.minY + CGFloat(rowIndex) * lineHeight
            var x = bounds.minX
            for index in row {
                let width = min(subviews[index].sizeThatFits(.unspecified).width, bounds.width)
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(width: width, height: lineHeight))
                x += width + spacing
            }
        }
    }

    /// Greedy line breaking: each row holds as many items as fit. An item wider than a row gets a row to itself.
    static func rows(for widths: [CGFloat], width: CGFloat, spacing: CGFloat) -> [[Int]] {
        var rows: [[Int]] = []
        var current: [Int] = []
        var used: CGFloat = 0
        for (index, itemWidth) in widths.enumerated() {
            let needed = current.isEmpty ? itemWidth : used + spacing + itemWidth
            if !current.isEmpty, needed > width {
                rows.append(current)
                current = [index]
                used = itemWidth
            } else {
                current.append(index)
                used = needed
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }
}
```

The strip tracks two things:
- `atBottom`, from the scroll geometry.
- `following`, which is false from the moment the user touches the scroll view until it comes to rest at the bottom.

New words scroll to the bottom only while following. Touching the strip calls `session.touch()`, which holds the feed. The feed resuming (`isFrozen` turning false) jumps back to the latest line.

**File: `Packages/RulesLawyerApp/Sources/AppUI/TranscriptStripView.swift`**
```swift
import LiveSession
import RulesContent
import SwiftUI

/// The live transcript along the bottom of the main screen. It never freezes, even when the feed is held.
/// It follows the newest text until the user scrolls back, and returns when they jump back or the feed resumes.
struct TranscriptStripView: View {
    let session: SessionModel
    @AppStorage(SettingsKey.transcriptCollapsed) private var collapsed = false
    @ScaledMetric(relativeTo: .body) private var lineHeight: CGFloat = 24
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var following = true
    @State private var atBottom = true

    var body: some View {
        VStack(spacing: 4) {
            handle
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
            if !frozen { jumpToLatest() }
        }
    }

    private var transcript: some View {
        let words = session.stripWords
        let caretID = words.last?.isInProgress == true ? words.last?.id : nil
        return ScrollView(.vertical) {
            TranscriptFlow(lineHeight: lineHeight) {
                ForEach(words) { word in
                    StripWordView(word: word, showsCaret: word.id == caretID) { session.selectHighlight($0) }
                }
                if let message = session.statusMessage {
                    Text(message)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("transcriptStatus")
                }
            }
        }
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

struct StripWordView: View {
    let word: StripWord
    var showsCaret = false
    let onTap: (Set<TermKey>) -> Void

    var body: some View {
        let label = Text(Self.attributed(word, caret: showsCaret))
        if let keys = word.runs.first(where: { !$0.keys.isEmpty })?.keys {
            Button { onTap(keys) } label: { label }
                .buttonStyle(.plain)
                .accessibilityLabel(word.text)
        } else {
            label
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

- [ ] **Step 5: Run the tests and build for iOS**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run"`
Expected: 81 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/rules-lawyer-dd build 2>&1 | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)"`
Expected: "BUILD SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found."

- [ ] **Step 6: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Scroll the live transcript strip"
```

### Task 7: Strip scrolling UI tests

**Files:**
- Modify: `App/RulesLawyerUITests/LiveStripUITests.swift`
- Test: `App/RulesLawyerUITests/TranscriptScrollUITests.swift`

**Interfaces:**
- Consumes: Task 6's `transcriptStrip` scroll view and `jumpToLatestButton`; the existing `listeningButton`, `listeningIndicator`, and `newTermsButton`; and the demo launch arguments `-demo`, `-demoFast`, and `-resetDemoData`.

- [ ] **Step 1: Find the strip as a scroll view**

**Edit: `App/RulesLawyerUITests/LiveStripUITests.swift`**
Replace:
```swift
        let strip = app.otherElements["transcriptStrip"]
```
With:
```swift
        let strip = app.scrollViews["transcriptStrip"]
```

- [ ] **Step 2: Add the scrolling tests**

The tests wait for the demo's second "fireball,", so the strip has more lines than it shows and there's something to scroll back to. `-transcriptStripCollapsed NO` makes sure it's three lines tall.

**File: `App/RulesLawyerUITests/TranscriptScrollUITests.swift`**
```swift
import XCTest

final class TranscriptScrollUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// Starts the fast demo and waits for its second pass through the script, when the strip holds more lines than it shows.
    @MainActor
    private func launchWithHistory() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-resetDemoData", "-showLiveTranscript", "YES", "-transcriptStripCollapsed", "NO"]
        app.launch()
        app.buttons["listeningButton"].tap()
        XCTAssertTrue(app.buttons.matching(identifier: "fireball,").element(boundBy: 1).waitForExistence(timeout: 40))
        return app
    }

    @MainActor
    func testScrollingBackHoldsTheFeedUntilJumpingToLatest() {
        let app = launchWithHistory()
        let strip = app.scrollViews["transcriptStrip"]
        XCTAssertFalse(app.buttons["jumpToLatestButton"].exists)

        strip.swipeDown()
        let jump = app.buttons["jumpToLatestButton"]
        XCTAssertTrue(jump.waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["listeningIndicator"].value as? String, "Listening, feed held")

        jump.tap()
        XCTAssertTrue(jump.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testTheStripReturnsToLatestWhenTheFeedResumes() {
        let app = launchWithHistory()
        app.scrollViews["transcriptStrip"].swipeDown()
        let jump = app.buttons["jumpToLatestButton"]
        XCTAssertTrue(jump.waitForExistence(timeout: 5))

        let newTerms = app.buttons["newTermsButton"]
        XCTAssertTrue(newTerms.waitForExistence(timeout: 20))
        newTerms.tap()
        XCTAssertTrue(jump.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.buttons["listeningIndicator"].value as? String, "Listening")
    }
}
```

- [ ] **Step 3: Run all UI tests in the iPad simulator**

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -derivedDataPath /tmp/rules-lawyer-dd test 2>&1 | grep -E "error:|warning:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)"`
Expected: 10 test cases pass (2 in `LiveStripUITests`, 3 in `MainScreenUITests`, 3 in `PacksUITests`, 2 in `TranscriptScrollUITests`), then "TEST SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found." Run it a second time; it must pass again.

- [ ] **Step 4: Commit**

```bash
git add App/RulesLawyerUITests
git commit -m "Add strip scrolling UI tests"
```

### Task 8: Check on the iPad (owner, by hand)

An agent can't do this task. Agents executing this plan stop after Task 7 and report.

Build and run the `RulesLawyer` scheme on the iPad from Xcode, then open the live transcript to three lines.

- [ ] **Nonstop talk:** read the [combat test script](../../test-script-combat-encounter.md) aloud at a normal pace without pausing. Each card appears within about 2 seconds of its term (Fireball, Sneak Attack, Restrained, Shield, and so on), while the words are still dimmed.
- [ ] **No doubles:** when the dimmed text settles into plain text, the feed doesn't get a second copy of anything, and "heard" counts only go up when a term is said again.
- [ ] **Longer terms:** say "I cast shield of faith". Only Shield of Faith appears, not Shield.
- [ ] **Voice commands:** say "Rules lawyer, what does dash do" without stopping after it. Dash appears marked Asked, with one chime. "Rules lawyer, look up the toll the dead spell" shows "Couldn't find" only after you pause.
- [ ] **Silence:** stop talking for a minute. The strip still shows what was said.
- [ ] **Scrolling back:** during a pause, drag the strip's text down. Earlier lines appear, "Jump to latest" shows, and the feed is held (yellow dot). Tap "Jump to latest" and the newest line is back.
- [ ] **Returning by itself:** scroll back again and wait for the feed to resume after the idle period. The strip jumps to the latest line on its own.
- [ ] **Collapsed:** drag the handle down to one line. The newest line shows, and it can still be scrolled back.
- [ ] Note any term that appeared early and turned out wrong. That's input for the corrections step.

## Deferred to later steps

| Item | Step |
|---|---|
| Corrections and Settings → Corrections | 5 |
| Settings for the settle delay or the transcript window, if the table wants them | 6 |
| My Entries and export | 7 |
| "Fill with AI" | 8 |
| Polish, privacy manifest | 9 |
