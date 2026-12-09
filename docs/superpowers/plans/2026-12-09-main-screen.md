# Main Screen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace step 2's temporary list and reader with the real main screen. That covers:
- **The heard list:** pinned items first, card and chip rows, grouped chips, and relative times.
- **The reader:** facts, Markdown bodies with lists and tables, "Also heard as", and Pin and Mute.
- **Feed behavior:** touching the screen holds the feed and "↑ N new" releases it. Mute shows a toast with Undo, and Clear feed empties the list.
- **Saved state:** pins and mutes survive a relaunch.
- **Warnings and sound:** battery and heat banners, and the voice-command chime.
- **Problem screens:** full explanations when the microphone is off or the speech model is missing.
- **Settings:** the remaining Listening settings.

**Architecture:** Everything stays in `Packages/RulesLawyerApp`.
- **`LiveSession` gains pure, tested pieces:**
  - `MarkdownBlocks` splits entry bodies into blocks.
  - `RelativeTime` produces the row timestamps.
  - `TermPreferences` and `FileTermPreferencesStore` keep pins and mutes in one small JSON file.
  - `ReaderPresentation` holds category names, problem explanations, and the mute toast.
  - `DeviceConditions` turns battery and heat readings into banners and the heat pause.
  - `SessionModel` grows the actions that use them.
- **`AppUI` replaces `InterimFeedView`** with `FeedListView`, `ReaderView`, and `MarkdownView`. It adds overlays for the banners and the toast, plus `DeviceServices`: the chime, the battery and heat monitor, and a window-level touch observer.
- **No Xcode project changes.** The new UI test file joins its target through the synchronized folder.

**Tech Stack:** Swift 6.4 (Xcode 27.2), SwiftUI, Observation, UIKit (the touch observer, battery, idle timer), AudioToolbox (the chime), Swift Testing, XCTest UI tests.

**Depends on:** the [listening and live strip plan](2026-12-09-listening-and-strip.md), merged to `main`. This plan modifies its `ContentLibrary`, `SessionModel`, and `AppUI` files and deletes `InterimFeedView.swift`.

**Verified:**
- Every file block was extracted onto the state the listening plan produces, then built and tested task by task with Xcode 27.2. The intermediate test counts are the ones listed below.
- Final results: `RulesLawyerApp` has 49 `LiveSession` tests and 4 `AppUI` tests, all passing. 30 repeated runs were all clean. The iOS build has no warnings.
- All 5 UI tests pass on the iPad Pro 13-inch (M5) simulator (iOS 27.2).
- Landscape, portrait, a table body, an ambiguous item, and the mute toast were checked by eye in demo mode.
- Not verifiable in the simulator: the chime, battery and heat readings, Dynamic Type at the table, and the real microphone. Task 7 covers them by hand.
- Last verified 2026-12-09.

**Spec:** [`docs/superpowers/specs/2026-12-08-rules-lawyer-v1-design.md`](../specs/2026-12-08-rules-lawyer-v1-design.md): "Main screen: list + reader", "Feed actions", "Session lifecycle" (clearing and persistence), "Voice command" (the chime), "Settings" (Listening), and the error-handling rows for the microphone, the speech model, battery, and heat. Build order step 3 in [`docs/superpowers/specs/2026-12-09-live-transcript-design.md`](../specs/2026-12-09-live-transcript-design.md#build-order-and-game-day-line).

## Global Constraints

- **Privacy:** the preferences file holds only term keys (category plus normalized name) for mutes and pins. Never write transcript text, audio, or anything heard to it or anywhere else.
- **Pins and mutes are keyed by `TermKey`**, never by entry ID, so they survive pack updates.
  - A pin whose terms aren't in any loaded pack stays saved but isn't shown.
  - The pack storage step (step 4) moves `preferences.json` into its database with a one-time import. Keep the file format versioned (`"version": 1`).
- **Freezing:**
  - Only touches inside the list and reader area hold the feed. The top bar (Start or Pause, "N new", Settings) and the strip don't.
  - Voice-command results still break through a hold. That's existing `FeedModel` behavior; don't change it.
- **Muting:**
  - Muting removes the term from the feed and from ambient detection. Voice commands still find a muted term, and the reader then offers Unmute.
  - The toast reads "Muted Name (category) for automatic detection." with Undo, for 5 seconds.
- **Reader order for ambiguous items:** card terms first, then by category and name. The others appear as "Also heard as" links.
- **Heat:** a serious thermal state shows a banner. A critical one also pauses listening; the user resumes by hand once it cools.
- **Battery:** below 20% and not charging, a non-blocking banner.
- **Demo mode:**
  - `-demo` keeps its pins and mutes in a temporary-directory file, never the real one.
  - `-resetPreferences` empties that file at launch. The UI tests depend on both.
- **Out of scope here:**
  - Search (step 4).
  - The pack switcher for name collisions (step 4, when a second pack can exist).
  - The muted-terms manager (step 6).
  - "Add manually" and "Fill with AI" on "Couldn't find" items (steps 7 and 8).
  - The app icon and privacy manifest (step 9).
- **Don't modify `Packages/RulesLawyerCore`, `Packages/Listening`, `content/`, or the Xcode project file.** If something there seems wrong, stop and report.
- Commit messages: imperative mood, subject under 50 characters, no trailers.
- **Swift Testing gotcha:** `#require` and `#expect` can't wrap a call to a `mutating` method. Store the result in a `let` first.

## File Structure

| Path | Responsibility |
|---|---|
| `Sources/LiveSession/MarkdownBlocks.swift` | Entry body to paragraphs, lists, and tables |
| `Sources/LiveSession/RelativeTime.swift` | "just now", "5 min ago" |
| `Sources/LiveSession/TermPreferences.swift` | Saved mutes and pins; the JSON file store |
| `Sources/LiveSession/ReaderPresentation.swift` | Category names, problem explanations, the mute toast |
| `Sources/LiveSession/DeviceConditions.swift` | Battery and heat to banners and the heat pause |
| `Sources/LiveSession/ContentLibrary.swift` | Adds the reader order and display sizes |
| `Sources/LiveSession/SessionModel.swift` | Adds pins, mutes, Undo, Clear, settings, the chime, and device conditions |
| `Sources/AppUI/FeedListView.swift` | The heard list |
| `Sources/AppUI/ReaderView.swift` | The reader and the problem view |
| `Sources/AppUI/MarkdownView.swift` | Renders `MarkdownBlocks` |
| `Sources/AppUI/Overlays.swift` | Device banners and the mute toast |
| `Sources/AppUI/DeviceServices.swift` | The chime, `DeviceMonitor`, `TouchObserver` |
| `App/RulesLawyerUITests/MainScreenUITests.swift` | Hold and "N new", mute and Undo, pins across a relaunch |

`Sources/…` and `Tests/…` paths are relative to `Packages/RulesLawyerApp/`. Commands run from the repository root.

---

### Task 1: Markdown blocks and relative times

**Files:**
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/MarkdownBlocks.swift`
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/RelativeTime.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/MarkdownBlocksTests.swift`

**Interfaces:**
- Produces:
  - `MarkdownBlock`: `.paragraph`, `.bullets`, `.numbered`, or `.table(header:rows:)`.
  - `MarkdownBlocks.parse(_:)`. Inline `**bold**` and `*italic*` stay in the strings for the view to render.
  - `RelativeTime.text(since:now:)`.

- [ ] **Step 1: Confirm the listening plan is merged**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep "Test run"`
Expected: two passing runs, with 20 tests and 4 tests. If `Packages/RulesLawyerApp` or `Sources/AppUI/InterimFeedView.swift` is missing, stop: the listening plan must be merged first.

- [ ] **Step 2: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/MarkdownBlocksTests.swift`**
```swift
import Foundation
import Testing
@testable import LiveSession

struct MarkdownBlocksTests {
    @Test func paragraphsAreSeparatedByBlankLines() {
        let blocks = MarkdownBlocks.parse("First line\nstill first.\n\n**Bold heading**\n\nSecond.")
        #expect(blocks == [.paragraph("First line still first."), .paragraph("**Bold heading**"), .paragraph("Second.")])
    }

    @Test func bulletsWithEitherMarker() {
        let blocks = MarkdownBlocks.parse("Intro.\n- one\n- *two*\n\n* three")
        #expect(blocks == [.paragraph("Intro."), .bullets(["one", "*two*"]), .bullets(["three"])])
    }

    @Test func boldTextIsNotABullet() {
        #expect(MarkdownBlocks.parse("**Bold** start") == [.paragraph("**Bold** start")])
    }

    @Test func numberedLists() {
        #expect(MarkdownBlocks.parse("1. first\n2.  second") == [.numbered(["first", "second"])])
    }

    @Test func tablesDropTheSeparatorRow() {
        let body = "| Size | HP |\n|---|:--:|\n| Tiny | 20 |\n| Small | 25 |"
        #expect(MarkdownBlocks.parse(body) == [.table(header: ["Size", "HP"], rows: [["Tiny", "20"], ["Small", "25"]])])
    }

    @Test func emptyCellsAreKept() {
        #expect(MarkdownBlocks.parse("| a | | c |") == [.table(header: ["a", "", "c"], rows: [])])
    }
}

struct RelativeTimeTests {
    @Test func labels() {
        let start = Fixtures.start
        #expect(RelativeTime.text(since: start, now: start) == "just now")
        #expect(RelativeTime.text(since: start, now: start + 59) == "just now")
        #expect(RelativeTime.text(since: start, now: start + 60) == "1 min ago")
        #expect(RelativeTime.text(since: start, now: start + 3599) == "59 min ago")
        #expect(RelativeTime.text(since: start, now: start + 7200) == "2 hr ago")
        #expect(RelativeTime.text(since: start + 5, now: start) == "just now")
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "cannot find 'MarkdownBlocks' in scope."

- [ ] **Step 4: Implement**

The SRD bodies use paragraphs, `-` and `*` bullets, pipe tables, and bold lines; the spec also allows numbered lists.

**File: `Packages/RulesLawyerApp/Sources/LiveSession/MarkdownBlocks.swift`**
```swift
import Foundation

/// The block structure of an entry body. Inline bold and italic stay in the strings; the views render them.
public enum MarkdownBlock: Equatable, Sendable {
    case paragraph(String)
    case bullets([String])
    case numbered([String])
    case table(header: [String], rows: [[String]])
}

public enum MarkdownBlocks {
    /// Parses the pack Markdown subset. Blank lines separate blocks. Consecutive lines of the same list or
    /// table kind form one block; consecutive plain lines join into one paragraph.
    public static func parse(_ body: String) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var pending: [String] = []
        var pendingKind: LineKind?

        func flush() {
            defer { pending = []; pendingKind = nil }
            guard let kind = pendingKind, !pending.isEmpty else { return }
            switch kind {
            case .text: blocks.append(.paragraph(pending.joined(separator: " ")))
            case .bullet: blocks.append(.bullets(pending))
            case .numbered: blocks.append(.numbered(pending))
            case .table: blocks.append(table(pending))
            }
        }

        for rawLine in body.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else {
                flush()
                continue
            }
            let (kind, content) = classify(line)
            if kind != pendingKind { flush() }
            pendingKind = kind
            pending.append(content)
        }
        flush()
        return blocks
    }

    private enum LineKind {
        case text, bullet, numbered, table
    }

    private static func classify(_ line: String) -> (LineKind, String) {
        if line.hasPrefix("- ") || line.hasPrefix("* ") {
            return (.bullet, String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces))
        }
        if let match = line.firstMatch(of: /^\d+\.\s+/) {
            return (.numbered, String(line[match.range.upperBound...]))
        }
        if line.hasPrefix("|") {
            return (.table, line)
        }
        return (.text, line)
    }

    private static func table(_ lines: [String]) -> MarkdownBlock {
        let rows = lines.map(cells).filter { !isSeparator($0) }
        guard let header = rows.first else { return .table(header: [], rows: []) }
        return .table(header: header, rows: Array(rows.dropFirst()))
    }

    private static func cells(_ line: String) -> [String] {
        var trimmed = Substring(line)
        if trimmed.hasPrefix("|") { trimmed = trimmed.dropFirst() }
        if trimmed.hasSuffix("|") { trimmed = trimmed.dropLast() }
        return trimmed.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func isSeparator(_ cells: [String]) -> Bool {
        cells.allSatisfy { $0.wholeMatch(of: /:?-+:?/) != nil }
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/RelativeTime.swift`**
```swift
import Foundation

/// The short "how long ago" label on list rows.
public enum RelativeTime {
    public static func text(since date: Date, now: Date) -> String {
        let seconds = max(0, now.timeIntervalSince(date))
        switch seconds {
        case ..<60: return "just now"
        case ..<3600: return "\(Int(seconds / 60)) min ago"
        default: return "\(Int(seconds / 3600)) hr ago"
        }
    }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep "Test run"`
Expected: 27 `LiveSession` tests and 4 `AppUI` tests pass.

- [ ] **Step 6: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Add Markdown blocks and relative times"
```

### Task 2: Saved pins and mutes

**Files:**
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/TermPreferences.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/TermPreferencesTests.swift`

**Interfaces:**
- Produces:
  - `TermPreferences(muted:pinned:)`. Pinned items are kept in pin order; each one is a `Set<TermKey>`.
  - `protocol TermPreferencesStore` with `load()` and `save(_:)`.
  - `FileTermPreferencesStore(url:)` and `.standard()`, which is `Application Support/RulesLawyer/preferences.json`.
  - The file is pretty-printed with sorted keys and sorted term lists, and carries `"version": 1`.
  - A missing file loads as empty. An unreadable one is renamed to `preferences.json.unreadable` and loads as empty.
- The test file also defines `MemoryPreferencesStore`, which Task 4 uses.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/TermPreferencesTests.swift`**
```swift
import Foundation
import RulesContent
import Synchronization
import Testing
@testable import LiveSession

/// Keeps preferences in memory and counts saves.
final class MemoryPreferencesStore: TermPreferencesStore {
    private let state: Mutex<(preferences: TermPreferences, saves: Int)>

    init(_ preferences: TermPreferences = TermPreferences()) {
        state = Mutex((preferences, 0))
    }

    var saved: TermPreferences { state.withLock { $0.preferences } }
    var saveCount: Int { state.withLock { $0.saves } }

    func load() -> TermPreferences { saved }

    func save(_ preferences: TermPreferences) {
        state.withLock { $0 = (preferences, $0.saves + 1) }
    }
}

struct TermPreferencesTests {
    let directory = FileManager.default.temporaryDirectory.appending(path: "TermPreferencesTests-\(UUID().uuidString)")

    var url: URL { directory.appending(path: "nested/preferences.json") }

    @Test func savesAndLoadsAFile() {
        let store = FileTermPreferencesStore(url: url)
        let preferences = TermPreferences(muted: [Fixtures.stunned], pinned: [[Fixtures.fireball], [Fixtures.lightSpell, Fixtures.stunned]])
        store.save(preferences)
        #expect(FileTermPreferencesStore(url: url).load() == preferences)
    }

    @Test func aMissingFileMeansNothingSaved() {
        #expect(FileTermPreferencesStore(url: url).load() == TermPreferences())
    }

    @Test func anUnreadableFileIsMovedAside() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        #expect(FileTermPreferencesStore(url: url).load() == TermPreferences())
        #expect(FileManager.default.fileExists(atPath: url.path) == false)
        #expect(try Data(contentsOf: url.appendingPathExtension("unreadable")) == Data("not json".utf8))
    }

    @Test func theFileIsStableAndVersioned() throws {
        let store = FileTermPreferencesStore(url: url)
        store.save(TermPreferences(muted: [Fixtures.stunned, Fixtures.fireball], pinned: [[Fixtures.stunned, Fixtures.fireball]]))
        let json = try String(contentsOf: url, encoding: .utf8)
        #expect(json == """
        {
          "muted" : [
            {
              "category" : "condition",
              "normalizedName" : "stunned"
            },
            {
              "category" : "spell",
              "normalizedName" : "fireball"
            }
          ],
          "pinned" : [
            [
              {
                "category" : "condition",
                "normalizedName" : "stunned"
              },
              {
                "category" : "spell",
                "normalizedName" : "fireball"
              }
            ]
          ],
          "version" : 1
        }
        """)
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "cannot find type 'TermPreferencesStore' in scope."

- [ ] **Step 3: Implement**

**File: `Packages/RulesLawyerApp/Sources/LiveSession/TermPreferences.swift`**
```swift
import Foundation
import RulesContent

/// What the app remembers between launches: muted terms and pinned items, keyed by term so they survive pack updates.
/// The pack storage step moves this into its database with a one-time import of the file.
public struct TermPreferences: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var muted: Set<TermKey>
    /// Pinned items in the order they were pinned. Each is the set of terms in one feed item.
    public var pinned: [Set<TermKey>]

    public init(muted: Set<TermKey> = [], pinned: [Set<TermKey>] = []) {
        self.muted = muted
        self.pinned = pinned
    }

    private enum CodingKeys: String, CodingKey {
        case version, muted, pinned
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        muted = Set(try container.decode([TermKey].self, forKey: .muted))
        pinned = try container.decode([[TermKey]].self, forKey: .pinned).map(Set.init)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.currentVersion, forKey: .version)
        try container.encode(muted.sorted(), forKey: .muted)
        try container.encode(pinned.map { $0.sorted() }, forKey: .pinned)
    }
}

public protocol TermPreferencesStore: Sendable {
    func load() -> TermPreferences
    func save(_ preferences: TermPreferences)
}

/// Stores preferences as one small JSON file.
public struct FileTermPreferencesStore: TermPreferencesStore {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// `Application Support/RulesLawyer/preferences.json`.
    public static func standard() -> FileTermPreferencesStore {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return FileTermPreferencesStore(url: base.appending(path: "RulesLawyer/preferences.json"))
    }

    /// A missing file means nothing is saved yet. An unreadable file is moved aside to `preferences.json.unreadable`
    /// rather than overwritten, so it can be recovered by hand.
    public func load() -> TermPreferences {
        guard let data = try? Data(contentsOf: url) else { return TermPreferences() }
        if let preferences = try? JSONDecoder().decode(TermPreferences.self, from: data) {
            return preferences
        }
        let aside = url.appendingPathExtension("unreadable")
        try? FileManager.default.removeItem(at: aside)
        try? FileManager.default.moveItem(at: url, to: aside)
        return TermPreferences()
    }

    public func save(_ preferences: TermPreferences) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(preferences) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: url, options: .atomic)
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep "Test run"`
Expected: 31 `LiveSession` tests and 4 `AppUI` tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Add saved pins and mutes"
```

### Task 3: Reader presentation and device conditions

**Files:**
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/ReaderPresentation.swift`
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/DeviceConditions.swift`
- Modify: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift` (full file below)
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/ReaderPresentationTests.swift`

**Interfaces:**
- Produces:
  - `TermCategory.displayName` ("Weapon property") and `Entry.labelWithCategory` ("Light (spell)").
  - `ListeningProblem(status:)`: `.microphoneDenied` or `.modelUnavailable`, each with `title`, `message`, and `actionTitle`.
  - `MuteToast`, which has `message` and a 5-second `duration`.
  - `ThermalLevel`, `DeviceConditions(batteryLevel:isCharging:thermal:)` with `banners` and `requiresPause`, and `DeviceBanner` with `text` and `isSevere`.
  - On `ContentLibrary`: `readerEntries(for:)`, `displaySize(for: TermKey)`, and `displaySize(for: Set<TermKey>)`.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/ReaderPresentationTests.swift`**
```swift
import Listening
import RulesContent
import Testing
@testable import LiveSession

struct ReaderPresentationTests {
    static let grapple = TermKey(category: .action, name: "Grapple")
    static let grappled = TermKey(category: .condition, name: "Grappled")

    static let library = ContentLibrary(packs: [Pack(id: "test", name: "Test", version: 1, ruleset: "5e-2014", entries: [
        Entry(id: "grapple", name: "Grapple", category: .action, body: "Grab.", displaySize: .chip),
        Entry(id: "grappled", name: "Grappled", category: .condition, body: "Held.", aliases: ["grapple"], displaySize: .card),
        Entry(id: "light", name: "Light", category: .spell, body: "Glow.", displaySize: .chip),
    ])])

    @Test func cardTermsComeFirstInTheReader() {
        let entries = Self.library.readerEntries(for: [Self.grapple, Self.grappled])
        #expect(entries.map(\.name) == ["Grappled", "Grapple"])
        #expect(Self.library.displaySize(for: [Self.grapple, Self.grappled]) == .card)
        #expect(Self.library.displaySize(for: [Self.grapple]) == .chip)
    }

    @Test func labelsNameTheCategory() {
        #expect(Self.library.entry(for: Self.grappled)?.labelWithCategory == "Grappled (condition)")
        #expect(TermCategory.weaponProperty.displayName == "Weapon property")
    }

    @Test func onlyMicrophoneAndModelFailuresGetAFullExplanation() {
        #expect(ListeningProblem(status: .failed(.microphoneDenied)) == .microphoneDenied)
        #expect(ListeningProblem(status: .failed(.modelUnavailable)) == .modelUnavailable)
        #expect(ListeningProblem(status: .failed(.engineFailed("x"))) == nil)
        #expect(ListeningProblem(status: .listening) == nil)
        #expect(ListeningProblem.microphoneDenied.actionTitle == "Open Settings")
        #expect(ListeningProblem.modelUnavailable.actionTitle == "Try again")
    }
}

struct DeviceConditionsTests {
    @Test func lowBatteryOnlyWhenNotCharging() {
        #expect(DeviceConditions(batteryLevel: 0.19, isCharging: false).banners == [.lowBattery])
        #expect(DeviceConditions(batteryLevel: 0.19, isCharging: true).banners.isEmpty)
        #expect(DeviceConditions(batteryLevel: 0.2, isCharging: false).banners.isEmpty)
        #expect(DeviceConditions(batteryLevel: nil).banners.isEmpty)
    }

    @Test func heatBannersAndPausing() {
        #expect(DeviceConditions(thermal: .fair).banners.isEmpty)
        #expect(DeviceConditions(thermal: .serious).banners == [.hot])
        #expect(DeviceConditions(thermal: .serious).requiresPause == false)
        #expect(DeviceConditions(batteryLevel: 0.1, thermal: .critical).banners == [.tooHot, .lowBattery])
        #expect(DeviceConditions(thermal: .critical).requiresPause)
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "value of type 'ContentLibrary' has no member 'readerEntries'."

- [ ] **Step 3: Implement**

**File: `Packages/RulesLawyerApp/Sources/LiveSession/ReaderPresentation.swift`**
```swift
import Feed
import Foundation
import Listening
import RulesContent

extension TermCategory {
    /// Sentence case, as shown in category tags: "Spell", "Weapon property".
    public var displayName: String {
        switch self {
        case .condition: "Condition"
        case .spell: "Spell"
        case .action: "Action"
        case .rule: "Rule"
        case .classFeature: "Class feature"
        case .speciesTrait: "Species trait"
        case .weapon: "Weapon"
        case .weaponProperty: "Weapon property"
        case .armor: "Armor"
        case .magicItem: "Magic item"
        case .feat: "Feat"
        case .other: "Other"
        }
    }
}

extension Entry {
    /// "Light (spell)", used wherever two terms could share a name.
    public var labelWithCategory: String {
        "\(name) (\(category.displayName.lowercased()))"
    }
}

/// A listening failure the reader explains in full, with a way out.
public enum ListeningProblem: Equatable, Sendable {
    case microphoneDenied
    case modelUnavailable

    public init?(status: ListeningStatus) {
        switch status {
        case .failed(.microphoneDenied): self = .microphoneDenied
        case .failed(.modelUnavailable): self = .modelUnavailable
        default: return nil
        }
    }

    public var title: String {
        switch self {
        case .microphoneDenied: "Microphone access is off"
        case .modelUnavailable: "The speech model isn't installed"
        }
    }

    public var message: String {
        switch self {
        case .microphoneDenied:
            "Rules Lawyer listens to your table so it can show the rules you mention. Audio stays on this iPad and is never saved. Turn on the microphone for Rules Lawyer in Settings."
        case .modelUnavailable:
            "Rules Lawyer needs to download Apple's on-device speech model once. Connect to the internet, then try again. After that, listening works offline."
        }
    }

    public var actionTitle: String {
        switch self {
        case .microphoneDenied: "Open Settings"
        case .modelUnavailable: "Try again"
        }
    }
}

/// The five-second "Muted … Undo" message after a mute.
public struct MuteToast: Equatable, Sendable {
    public static let duration: TimeInterval = 5

    public let message: String
    let terms: Set<TermKey>
    let removed: [RemovedTerm]
    let shownAt: Date
}
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/DeviceConditions.swift`**
```swift
import Foundation

public enum ThermalLevel: Equatable, Sendable {
    case nominal, fair, serious, critical
}

/// Battery and heat, as last reported by the system.
public struct DeviceConditions: Equatable, Sendable {
    public static let lowBatteryThreshold = 0.2

    /// 0 to 1, or `nil` when unknown (as in the simulator).
    public var batteryLevel: Double?
    public var isCharging: Bool
    public var thermal: ThermalLevel

    public init(batteryLevel: Double? = nil, isCharging: Bool = false, thermal: ThermalLevel = .nominal) {
        self.batteryLevel = batteryLevel
        self.isCharging = isCharging
        self.thermal = thermal
    }

    /// Listening must stop while the iPad is critically hot.
    public var requiresPause: Bool { thermal == .critical }

    public var banners: [DeviceBanner] {
        var banners: [DeviceBanner] = []
        if thermal == .critical {
            banners.append(.tooHot)
        } else if thermal == .serious {
            banners.append(.hot)
        }
        if let batteryLevel, batteryLevel < Self.lowBatteryThreshold, !isCharging {
            banners.append(.lowBattery)
        }
        return banners
    }
}

public enum DeviceBanner: String, Equatable, Identifiable, Sendable {
    case lowBattery, hot, tooHot

    public var id: String { rawValue }

    public var text: String {
        switch self {
        case .lowBattery: "Battery is below 20%. Plug in the iPad to keep listening."
        case .hot: "The iPad is getting hot. Listening pauses if it gets hotter."
        case .tooHot: "Listening paused: the iPad is too hot. Let it cool, then tap Resume."
        }
    }

    public var isSevere: Bool { self == .tooHot }
}
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`**
```swift
import Foundation
import RulesContent
import TermMatcher

/// The enabled content and the phrase index built from it. Until pack storage exists, it's just the bundled pack.
public struct ContentLibrary: Sendable {
    public let packs: [Pack]
    public let index: PhraseIndex
    private let entriesByKey: [TermKey: Entry]

    /// Packs in priority order: when two packs share a term key, the first one's entry is used.
    public init(packs: [Pack]) {
        var entries: [TermKey: Entry] = [:]
        for pack in packs {
            for entry in pack.entries where entries[entry.termKey] == nil {
                entries[entry.termKey] = entry
            }
        }
        let resolver = DisplaySizeResolver(everydayWords: [])
        self.packs = packs
        self.entriesByKey = entries
        self.index = PhraseIndex(terms: entries.values.map { MatchableTerm.from($0, displaySize: resolver.resolve($0)) })
    }

    public static func bundled(at url: URL) throws -> ContentLibrary {
        let pack = try PackValidator.validate(Data(contentsOf: url)).get()
        return ContentLibrary(packs: [pack])
    }

    public func entry(for key: TermKey) -> Entry? {
        entriesByKey[key]
    }

    /// Entries for every term in a feed item, sorted by category and name.
    public func entries(for keys: Set<TermKey>) -> [Entry] {
        keys.sorted().compactMap { entriesByKey[$0] }
    }

    /// The reader's order for an ambiguous item: card terms first, then by category and name.
    public func readerEntries(for keys: Set<TermKey>) -> [Entry] {
        entries(for: keys).sorted { lhs, rhs in
            let lhsCard = displaySize(for: lhs.termKey) == .card
            let rhsCard = displaySize(for: rhs.termKey) == .card
            return lhsCard != rhsCard ? lhsCard : lhs.termKey < rhs.termKey
        }
    }

    public func displaySize(for key: TermKey) -> DisplaySize {
        index.terms[key]?.displaySize ?? .card
    }

    /// A feed item is a card if any of its terms is.
    public func displaySize(for keys: Set<TermKey>) -> DisplaySize {
        keys.contains { displaySize(for: $0) == .card } ? .card : .chip
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep "Test run"`
Expected: 36 `LiveSession` tests and 4 `AppUI` tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Add reader presentation and device banners"
```

### Task 4: Session actions

**Files:**
- Modify: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift` (full file below)
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/SessionActionsTests.swift`

**Interfaces:**
- Consumes:
  - From `Feed`: `FeedModel.pin`, `unpin`, `removeTerm`, `undoRemove`, `clear`, and `resumeAfter`.
  - From `TermMatcher`: `DetectionEngine.muted` and `commandsEnabled`.
- Produces:
  - `ListeningSettings(commandsEnabled:chimeEnabled:resumeAfter:)`.
  - `SessionModel(library:engine:preferences:now:sleep:chime:)`. The new parameters have defaults, so step 2's tests still compile.
  - New properties: `settings`, `muteToast`, `device`, and `problem`.
  - New methods: `pin`, `unpin`, `isPinned`, `mute`, `undoMute`, `unmute`, `isMuted`, `clearFeed`, `updateDevice`, and `title(for:)`.
  - `NoPreferencesStore`.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/SessionActionsTests.swift`**
```swift
import Feed
import Foundation
import Listening
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct SessionActionsTests {
    let clock = TestClock()
    let engine = DrivenEngine()
    let store = MemoryPreferencesStore()

    func makeSession(chime: @escaping @MainActor () -> Void = {}) -> SessionModel {
        SessionModel(library: Fixtures.library, engine: engine, preferences: store, now: { [clock] in clock.now }, sleep: { _ in }, chime: chime)
    }

    @Test func pinsAreSavedAndRestoredInOrder() {
        let session = makeSession()
        session.handle(.finalized("Fireball and stunned"))
        session.pin(.terms([Fixtures.stunned]))
        session.pin(.terms([Fixtures.fireball]))
        session.pin(.notFound("nothing"))
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball])])
        #expect(store.saved.pinned == [[Fixtures.stunned], [Fixtures.fireball]])

        let relaunched = makeSession()
        #expect(relaunched.feed.pinned.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball])])
        #expect(relaunched.feed.pinned.map(\.displaySize) == [.card, .card])
        #expect(relaunched.isPinned(.terms([Fixtures.fireball])))
    }

    @Test func unpinningForgetsThePin() {
        let session = makeSession()
        session.pin(.terms([Fixtures.fireball]))
        session.unpin(.terms([Fixtures.fireball]))
        #expect(session.feed.pinned.isEmpty)
        #expect(store.saved.pinned.isEmpty)
    }

    @Test func pinsForTermsNoLongerInAnyPackStaySavedButHidden() {
        let gone = TermKey(category: .spell, name: "Removed Spell")
        store.save(TermPreferences(pinned: [[gone], [Fixtures.fireball]]))
        let session = makeSession()
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.fireball])])
        session.unpin(.terms([Fixtures.fireball]))
        #expect(store.saved.pinned == [[gone]])
    }

    @Test func mutingRemovesTheTermStopsDetectionAndIsSaved() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.mute([Fixtures.fireball])
        #expect(session.feed.heard.isEmpty)
        #expect(session.isMuted(Fixtures.fireball))
        #expect(store.saved.muted == [Fixtures.fireball])
        #expect(session.muteToast?.message == "Muted Fireball (spell) for automatic detection.")

        session.handle(.finalized("Fireball again"))
        #expect(session.feed.heard.isEmpty)
        #expect(session.transcript.lines.last?.segment.highlights.isEmpty == true)

        session.handle(.finalized("Rules lawyer, fireball"))
        #expect(session.feed.heard.first?.origin == .asked)

        #expect(makeSession().isMuted(Fixtures.fireball))
    }

    @Test func undoBringsTheItemBackAndUnmutes() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.mute([Fixtures.fireball])
        session.undoMute()
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.isMuted(Fixtures.fireball) == false)
        #expect(store.saved.muted.isEmpty)
        #expect(session.muteToast == nil)
    }

    @Test func mutingSeveralTermsNamesThemAll() {
        let session = makeSession()
        session.mute([Fixtures.stunned, Fixtures.fireball])
        #expect(session.muteToast?.message == "Muted Stunned (condition) and Fireball (spell) for automatic detection.")
        session.mute([Fixtures.fireball])
        #expect(session.muteToast?.message == "Muted Stunned (condition) and Fireball (spell) for automatic detection.")
    }

    @Test func theMuteMessageLastsFiveSeconds() {
        let session = makeSession()
        session.mute([Fixtures.fireball])
        clock.advance(4.9)
        session.tick()
        #expect(session.muteToast != nil)
        clock.advance(0.1)
        session.tick()
        #expect(session.muteToast == nil)
    }

    @Test func clearingKeepsPinnedItems() {
        let session = makeSession()
        session.handle(.finalized("Fireball and stunned"))
        session.pin(.terms([Fixtures.stunned]))
        session.clearFeed()
        #expect(session.feed.heard.isEmpty)
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.stunned])])
    }

    @Test func theChimePlaysOnlyForFoundCommandsAndOnlyWhenEnabled() {
        var chimes = 0
        let session = makeSession { chimes += 1 }
        session.handle(.finalized("Fireball"))
        session.handle(.finalized("Rules lawyer, look up nothing at all"))
        #expect(chimes == 0)
        session.handle(.finalized("Rules lawyer, fireball"))
        #expect(chimes == 1)
        session.settings.chimeEnabled = false
        session.handle(.finalized("Rules lawyer, fireball"))
        #expect(chimes == 1)
    }

    @Test func turningOffVoiceCommandsIgnoresTheWakePhrase() {
        let session = makeSession()
        session.settings.commandsEnabled = false
        session.handle(.finalized("Rules lawyer, stunned"))
        #expect(session.feed.heard.first?.origin == .heard)
    }

    @Test func theResumeDelayComesFromSettings() {
        let session = makeSession()
        session.settings.resumeAfter = 60
        session.touch()
        clock.advance(59)
        session.tick()
        #expect(session.feed.isFrozen)
        clock.advance(1)
        session.tick()
        #expect(session.feed.isFrozen == false)
    }

    @Test func criticalHeatPausesListening() async {
        let session = makeSession()
        await session.performListeningAction()
        await eventually { session.listening.status == .listening }
        await session.updateDevice(DeviceConditions(thermal: .serious))
        #expect(session.listening.status == .listening)
        await session.updateDevice(DeviceConditions(thermal: .critical))
        #expect(session.listening.status == .paused)
        #expect(session.device.banners == [.tooHot])
    }

    @Test func titlesForListRows() {
        let session = makeSession()
        #expect(session.title(for: .terms([Fixtures.fireball])) == "Fireball")
        #expect(session.title(for: .terms([Fixtures.lightSpell, Fixtures.stunned])) == "Stunned / Light")
        #expect(session.title(for: .notFound("toll the dead")) == "Couldn't find “toll the dead”")
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "extra arguments at positions #3, #6 in call."

- [ ] **Step 3: Implement**

On launch the model restores pins through `FeedModel.pin` and hands the saved mutes to the `DetectionEngine`. Every pin, unpin, mute, and unmute saves immediately. The mute toast keeps the feed's `RemovedTerm` records so Undo can restore the exact items.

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
    public let library: ContentLibrary
    public var settings = ListeningSettings() {
        didSet { applySettings() }
    }
    private var preferences: TermPreferences
    @ObservationIgnored private var detector: DetectionEngine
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
        let at = now()
        for keys in preferences.pinned where !library.entries(for: keys).isEmpty {
            feed.pin(.terms(keys), displaySize: library.displaySize(for: keys), at: at)
        }
        applySettings()
        listening.onEvent = { [weak self] event in self?.handle(event) }
    }

    public func handle(_ event: TranscriptEvent) {
        switch event {
        case .volatile(let text):
            transcript.setVolatile(text)
        case .finalized(let text):
            let at = now()
            let segment = detector.process(text, at: at)
            for detection in segment.detections {
                feed.apply(detection, at: at)
            }
            transcript.append(segment, at: at)
            if settings.chimeEnabled, segment.detections.contains(where: { if case .asked = $0 { true } else { false } }) {
                chime()
            }
        }
    }

    /// Call about once a second: resumes a held feed after the idle period, drops old transcript lines,
    /// and hides the mute message after five seconds.
    public func tick() {
        let at = now()
        feed.tick(now: at)
        transcript.prune(now: at)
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
            transcript.setVolatile(nil)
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
            transcript.setVolatile(nil)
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

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep "Test run"`
Expected: 49 `LiveSession` tests and 4 `AppUI` tests pass. Run it five more times; it must pass every time. If a test fails only sometimes, stop and report it with the test's name. Don't retry until it passes, and don't loosen the test.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Add pins, mutes, and session settings"
```

### Task 5: Main screen views

**Files:**
- Delete: `Packages/RulesLawyerApp/Sources/AppUI/InterimFeedView.swift`
- Modify (full files below): `Theme.swift`, `MainScreen.swift`, `SettingsView.swift`, `ListeningIndicator.swift`, `AppRootView.swift` in `Packages/RulesLawyerApp/Sources/AppUI/`
- Create: `MarkdownView.swift`, `FeedListView.swift`, `ReaderView.swift`, `Overlays.swift`, `DeviceServices.swift` in the same folder

**Interfaces:**
- Produces:
  - New accessibility identifiers for the UI tests:
    - `feedRow.<title>` on every row, or on every name in a chip row.
    - `newTermsButton`, `clearFeedButton`, `readerPinButton`, `readerMuteButton`, `muteToast`, `undoMuteButton`, `listeningProblem`, and `banner.<kind>`.
  - The indicator's accessibility value: "Not listening", "Starting", "Listening", "Listening, feed held", or "Problem".
  - New `UserDefaults` keys: `voiceCommandEnabled` (default on), `chimeEnabled` (on), and `resumeAfterSeconds` (20).

Notes:
- **`TouchObserver`** adds a gesture recognizer to the window that never claims a touch. It reports touches that start inside the list and reader frame. SwiftUI gestures can't see touches that a `List` or `ScrollView` already handles, which is why it works at the window level.
- **`ItemReader`** recreates its `ScrollView` per term (`.id(entry.termKey)`), so each item opens at the top.
- **The list header** ("Feed" and Clear) sits outside the `List`. Sticky section headers drew over the scrolled rows.

- [ ] **Step 1: Remove the interim view**

Run: `git rm -q Packages/RulesLawyerApp/Sources/AppUI/InterimFeedView.swift`

- [ ] **Step 2: Update the theme**

`Theme.label(for:)` is replaced by `TermCategory.displayName` from Task 3.

**File: `Packages/RulesLawyerApp/Sources/AppUI/Theme.swift`**
```swift
import LiveSession
import RulesContent
import SwiftUI

enum Theme {
    static let gold = Color(red: 0.95, green: 0.75, blue: 0.25)

    static func color(for category: TermCategory) -> Color {
        switch category {
        case .condition: .orange
        case .spell: .purple
        case .action: .blue
        case .rule: .teal
        case .classFeature: .red
        case .speciesTrait: .green
        case .weapon: .cyan
        case .weaponProperty: .mint
        case .armor: .brown
        case .magicItem: .pink
        case .feat: .indigo
        case .other: .gray
        }
    }

    static func color(for indicator: IndicatorState) -> Color {
        switch indicator {
        case .off: .gray
        case .working: .green.opacity(0.45)
        case .listening: .green
        case .held: gold
        case .problem: .red
        }
    }
}

enum SettingsKey {
    static let showLiveTranscript = "showLiveTranscript"
    static let transcriptCollapsed = "transcriptStripCollapsed"
    static let voiceCommandEnabled = "voiceCommandEnabled"
    static let chimeEnabled = "chimeEnabled"
    static let resumeAfterSeconds = "resumeAfterSeconds"
}

/// The small uppercase category label on rows and in the reader.
struct CategoryTag: View {
    let category: TermCategory

    var body: some View {
        Text(category.displayName.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(Theme.color(for: category))
    }
}
```

- [ ] **Step 3: Add the Markdown view, the list, and the reader**

**File: `Packages/RulesLawyerApp/Sources/AppUI/MarkdownView.swift`**
```swift
import LiveSession
import SwiftUI

/// Renders an entry body: paragraphs, lists, and tables, with inline bold and italic.
struct MarkdownView: View {
    let blocks: [MarkdownBlock]

    init(_ body: String) {
        blocks = MarkdownBlocks.parse(body)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                view(for: block)
            }
        }
    }

    @ViewBuilder
    private func view(for block: MarkdownBlock) -> some View {
        switch block {
        case .paragraph(let text):
            Text(Self.inline(text))
        case .bullets(let items):
            list(items) { _ in "•" }
        case .numbered(let items):
            list(items) { "\($0 + 1)." }
        case .table(let header, let rows):
            ScrollView(.horizontal) {
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 8) {
                    GridRow {
                        ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                            Text(Self.inline(cell)).bold()
                        }
                    }
                    Divider()
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        GridRow {
                            ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                                Text(Self.inline(cell))
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
    }

    private func list(_ items: [String], marker: @escaping (Int) -> String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(marker(index)).foregroundStyle(.secondary)
                    Text(Self.inline(item))
                }
            }
        }
    }

    static func inline(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(text)
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/FeedListView.swift`**
```swift
import Feed
import LiveSession
import RulesContent
import SwiftUI

/// The left column: pinned items in pin order (marked with a pin), then heard items newest first, with chips grouped into rows.
struct FeedListView: View {
    let session: SessionModel
    @State private var confirmingClear = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Feed").font(.headline).foregroundStyle(.secondary)
                Spacer()
                if !session.feed.heard.isEmpty {
                    Button("Clear") { confirmingClear = true }
                        .accessibilityIdentifier("clearFeedButton")
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            TimelineView(.periodic(from: .now, by: 15)) { context in
                List {
                    Section {
                        ForEach(session.feed.pinned) { item in
                            FeedItemRow(session: session, item: item, now: context.date, isPinned: true)
                        }
                    }
                    Section {
                        ForEach(FeedRows.build(session.feed.heard)) { row in
                            switch row {
                            case .item(let item):
                                FeedItemRow(session: session, item: item, now: context.date, isPinned: false)
                            case .chipGroup(let items):
                                ChipGroupRow(session: session, items: items)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .overlay {
                    if session.feed.pinned.isEmpty, session.feed.heard.isEmpty {
                        ContentUnavailableView("Nothing heard yet", systemImage: "ear", description: Text("Terms you mention appear here."))
                    }
                }
            }
        }
        .accessibilityIdentifier("feedList")
        .confirmationDialog("Clear the feed?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Clear feed", role: .destructive) { session.clearFeed() }
        } message: {
            Text("Pinned items stay.")
        }
    }
}

private struct FeedItemRow: View {
    let session: SessionModel
    let item: FeedItem
    let now: Date
    let isPinned: Bool

    var body: some View {
        let title = session.title(for: item.id)
        Button { session.select(item.id) } label: {
            content(title: title)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(session.feed.selection == item.id ? Color.white.opacity(0.1) : Color.clear)
        .accessibilityIdentifier("feedRow.\(title)")
        .modifier(FeedItemActions(session: session, key: item.id))
    }

    @ViewBuilder
    private func content(title: String) -> some View {
        switch item.id {
        case .notFound:
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text("Asked").font(.caption.bold()).foregroundStyle(Theme.gold)
            }
        case .terms(let keys):
            if item.displaySize == .card {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        ForEach(Array(Set(keys.map(\.category))).sorted { $0.rawValue < $1.rawValue }, id: \.self) { CategoryTag(category: $0) }
                        Spacer()
                        trailing
                    }
                    Text(title).font(.title3.weight(.semibold))
                    if item.origin == .asked {
                        Text("Asked").font(.caption.bold()).foregroundStyle(Theme.gold)
                    }
                }
            } else {
                HStack {
                    Text(title).foregroundStyle(.secondary)
                    Spacer()
                    trailing
                }
            }
        }
    }

    @ViewBuilder
    private var trailing: some View {
        if isPinned {
            Image(systemName: "pin.fill").font(.caption).foregroundStyle(Theme.gold).accessibilityLabel("Pinned")
        } else {
            Text(RelativeTime.text(since: item.lastSurfacedAt, now: now)).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Chips heard within a minute of each other share one dimmed row. Each name opens its own item.
private struct ChipGroupRow: View {
    let session: SessionModel
    let items: [FeedItem]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 { Text("·").foregroundStyle(.tertiary) }
                let title = session.title(for: item.id)
                Button(title) { session.select(item.id) }
                    .buttonStyle(.plain)
                    .foregroundStyle(session.feed.selection == item.id ? .primary : .secondary)
                    .accessibilityIdentifier("feedRow.\(title)")
                    .contextMenu { FeedItemMenu(session: session, key: item.id) }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
}

/// Swipe right to pin, swipe left to mute, or long-press for both.
private struct FeedItemActions: ViewModifier {
    let session: SessionModel
    let key: FeedItemKey

    func body(content: Content) -> some View {
        if case .terms(let keys) = key {
            content
                .swipeActions(edge: .leading) {
                    Button(session.isPinned(key) ? "Unpin" : "Pin", systemImage: session.isPinned(key) ? "pin.slash" : "pin") {
                        session.isPinned(key) ? session.unpin(key) : session.pin(key)
                    }
                    .tint(Theme.gold)
                }
                .swipeActions(edge: .trailing) {
                    Button("Mute", systemImage: "speaker.slash") { session.mute(keys) }
                        .tint(.orange)
                }
                .contextMenu { FeedItemMenu(session: session, key: key) }
        } else {
            content
        }
    }
}

private struct FeedItemMenu: View {
    let session: SessionModel
    let key: FeedItemKey

    var body: some View {
        if case .terms(let keys) = key {
            Button(session.isPinned(key) ? "Unpin" : "Pin", systemImage: session.isPinned(key) ? "pin.slash" : "pin") {
                session.isPinned(key) ? session.unpin(key) : session.pin(key)
            }
            ForEach(session.library.readerEntries(for: keys)) { entry in
                Button(keys.count > 1 ? "Mute \(entry.labelWithCategory)" : "Mute", systemImage: "speaker.slash") {
                    session.mute([entry.termKey])
                }
            }
        }
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/ReaderView.swift`**
```swift
import Feed
import LiveSession
import RulesContent
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The right pane: the selected item, or a full explanation when listening can't work.
struct ReaderView: View {
    let session: SessionModel

    var body: some View {
        Group {
            if let problem = session.problem {
                ProblemView(session: session, problem: problem)
            } else {
                switch session.feed.selection {
                case .terms(let keys)?:
                    ItemReader(session: session, item: .terms(keys), entries: session.library.readerEntries(for: keys))
                case .notFound(let query)?:
                    ContentUnavailableView("Couldn't find “\(query)”", systemImage: "questionmark.circle", description: Text("No entry in your packs matches what was asked."))
                case nil:
                    ContentUnavailableView("Nothing open", systemImage: "book", description: Text("The newest term you mention opens here. Tap any item to read it."))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("reader")
    }
}

/// One feed item. An ambiguous item shows its first term and links to the others.
private struct ItemReader: View {
    let session: SessionModel
    let item: FeedItemKey
    let entries: [Entry]
    @State private var chosen: TermKey?

    var body: some View {
        let entry = entries.first { $0.termKey == chosen } ?? entries.first
        if let entry {
            ScrollView {
                EntryReader(session: session, item: item, entry: entry, others: entries.filter { $0.termKey != entry.termKey }) { chosen = $0 }
                    .padding(28)
                    .frame(maxWidth: 760, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(entry.termKey)
            .onChange(of: item) { chosen = nil }
        }
    }
}

private struct EntryReader: View {
    let session: SessionModel
    let item: FeedItemKey
    let entry: Entry
    let others: [Entry]
    let choose: (TermKey) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    CategoryTag(category: entry.category)
                    if let subtitle = entry.subtitle, subtitle != entry.category.displayName {
                        Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Text(entry.name).font(.largeTitle.bold())
            }

            HStack(spacing: 12) {
                let pinned = session.isPinned(item)
                Button(pinned ? "Unpin" : "Pin", systemImage: pinned ? "pin.slash" : "pin") {
                    pinned ? session.unpin(item) : session.pin(item)
                }
                .accessibilityIdentifier("readerPinButton")
                let muted = session.isMuted(entry.termKey)
                Button(muted ? "Unmute" : "Mute", systemImage: muted ? "speaker.wave.2" : "speaker.slash") {
                    muted ? session.unmute([entry.termKey]) : session.mute([entry.termKey])
                }
                .accessibilityIdentifier("readerMuteButton")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            if !others.isEmpty {
                HStack(spacing: 8) {
                    Text("Also heard as").foregroundStyle(.secondary)
                    ForEach(others) { other in
                        Button(other.labelWithCategory) { choose(other.termKey) }
                    }
                }
                .font(.subheadline)
            }

            if !entry.facts.isEmpty {
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                    ForEach(Array(entry.facts.enumerated()), id: \.offset) { _, fact in
                        GridRow {
                            Text(fact.label).foregroundStyle(.secondary)
                            Text(fact.value).fontWeight(.semibold)
                        }
                    }
                }
                .font(.title3)
            }

            MarkdownView(entry.body)
                .font(.title3)

            if let source = entry.source {
                Text(source).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

private struct ProblemView: View {
    let session: SessionModel
    let problem: ListeningProblem
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: problem == .microphoneDenied ? "mic.slash" : "icloud.and.arrow.down")
                .font(.system(size: 48))
                .foregroundStyle(.secondary)
            Text(problem.title).font(.title2.bold())
            Text(problem.message)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
            Button(problem.actionTitle) {
                switch problem {
                case .microphoneDenied:
                    #if canImport(UIKit)
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    #endif
                case .modelUnavailable:
                    Task { await session.performListeningAction() }
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(32)
        .accessibilityIdentifier("listeningProblem")
    }
}
```

- [ ] **Step 4: Add the overlays and the device services**

**File: `Packages/RulesLawyerApp/Sources/AppUI/Overlays.swift`**
```swift
import LiveSession
import SwiftUI

/// Battery and heat warnings under the top bar. They never block anything.
struct DeviceBannersView: View {
    let banners: [DeviceBanner]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(banners) { banner in
                HStack(spacing: 10) {
                    Image(systemName: banner == .lowBattery ? "battery.25" : "thermometer.high")
                    Text(banner.text)
                    Spacer()
                }
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(banner.isSevere ? Color.red.opacity(0.3) : Theme.gold.opacity(0.2))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("banner.\(banner.rawValue)")
            }
        }
    }
}

/// "Muted Help (action) for automatic detection. Undo"
struct MuteToastView: View {
    let toast: MuteToast
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Text(toast.message)
            Button("Undo", action: undo)
                .bold()
                .foregroundStyle(Theme.gold)
                .accessibilityIdentifier("undoMuteButton")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: Capsule())
        .padding(.bottom, 16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("muteToast")
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/DeviceServices.swift`**
```swift
import AudioToolbox
import Foundation
import LiveSession
#if canImport(UIKit)
import UIKit
#endif

/// The short sound when a voice command finds a term.
enum Chime {
    @MainActor static func play() {
        AudioServicesPlaySystemSound(1057)
    }
}

/// Feeds battery and heat changes to the session. Runs until cancelled.
@MainActor
enum DeviceMonitor {
    static func run(for session: SessionModel) async {
        #if canImport(UIKit)
        UIDevice.current.isBatteryMonitoringEnabled = true
        await session.updateDevice(current())
        async let level: Void = watch(UIDevice.batteryLevelDidChangeNotification, session)
        async let state: Void = watch(UIDevice.batteryStateDidChangeNotification, session)
        async let thermal: Void = watch(ProcessInfo.thermalStateDidChangeNotification, session)
        _ = await (level, state, thermal)
        #endif
    }

    #if canImport(UIKit)
    private static func watch(_ name: Notification.Name, _ session: SessionModel) async {
        for await _ in NotificationCenter.default.notifications(named: name).map({ _ in () }) {
            await session.updateDevice(current())
        }
    }

    private static func current() -> DeviceConditions {
        let device = UIDevice.current
        let thermal: ThermalLevel = switch ProcessInfo.processInfo.thermalState {
        case .nominal: .nominal
        case .fair: .fair
        case .serious: .serious
        case .critical: .critical
        @unknown default: .nominal
        }
        return DeviceConditions(
            batteryLevel: device.batteryLevel < 0 ? nil : Double(device.batteryLevel),
            isCharging: device.batteryState == .charging || device.batteryState == .full,
            thermal: thermal
        )
    }
    #endif
}

#if canImport(UIKit)
import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// Reports every touch that starts inside `region` (in window coordinates) without interfering with it.
/// SwiftUI gestures can't observe touches that a list or scroll view already handles, so this sits on the window.
struct TouchObserver: UIViewRepresentable {
    let region: CGRect
    let onTouch: () -> Void

    func makeUIView(context: Context) -> ObserverView {
        ObserverView()
    }

    func updateUIView(_ view: ObserverView, context: Context) {
        view.region = region
        view.onTouch = onTouch
    }

    final class ObserverView: UIView {
        var region: CGRect = .zero
        var onTouch: () -> Void = {}
        private var recognizer: TouchDownRecognizer?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if let recognizer {
                recognizer.view?.removeGestureRecognizer(recognizer)
                self.recognizer = nil
            }
            guard let window else { return }
            let recognizer = TouchDownRecognizer { [weak self] point in
                guard let self, self.region.contains(point) else { return }
                self.onTouch()
            }
            window.addGestureRecognizer(recognizer)
            self.recognizer = recognizer
        }
    }
}

final class TouchDownRecognizer: UIGestureRecognizer, UIGestureRecognizerDelegate {
    private let handler: (CGPoint) -> Void

    init(handler: @escaping (CGPoint) -> Void) {
        self.handler = handler
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first, let view {
            handler(touch.location(in: view))
        }
        state = .failed
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}
#endif
```

- [ ] **Step 5: Update the main screen, Settings, the indicator, and the root view**

**File: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
```swift
import Listening
import LiveSession
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct MainScreen: View {
    let session: SessionModel
    @AppStorage(SettingsKey.showLiveTranscript) private var showLiveTranscript = true
    @AppStorage(SettingsKey.voiceCommandEnabled) private var voiceCommandEnabled = true
    @AppStorage(SettingsKey.chimeEnabled) private var chimeEnabled = true
    @AppStorage(SettingsKey.resumeAfterSeconds) private var resumeAfterSeconds = 20
    @State private var showingSettings = false
    @State private var contentFrame = CGRect.zero

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            DeviceBannersView(banners: session.device.banners)
            GeometryReader { geometry in
                HStack(spacing: 0) {
                    FeedListView(session: session)
                        .frame(width: geometry.size.width * 0.36)
                    Divider()
                    ReaderView(session: session)
                }
            }
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { contentFrame = $0 }
            .overlay(alignment: .bottom) {
                if let toast = session.muteToast {
                    MuteToastView(toast: toast) { session.undoMute() }
                }
            }
            .animation(.default, value: session.muteToast)
            if showLiveTranscript {
                TranscriptStripView(session: session)
            }
        }
        #if canImport(UIKit)
        .background { TouchObserver(region: contentFrame) { session.touch() } }
        #endif
        .sheet(isPresented: $showingSettings) { SettingsView(session: session) }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                session.tick()
            }
        }
        .task { await AudioSessionMonitor.run(for: session.listening) }
        .task { await DeviceMonitor.run(for: session) }
        .onChange(of: settings, initial: true) { _, settings in
            session.settings = settings
        }
        .onChange(of: session.listening.isActive, initial: true) { _, active in
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = active
            #endif
        }
    }

    private var settings: ListeningSettings {
        ListeningSettings(commandsEnabled: voiceCommandEnabled, chimeEnabled: chimeEnabled, resumeAfter: TimeInterval(resumeAfterSeconds))
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Text("Rules Lawyer").font(.title2.bold())
            ListeningIndicator(session: session)
            Spacer()
            if session.feed.newCount > 0 {
                Button("↑ \(session.feed.newCount) new") { session.showNew() }
                    .buttonStyle(.bordered)
                    .tint(Theme.gold)
                    .accessibilityIdentifier("newTermsButton")
            }
            Button(ListeningAction(status: session.listening.status).title) {
                Task { await session.performListeningAction() }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("listeningButton")
            Button { showingSettings = true } label: {
                Image(systemName: "gearshape").imageScale(.large)
            }
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("settingsButton")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/SettingsView.swift`**
```swift
import LiveSession
import SwiftUI

/// The Listening section of Settings. The other sections arrive with the settings step.
struct SettingsView: View {
    let session: SessionModel
    @AppStorage(SettingsKey.showLiveTranscript) private var showLiveTranscript = true
    @AppStorage(SettingsKey.voiceCommandEnabled) private var voiceCommandEnabled = true
    @AppStorage(SettingsKey.chimeEnabled) private var chimeEnabled = true
    @AppStorage(SettingsKey.resumeAfterSeconds) private var resumeAfterSeconds = 20
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Listening") {
                    Toggle("Voice command (“Rules Lawyer, …”)", isOn: $voiceCommandEnabled)
                        .accessibilityIdentifier("voiceCommandToggle")
                    Toggle("Chime when a command finds a term", isOn: $chimeEnabled)
                        .disabled(!voiceCommandEnabled)
                        .accessibilityIdentifier("chimeToggle")
                    Picker("Resume the feed after", selection: $resumeAfterSeconds) {
                        ForEach([10, 20, 30, 60], id: \.self) { Text("\($0) seconds").tag($0) }
                    }
                    .accessibilityIdentifier("resumeAfterPicker")
                    Toggle("Show live transcript", isOn: $showLiveTranscript)
                        .accessibilityIdentifier("showLiveTranscriptToggle")
                    LabeledContent("Transcription engine", value: session.engineKind.displayName)
                    LabeledContent("Language", value: session.listening.info?.localeName ?? "Shown once listening starts")
                    LabeledContent("Input", value: session.listening.info?.inputName ?? "Shown once listening starts")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/ListeningIndicator.swift`**
```swift
import Listening
import LiveSession
import SwiftUI

/// The dot in the top bar. Tapping it shows which engine, language, and microphone are in use.
struct ListeningIndicator: View {
    let session: SessionModel
    @State private var showingDetails = false

    var body: some View {
        Button { showingDetails = true } label: {
            Circle()
                .fill(Theme.color(for: session.indicator))
                .frame(width: 12, height: 12)
                .padding(10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Listening details")
        .accessibilityValue(Self.spokenState(session.indicator))
        .accessibilityIdentifier("listeningIndicator")
        .popover(isPresented: $showingDetails) {
            EngineDetails(session: session)
                .padding()
                .frame(minWidth: 280)
        }
    }
}

extension ListeningIndicator {
    static func spokenState(_ state: IndicatorState) -> String {
        switch state {
        case .off: "Not listening"
        case .working: "Starting"
        case .listening: "Listening"
        case .held: "Listening, feed held"
        case .problem: "Problem"
        }
    }
}

struct EngineDetails: View {
    let session: SessionModel

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
            row("Transcription", session.engineKind.displayName)
            row("Language", session.listening.info?.localeName ?? "Shown once listening starts")
            row("Input", session.listening.info?.inputName ?? "Shown once listening starts")
            if let message = session.statusMessage {
                row("Status", message)
            }
        }
        .accessibilityIdentifier("engineDetails")
    }

    private func row(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label).foregroundStyle(.secondary)
            Text(value)
        }
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/AppUI/AppRootView.swift`**
```swift
import Foundation
import Listening
import LiveSession
import SwiftUI

/// The app's whole window. Launch with `-demo` to replay `DemoScript` instead of using the microphone.
public struct AppRootView: View {
    @State private var launch = AppLaunch.make(arguments: ProcessInfo.processInfo.arguments, bundle: .main)

    public init() {}

    public var body: some View {
        Group {
            switch launch {
            case .success(let session):
                MainScreen(session: session)
            case .failure(let error):
                ContentUnavailableView("Rules couldn't be loaded", systemImage: "exclamationmark.triangle", description: Text(String(describing: error)))
            }
        }
        .preferredColorScheme(.dark)
    }
}

@MainActor
enum AppLaunch {
    static func make(arguments: [String], bundle: Bundle) -> Result<SessionModel, any Error> {
        Result {
            guard let url = bundle.url(forResource: "srd-5.1", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: "srd-5.1.json"])
            }
            let library = try ContentLibrary.bundled(at: url)
            let engine: any TranscriptionEngine
            if arguments.contains("-demo") {
                let fast = arguments.contains("-demoFast")
                engine = ScriptedEngine(lines: DemoScript.lines, wordDelay: .milliseconds(fast ? 40 : 250), linePause: .seconds(fast ? 0.3 : 2))
            } else {
                engine = AppleSpeechEngine.preferred(contextualStrings: SpeechHints.contextualStrings)
            }
            return SessionModel(library: library, engine: engine, preferences: preferencesStore(arguments: arguments), chime: Chime.play)
        }
    }

    /// Demo runs keep their pins and mutes in a separate file so they never touch the real ones.
    /// `-resetPreferences` starts that file empty.
    static func preferencesStore(arguments: [String]) -> FileTermPreferencesStore {
        guard arguments.contains("-demo") else { return .standard() }
        let url = FileManager.default.temporaryDirectory.appending(path: "RulesLawyerDemo/preferences.json")
        if arguments.contains("-resetPreferences") {
            try? FileManager.default.removeItem(at: url)
        }
        return FileTermPreferencesStore(url: url)
    }
}
```

- [ ] **Step 6: Run the tests and build for iOS**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep "Test run"`
Expected: 49 `LiveSession` tests and 4 `AppUI` tests pass.

Run: `(cd Packages/RulesLawyerApp && xcodebuild -scheme RulesLawyerApp-Package -destination 'generic/platform=iOS' build 2>&1 | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)")`
Expected: only "** BUILD SUCCEEDED **".

- [ ] **Step 7: Commit**

```bash
git add -A Packages/RulesLawyerApp
git commit -m "Add main screen list and reader"
```

### Task 6: Main screen UI tests

**Files:**
- Create: `App/RulesLawyerUITests/MainScreenUITests.swift`

- [ ] **Step 1: Add the tests**

The swipe buttons are found through `app.collectionViews` because the reader has its own Pin and Mute buttons.

**File: `App/RulesLawyerUITests/MainScreenUITests.swift`**
```swift
import XCTest

final class MainScreenUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launchListening(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-resetPreferences"] + extraArguments
        app.launch()
        app.buttons["listeningButton"].tap()
        return app
    }

    @MainActor
    func testTouchingTheReaderHoldsTheFeedUntilNewIsTapped() {
        let app = launchListening()
        XCTAssertTrue(app.buttons["feedRow.Longsword"].waitForExistence(timeout: 20))

        let indicator = app.buttons["listeningIndicator"]
        XCTAssertEqual(indicator.value as? String, "Listening")
        app.descendants(matching: .any)["reader"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
        XCTAssertEqual(indicator.value as? String, "Listening, feed held")

        let newTerms = app.buttons["newTermsButton"]
        XCTAssertTrue(newTerms.waitForExistence(timeout: 20))
        newTerms.tap()
        XCTAssertEqual(indicator.value as? String, "Listening")
    }

    @MainActor
    func testMutingFromTheListCanBeUndone() {
        let app = launchListening()
        let row = app.buttons["feedRow.Fireball"]
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        app.buttons["listeningButton"].tap()

        row.swipeLeft()
        app.collectionViews.buttons["Mute"].tap()
        XCTAssertTrue(app.staticTexts["Muted Fireball (spell) for automatic detection."].waitForExistence(timeout: 2))
        XCTAssertFalse(row.exists)

        app.buttons["undoMuteButton"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 2))
    }

    @MainActor
    func testPinsSurviveARelaunch() {
        let app = launchListening()
        let row = app.buttons["feedRow.Fireball"]
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        app.buttons["listeningButton"].tap()

        row.swipeRight()
        app.collectionViews.buttons["Pin"].tap()
        XCTAssertTrue(waitForPinned(row))

        app.terminate()
        app.launchArguments = ["-demo"]
        app.launch()
        XCTAssertTrue(waitForPinned(app.buttons["feedRow.Fireball"]))
        XCTAssertEqual(app.buttons["listeningButton"].label, "Start listening")
    }

    /// Pinned rows show a pin icon labeled "Pinned", which becomes part of the row's label.
    @MainActor
    private func waitForPinned(_ row: XCUIElement) -> Bool {
        let pinned = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS 'Pinned'"), object: row)
        return XCTWaiter().wait(for: [pinned], timeout: 5) == .completed
    }
}
```

- [ ] **Step 2: Run all UI tests in the iPad simulator**

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -derivedDataPath /tmp/rules-lawyer-dd test 2>&1 | grep -E "error:|warning:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)"`
Expected: 5 test cases pass (2 in `LiveStripUITests`, 3 in `MainScreenUITests`), then "TEST SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found." Run it a second time; it must pass again.

- [ ] **Step 3: Look at the demo**

```bash
xcrun simctl boot "iPad Pro 13-inch (M5)" 2>/dev/null; xcrun simctl bootstatus "iPad Pro 13-inch (M5)" -b
xcrun simctl install booted /tmp/rules-lawyer-dd/Build/Products/Debug-iphonesimulator/RulesLawyer.app
xcrun simctl launch booted com.matthewdick.ruleslawyer -demo -resetPreferences
sleep 3 && xcrun simctl io booted screenshot /tmp/rules-lawyer-main-idle.png
```

Expected:
- The left column shows a "Feed" header and "Nothing heard yet".
- The right pane says "Nothing open".
- The strip says "Not listening. Tap Start listening."

Include the screenshot path in your report.

- [ ] **Step 4: Commit**

```bash
git add App/RulesLawyerUITests
git commit -m "Add main screen UI tests"
```

### Task 7: Check on the iPad (owner, by hand)

An agent can't do this task. Agents executing this plan stop after Task 6 and report.

Build and run on the iPad as in Task 8 of the listening plan, then go through this list:

- [ ] Start listening and say "I cast fireball." Fireball appears at the top of the list with "just now" and opens in the reader.
- [ ] Say a chip term ("I'll take the dodge action"). It appears as a dimmed row and doesn't take over the reader.
- [ ] Scroll the reader while talking. The dot turns gold, the list stops moving, and "↑ N new" appears. Tap it, and the list catches up.
- [ ] Touch the reader, then wait 20 seconds without touching. The feed resumes on its own. Settings → "Resume the feed after" changes the wait.
- [ ] Tap Start, Pause, or Settings. The dot does not turn gold.
- [ ] Swipe a row right to pin it. Force-quit the app and reopen it: the pinned row is still first, with a pin icon.
- [ ] Swipe "Dash" left to mute it. The toast appears. Say "dash": nothing is highlighted and no row appears. Undo, or the reader's Unmute after "Rules lawyer, what does dash do?", restores it. A mute survives a force-quit.
- [ ] "Rules lawyer, look up fireball" opens Fireball even while the feed is held, and a short chime plays. Settings → turn the chime off: silent. Turn Voice command off: "Rules lawyer" is ignored.
- [ ] Open a spell with a table (for example Animate Objects) and an ambiguous item (Grapple / Grappled, with "Also heard as").
- [ ] Rotate to portrait: the list and reader stay side by side.
- [ ] Settings app → Accessibility → Display & Text Size → Larger Text: the reader text grows.
- [ ] Settings app → Privacy & Security → Microphone → turn off Rules Lawyer, then tap Start listening. The reader explains, and "Open Settings" goes to the app's settings page.
- [ ] Clear (above the list) asks first, then removes everything except pinned items.
- [ ] Unplug the iPad below 20% battery: the banner appears, and goes away when it's plugged in.

## Deferred to later steps

| Item | Step |
|---|---|
| Search field and search results | 4 |
| Pack switcher for name collisions | 4 (needs a second pack) |
| Moving `preferences.json` into the pack database | 4 |
| Muted-terms manager | 6 |
| "Add manually" and "Fill with AI" on "Couldn't find" items | 7 and 8 |
| App icon, privacy manifest | 9 |
