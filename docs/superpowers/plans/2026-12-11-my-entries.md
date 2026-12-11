# My Entries and the Entry Form Implementation Plan (7a)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the table add the terms their packs don't have, right where they notice they're missing:
- **New term…** on the strip's selection bar, beside **Treat as…**. The selection becomes the name, and what was heard is saved as a correction so it lights up next time.
- **An empty search, Treat as… with no results, and the "Couldn't find" card** each offer to add what was searched for or asked about.
- **Settings → Content → My Entries** lists the user's entries: add, edit (including renaming), and swipe to delete, with Undo.
- **Every entry is saved into My Entries,** an editable pack that sits above every other pack, written in the published pack format and validated like an import.

**Architecture:**
- **`RulesContent`** (in `Packages/RulesLawyerCore`): `PackWriter` encodes a pack in the published file format, and `EntryID` makes ids from names.
- **`PackStore`:**
  - A `v4-my-entries` migration adds `pack.isEditable`.
  - `MyEntriesStorage.swift` creates, reads, and saves My Entries, and moves a term's corrections, mute, and pins after a rename.
  - Imports go directly below My Entries, and My Entries can't be deleted or imported over.
- **`LiveSession`:**
  - `EntryEditor` holds the form's draft and every rule about it: prefills, when it can save, duplicates, notes, the correction offer, and the heard-text checkbox. It's tested without UI.
  - `PackManager` saves, deletes, and restores entries, and owns the confirmation toast.
  - `SessionModel` can hold the feed while the form is open, reload moved preferences, and show a saved term.
  - Automatic display size uses the everyday-word list.
- **`AppUI`:** the entry form, the toast, **New term…** on the strip, the other entry points, and Settings → My Entries.
- **No Xcode project file changes.** The new UI test file joins its target through the synchronized folder.

**Tech Stack:** Swift 6.4 (Xcode 27.2), SwiftUI, GRDB 7.12.1 (SQLite), Observation, Swift Testing, XCTest UI tests.

**Depends on:** the [corrections plan](2026-12-10-corrections.md) and the [corrections follow-ups plan](2026-12-11-corrections-follow-ups.md), merged to `main` (`75e4879`), and the My Entries spec commits `fe34795` and `cec06b6`. This plan modifies files from the [pack storage and search plan](2026-12-09-pack-storage-and-search.md) (`PackDatabase`, `PackManager`, `ContentLibrary`, `AppRootView`, `SearchViews`, `SettingsView`), the [main screen plan](2026-12-09-main-screen.md) (`FeedListView`, `ReaderView`, `MainScreen`), and the corrections plans (`SessionModel`, `CorrectionCheck`, `CorrectionViews`, `TranscriptStripView`).

**Verified:**
- Every block in this plan was applied to a fresh copy of `main` at `cec06b6`, then built and tested task by task with Xcode 27.2. The intermediate test counts are the ones listed below. A script then re-applied every block in this document to another fresh copy and compared the result with the verified tree: they're identical.
- Final results: `RulesLawyerCore` has 76 `TermMatcher`, 27 `RulesContent`, and 51 `Feed` tests; `Listening` has 18; `PackStore` has 47; `RulesLawyerApp` has 139 `LiveSession` and 8 `AppUI` tests. All pass. The iOS build has only the allowed AppIntents warning.
- All 18 UI tests pass on the iPad Pro 13-inch (M5) simulator (iOS 27.2), twice in a row.
- A mutation check: without the term-data move in `PackManager.save`, the rename test fails.
- Not verifiable in the simulator: real speech, and how the form feels with a finger and the on-screen keyboard. Task 8 covers those by hand.
- Last verified 2026-12-11.

**Spec:** [My Entries](../specs/2026-12-11-my-entries-design.md), part 7a: the [shared foundations](../specs/2026-12-11-my-entries-design.md#shared-foundations-built-in-7a) and [7a. My Entries and the form](../specs/2026-12-11-my-entries-design.md#7a-my-entries-and-the-form). The form's fields and the heard-text checkbox come from [adding terms](../specs/2026-12-10-adding-terms-design.md).

**Changes from the spec,** made while building this plan. The spec was updated to match:
- **Where the form came from:** `.treatAsEmpty` is folded into `.strip`, because both start from the strip selection and behave the same. `.editing` carries the entry, not just its id. The origin lives on `EntryEditor`, not on the draft.
- **`duplicateInMyEntries` is `duplicate`,** and `canSave` is false while there's a duplicate.
- **Undo is `PackManager.undoDelete()`.** It puts back the entry the toast holds, unless an entry with its id or term was added since. Deleting shows "Deleted Toll the Dead from My Entries." with **Undo**.
- **Toast messages end with a period.** Saving while My Entries is off also ends the strip selection.
- **Preferences reload only after a move:** `SessionModel.reloadPreferences()` runs when a rename moved term data.
- **The feed hold is `SessionModel.holdsFeed`.** The form sets it on appear and clears it on disappear.
- **Category is picked from a pushed list** that returns to the form on a tap. In the simulator, a menu picker inside the form sheet didn't take the tapped option in UI tests, and the system's navigation-link picker doesn't return to the form after a pick. Display size is a segmented control.
- **Aliases are typed one per line** in a multi-line field.
- **My Entries is created at launch,** by `AppLaunch` calling `createMyEntriesIfNeeded()` after installing the built-in pack, not by the migration. That keeps existing tests that list packs unchanged.
- **The "Couldn't find" prefill is lowercase:** "toll the dead", from the parsed request's tokens. The user fixes capitals in the form.
- **Shared wording:** `CorrectionCheck.isCommon` and `CorrectionCheck.commonWordsMessage` are static, so the heard-text warning matches the correction warning. `EverydayWords.words` is public, so `ContentLibrary` can pass the list to `DisplaySizeResolver`.
- **New errors:** `PackStoreError.myEntries(id:)` (deleting or importing over My Entries) and `PackStoreError.noMyEntries` (saving before it exists).

## Global Constraints

- **My Entries:**
  - Exactly one pack has `isEditable` true. Its id is `local.my-entries.<uuid>`, made once per device. Its name is "My Entries", its ruleset is `5e-2014`, and it starts at version 1 with no entries, above every other pack.
  - Every save raises its version by one, encodes the pack with `PackWriter`, validates the bytes with `PackValidator`, and stores the result in one write transaction. An invalid entry throws and saves nothing.
  - It can't be deleted, and a file with its id can't be imported. Turning it off and reordering it work like any pack.
  - A newly imported pack goes directly below it. The built-in pack still goes to the bottom on first install.
- **Ids:** an entry's id is made from its name when it's first saved and never changes, even on rename.
- **A rename or a new category** moves the old term's corrections, mute, and pins to the new term, unless another pack still has the old term.
- **Deleting an entry** keeps its corrections, mute, and pins, because they belong to the term.
- **Automatic display size:** a one-word name in the everyday-word list is a chip; anything else is a card.
- **The form:**
  - Name, category, and text are required. Everything else is under **More details**.
  - Listening continues while it's open, and the feed stays held until it closes.
  - **Cancel** asks "Discard this entry?" when anything changed, and swiping the sheet down is blocked then.
- **Privacy:** the heard-text correction stores only the normalized phrase, as corrections already do.
- **Out of scope:**
  - Browsing a pack's entries and **Edit** on another pack's entry (7b).
  - Export and Share (7c).
  - A Markdown preview of the text, and Fill with Claude (step 8).
- **This plan modifies `Packages/RulesLawyerCore`, `Packages/PackStore`, `Packages/RulesLawyerApp`, and `App/RulesLawyerUITests`.** Don't modify `Packages/Listening`, `content/`, or the Xcode project file. If something there seems wrong, stop and report.
- **File blocks** give a file's complete contents. **Edit blocks** replace the text under "Replace", which appears exactly once in the file, with the text under "With". Apply a file's Edit blocks in the order given. If the text isn't found exactly once, stop and report.
- Commit messages: imperative mood, subject under 50 characters, no trailers.
- **Swift Testing gotcha:** `#require` and `#expect` can't wrap a call to a `mutating` method. Store the result in a `let` first.

## File Structure

| Path | Task | Responsibility |
|---|---|---|
| `Packages/RulesLawyerCore/Sources/RulesContent/PackWriter.swift` | 1 | Encodes a pack in the published format |
| `Packages/RulesLawyerCore/Sources/RulesContent/EntryID.swift` | 1 | Ids from names |
| `Packages/PackStore/Sources/PackStore/PackDatabase.swift` | 2 | `v4-my-entries`, `isEditable`, guards, and import priority |
| `Packages/PackStore/Sources/PackStore/MyEntriesStorage.swift` | 2, 3 | Create, read, and save My Entries; move a term's data |
| `Sources/LiveSession/CorrectionCheck.swift` | 3 | Shared common-word check and message |
| `Sources/LiveSession/EntryEditor.swift` | 3 | The form's draft and rules |
| `Sources/LiveSession/EverydayWords.swift` | 4 | `words` is public |
| `Sources/LiveSession/ContentLibrary.swift` | 4 | Automatic display size uses the everyday-word list |
| `Sources/LiveSession/SessionModel.swift` | 4 | Feed hold, preference reload, showing a saved term |
| `Sources/LiveSession/PackManager.swift` | 2, 4 | Rejections, then save, delete, Undo, and the toast |
| `Sources/AppUI/EntryFormView.swift` | 5, 6 | The form, the category list, and the toast |
| `Sources/AppUI/TranscriptStripView.swift` | 5 | **New term…** |
| `Sources/AppUI/MainScreen.swift` | 5, 6 | Presents the form and the toast, and chains the picker and the form |
| `Sources/AppUI/CorrectionViews.swift` | 5, 6 | The picker can open on a term, and offers **New term** with no results |
| `Sources/AppUI/AppRootView.swift` | 5 | Creates My Entries at launch |
| `Sources/AppUI/PackViews.swift` | 5 | No swipe-to-delete for My Entries |
| `Sources/AppUI/SearchViews.swift`, `FeedListView.swift`, `ReaderView.swift` | 6 | **Add** where nothing was found |
| `Sources/AppUI/MyEntriesListView.swift`, `SettingsView.swift` | 6 | Settings → My Entries |
| `Sources/LiveSession/DemoScript.swift` | 6 | Doc comment: the UI tests that rely on its wording |
| `App/RulesLawyerUITests/EntriesUITests.swift` | 5, 6 | Four entry-point UI tests |

`Sources/…` and `Tests/…` paths without a package are relative to `Packages/RulesLawyerApp/`. Commands run from the repository root.

---

### Task 1: Write packs and make entry ids

**Files:**
- Create: `Packages/RulesLawyerCore/Sources/RulesContent/PackWriter.swift`, `Packages/RulesLawyerCore/Sources/RulesContent/EntryID.swift`
- Test: `Packages/RulesLawyerCore/Tests/RulesContentTests/PackWriterTests.swift`, `Packages/RulesLawyerCore/Tests/RulesContentTests/EntryIDTests.swift`

**Interfaces:**
- Consumes: `Pack`, `Entry`, and `PackValidator` (their `Codable` conformances already write the published format), and `Normalizer.tokens`.
- Produces:
  - `PackWriter.encode(_ pack: Pack) throws -> Data`: pretty-printed, sorted keys, unescaped slashes. Absent optional fields are left out.
  - `EntryID.make(from name: String, existing: Set<String>) -> String`: the name's normalized tokens joined with hyphens, or "entry" if there are none, with `-2`, `-3`, … when taken.

- [ ] **Step 1: Confirm the starting point**

Run: `git log --oneline -1 && for p in RulesLawyerCore PackStore Listening RulesLawyerApp; do swift test --package-path Packages/$p 2>&1 | grep -E "Test run with|error:"; done`
Expected: `main` at `cec06b6` or later. `RulesLawyerCore` has 76, 21, and 51 tests; `PackStore` 38; `Listening` 18; `RulesLawyerApp` 112 and 8. All pass. Otherwise, stop and report.

- [ ] **Step 2: Write the failing tests**

**File: `Packages/RulesLawyerCore/Tests/RulesContentTests/PackWriterTests.swift`**
```swift
import Foundation
import Testing
@testable import RulesContent

@Suite struct PackWriterTests {
    static let pack = Pack(id: "local.my-entries.abc", name: "My Entries", author: "Matt", version: 3, ruleset: "5e-2014", entries: [
        Entry(
            id: "toll-the-dead",
            name: "Toll the Dead",
            category: .spell,
            body: "You point at one creature.\n\n**Damage:** 1d8 necrotic.",
            subtitle: "Necromancy cantrip",
            aliases: ["tol the dead"],
            displaySize: .card,
            facts: [Fact(label: "Range", value: "60 feet")],
            source: "Xanathar's Guide to Everything"
        ),
        Entry(id: "steady-hands", name: "Steady Hands", category: .feat, body: "You don't drop things."),
    ])

    @Test func aWrittenPackReadsBackTheSame() throws {
        let data = try PackWriter.encode(Self.pack)
        #expect(try PackValidator.validate(data).get() == Self.pack)
    }

    @Test func itWritesThePublishedFormatAndLeavesOutAbsentFields() throws {
        let data = try PackWriter.encode(Self.pack)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["format"] as? String == "rules-lawyer-pack")
        #expect(json["schemaVersion"] as? Int == 1)
        #expect(json["license"] == nil)
        let entries = try #require(json["entries"] as? [[String: Any]])
        #expect(Set(entries[1].keys) == ["id", "name", "category", "body", "aliases", "facts"])
    }

    @Test func theSamePackAlwaysGivesTheSameBytes() throws {
        #expect(try PackWriter.encode(Self.pack) == PackWriter.encode(Self.pack))
    }
}
```

**File: `Packages/RulesLawyerCore/Tests/RulesContentTests/EntryIDTests.swift`**
```swift
import Testing
@testable import RulesContent

@Suite struct EntryIDTests {
    @Test func anIDIsTheNameInLowercaseWithHyphens() {
        #expect(EntryID.make(from: "Toll the Dead", existing: []) == "toll-the-dead")
        #expect(EntryID.make(from: "Melf's Acid Arrow", existing: []) == "melfs-acid-arrow")
        #expect(EntryID.make(from: "  Élan: Vital! ", existing: []) == "elan-vital")
    }

    @Test func aTakenIDGetsTheFirstFreeNumber() {
        #expect(EntryID.make(from: "Toll the Dead", existing: ["toll-the-dead"]) == "toll-the-dead-2")
        #expect(EntryID.make(from: "Toll the Dead", existing: ["toll-the-dead", "toll-the-dead-2"]) == "toll-the-dead-3")
    }

    @Test func aNameWithoutLettersOrDigitsIsCalledEntry() {
        #expect(EntryID.make(from: "?!", existing: []) == "entry")
        #expect(EntryID.make(from: "", existing: ["entry"]) == "entry-2")
    }
}
```

- [ ] **Step 3: Run the tests to see them fail**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep -E "Test run with|error:"`
Expected: the build fails with "cannot find 'PackWriter' in scope" and "cannot find 'EntryID' in scope".

- [ ] **Step 4: Implement**

**File: `Packages/RulesLawyerCore/Sources/RulesContent/PackWriter.swift`**
```swift
import Foundation

/// Writes a pack in the published file format, which `PackValidator` reads back.
public enum PackWriter {
    /// Pretty-printed with sorted keys, so the same pack always gives the same bytes. Absent optional fields are left out.
    public static func encode(_ pack: Pack) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(pack)
    }
}
```

**File: `Packages/RulesLawyerCore/Sources/RulesContent/EntryID.swift`**
```swift
/// Ids for entries made in the app. An id is made once, when the entry is first saved, and never changes.
public enum EntryID {
    /// "Toll the Dead" becomes "toll-the-dead"; if that's taken, "toll-the-dead-2", then "-3", and so on.
    /// A name with no letters or digits becomes "entry".
    public static func make(from name: String, existing: Set<String>) -> String {
        let tokens = Normalizer.tokens(name)
        let base = tokens.isEmpty ? "entry" : tokens.joined(separator: "-")
        guard existing.contains(base) else { return base }
        var suffix = 2
        while existing.contains("\(base)-\(suffix)") { suffix += 1 }
        return "\(base)-\(suffix)"
    }
}
```

- [ ] **Step 5: Run the tests to see them pass**

Run: `swift test --package-path Packages/RulesLawyerCore 2>&1 | grep -E "Test run with|error:"`
Expected: 27 `RulesContent` tests (was 21), 76 `TermMatcher`, and 51 `Feed` tests pass.

- [ ] **Step 6: Commit**

```bash
git add Packages/RulesLawyerCore
git commit -m "Add a pack writer and entry ids"
```

---

### Task 2: Store My Entries in the pack database

**Files:**
- Modify: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`
- Create: `Packages/PackStore/Sources/PackStore/MyEntriesStorage.swift`
- Modify: `Sources/LiveSession/PackManager.swift`
- Test: `Packages/PackStore/Tests/PackStoreTests/MyEntriesStorageTests.swift`, `Packages/PackStore/Tests/PackStoreTests/PackDatabaseTests.swift`, `Tests/LiveSessionTests/PackManagerTests.swift`

**Interfaces:**
- Consumes: Task 1's `PackWriter`; `PackValidator`; the existing `correction`, `mute`, and `pin` tables.
- Produces:
  - `InstalledPack.isEditable: Bool`, after `isBuiltIn` in the memberwise initializer.
  - `ImportCheck.myEntriesID`, `PackStoreError.myEntries(id:)`, and `PackStoreError.noMyEntries`.
  - The `v4-my-entries` migration: `pack.isEditable`, boolean, not null, default false.
  - `public struct MyEntries: Equatable, Sendable` with `id`, `version`, `isEnabled`, and `entries`.
  - `PackDatabase.myEntriesName` ("My Entries"), `createMyEntriesIfNeeded(id:) throws -> String` (discardable), `myEntries() throws -> MyEntries?`, `saveMyEntries(_ entries: [Entry]) throws`, and `moveTermData(from: TermKey, to: TermKey) throws`.
  - `PackDatabase.entries(packID:in:)` and `PackDatabase.store(_:isBuiltIn:contentHash:in:)` become internal (were private), for `MyEntriesStorage.swift`.
  - `PackManager` rejects an import of My Entries' id with "This file is an export of your own My Entries.", and a delete with "My Entries can't be deleted. Turn it off instead."

- [ ] **Step 1: Write the failing tests**

**File: `Packages/PackStore/Tests/PackStoreTests/MyEntriesStorageTests.swift`**
```swift
import Foundation
import RulesContent
import Testing
@testable import PackStore

@Suite struct MyEntriesStorageTests {
    let database = try! PackDatabase.inMemory()
    let grappled = TermKey(category: .condition, name: "Grappled")
    let held = TermKey(category: .condition, name: "Held")
    let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)

    @Test func myEntriesIsCreatedOnceEmptyAndOnTop() throws {
        try database.installBuiltIn(Fixtures.data(Fixtures.pack("srd", entries: [Fixtures.grappled])))
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.tollTheDead]))
        let id = try database.createMyEntriesIfNeeded(id: "local.my-entries.a")
        #expect(try database.createMyEntriesIfNeeded(id: "local.my-entries.b") == id)

        let packs = try database.installedPacks()
        #expect(packs.map(\.id) == ["local.my-entries.a", "homebrew", "srd"])
        #expect(packs[0] == InstalledPack(id: id, name: "My Entries", author: nil, version: 1, license: nil, isBuiltIn: false, isEditable: true, isEnabled: true, entryCount: 0))
        #expect(try database.myEntries() == MyEntries(id: id, version: 1, isEnabled: true, entries: []))
    }

    @Test func aSaveReadsBackAndRaisesTheVersion() throws {
        let id = try database.createMyEntriesIfNeeded()
        try database.saveMyEntries([Fixtures.tollTheDead, Fixtures.fireball])
        #expect(try database.myEntries() == MyEntries(id: id, version: 2, isEnabled: true, entries: [Fixtures.tollTheDead, Fixtures.fireball]))
        try database.saveMyEntries([Fixtures.fireball])
        #expect(try database.myEntries()?.version == 3)
        #expect(try database.enabledPacks().first?.entries == [Fixtures.fireball])
    }

    @Test func savingKeepsMyEntriesPlaceAndEnabledState() throws {
        try database.install(Fixtures.pack("homebrew", entries: []))
        let id = try database.createMyEntriesIfNeeded()
        try database.reorder(["homebrew", id])
        try database.setEnabled(false, packID: id)
        try database.saveMyEntries([Fixtures.tollTheDead])
        let packs = try database.installedPacks()
        #expect(packs.map(\.id) == ["homebrew", id])
        #expect(packs[1].isEnabled == false)
    }

    @Test func anInvalidEntryThrowsAndNothingIsSaved() throws {
        try database.createMyEntriesIfNeeded()
        try database.saveMyEntries([Fixtures.tollTheDead])
        let blank = Entry(id: "blank", name: "Blank", category: .rule, body: "  ")
        #expect(throws: PackValidationError.self) { try database.saveMyEntries([Fixtures.tollTheDead, blank]) }
        #expect(try database.myEntries()?.entries == [Fixtures.tollTheDead])
        #expect(try database.myEntries()?.version == 2)
    }

    @Test func savingBeforeMyEntriesExistsThrows() {
        #expect(throws: PackStoreError.noMyEntries) { try database.saveMyEntries([Fixtures.tollTheDead]) }
    }

    @Test func myEntriesCantBeImportedOverOrDeleted() throws {
        let id = try database.createMyEntriesIfNeeded()
        let export = Fixtures.pack(id, version: 9, entries: [])
        #expect(try database.check(export) == .myEntriesID)
        #expect(throws: PackStoreError.myEntries(id: id)) { try database.install(export) }
        #expect(throws: PackStoreError.myEntries(id: id)) { try database.delete(packID: id) }
        #expect(try database.installedPacks().map(\.id) == [id])
    }

    @Test func aNewImportGoesDirectlyBelowMyEntries() throws {
        try database.installBuiltIn(Fixtures.data(Fixtures.pack("srd", entries: [])))
        try database.install(Fixtures.pack("first", entries: []))
        let id = try database.createMyEntriesIfNeeded()
        try database.install(Fixtures.pack("second", entries: []))
        #expect(try database.installedPacks().map(\.id) == [id, "second", "first", "srd"])
    }

    @Test func movingATermsDataMovesCorrectionsTheMuteAndPins() throws {
        try database.add(Correction(phrase: "gravel", term: grappled, createdAt: t0))
        try database.add(Correction(phrase: "grappeled", term: grappled, createdAt: t0))
        try database.add(Correction(phrase: "grappeled", term: held, createdAt: t0))
        let fireball = TermKey(category: .spell, name: "Fireball")
        try database.savePreferences(muted: [grappled], pinned: [[grappled, fireball], [fireball]])

        try database.moveTermData(from: grappled, to: held)

        #expect(try database.corrections().map(\.phrase) == ["grappeled", "gravel"])
        #expect(try database.corrections().allSatisfy { $0.term == held })
        #expect(try database.mutedTerms() == [held])
        #expect(try database.pinnedItems() == [[held, fireball], [fireball]])
    }

    @Test func aDatabaseFromBeforeMyEntriesGainsTheColumnAndKeepsItsPacks() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "PackStoreTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.sqlite")
        let old = try PackDatabase(url: url)
        try old.install(Fixtures.pack("homebrew", entries: [Fixtures.grappled]))
        try old.queue.write { db in
            try db.execute(sql: "ALTER TABLE pack DROP COLUMN isEditable")
            try db.execute(sql: "DELETE FROM grdb_migrations WHERE identifier = 'v4-my-entries'")
        }

        let reopened = try PackDatabase(url: url)
        #expect(try reopened.installedPacks().map(\.isEditable) == [false])
        let id = try reopened.createMyEntriesIfNeeded()
        #expect(try reopened.installedPacks().map(\.id) == [id, "homebrew"])
    }
}
```

**Edit: `Packages/PackStore/Tests/PackStoreTests/PackDatabaseTests.swift`**
Replace:
```swift
        #expect(packs.map(\.entryCount) == [1, 2])
        #expect(packs[0] == InstalledPack(id: "second", name: "Second Pack", author: "Tester", version: 3, license: "Free to use.", isBuiltIn: false, isEnabled: true, entryCount: 1))
    }
```
With:
```swift
        #expect(packs.map(\.entryCount) == [1, 2])
        #expect(packs[0] == InstalledPack(id: "second", name: "Second Pack", author: "Tester", version: 3, license: "Free to use.", isBuiltIn: false, isEditable: false, isEnabled: true, entryCount: 1))
    }
```

**Edit: `Packages/RulesLawyerApp/Tests/LiveSessionTests/PackManagerTests.swift`**
Replace:
```swift
        #expect(manager.packs[0].details == "Version 1 · 1 entry · Tester")
    }
}
```
With:
```swift
        #expect(manager.packs[0].details == "Version 1 · 1 entry · Tester")
    }

    @Test func anExportOfThisDevicesMyEntriesIsRejected() throws {
        let id = try database.createMyEntriesIfNeeded()
        manager.importPack(Self.data(Pack(id: id, name: "Shared entries", version: 5, ruleset: "5e-2014", entries: [Self.tollTheDead])), fileName: "Shared entries.json")
        #expect(manager.notice == .rejected(fileName: "Shared entries.json", reasons: ["This file is an export of your own My Entries."]))
        #expect(session.library.entry(for: Self.tollTheDead.termKey) == nil)
    }

    @Test func myEntriesCantBeDeleted() throws {
        let id = try database.createMyEntriesIfNeeded()
        manager.delete(packID: id)
        #expect(manager.notice == .failed("My Entries can't be deleted. Turn it off instead."))
        #expect(try database.installedPacks().map(\.id) == [id, "test"])
    }
}
```

- [ ] **Step 2: Run the tests to see them fail**

Run: `swift test --package-path Packages/PackStore 2>&1 | grep -E "Test run with|error:"`
Expected: the build fails: `createMyEntriesIfNeeded`, `MyEntries`, `isEditable`, and `myEntriesID` don't exist.

- [ ] **Step 3: Implement the storage**

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
    public let isBuiltIn: Bool
    public let isEnabled: Bool
```
With:
```swift
    public let isBuiltIn: Bool
    /// True only for My Entries.
    public let isEditable: Bool
    public let isEnabled: Bool
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
    case builtInID
}
```
With:
```swift
    case builtInID
    /// The pack is an export of this device's My Entries. Imports never replace My Entries.
    case myEntriesID
}
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
    case builtInPack(id: String)
}
```
With:
```swift
    case builtInPack(id: String)
    /// My Entries can't be deleted or replaced by an import.
    case myEntries(id: String)
    /// My Entries hasn't been created yet.
    case noMyEntries
}
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
                    isBuiltIn: row["isBuiltIn"],
                    isEnabled: row["isEnabled"],
```
With:
```swift
                    isBuiltIn: row["isBuiltIn"],
                    isEditable: row["isEditable"],
                    isEnabled: row["isEnabled"],
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
                let id: String = row["id"]
                let entries = try Row.fetchAll(db, sql: "SELECT * FROM entry WHERE packID = ? ORDER BY position", arguments: [id])
                    .map(Self.entry(from:))
                return Pack(id: id, name: row["name"], author: row["author"], version: row["version"], ruleset: row["ruleset"], license: row["license"], entries: entries)
            }
```
With:
```swift
                let id: String = row["id"]
                return Pack(id: id, name: row["name"], author: row["author"], version: row["version"], ruleset: row["ruleset"], license: row["license"], entries: try Self.entries(packID: id, in: db))
            }
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
        try queue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT version, isBuiltIn FROM pack WHERE id = ?", arguments: [pack.id]) else {
                return .new
            }
            if row["isBuiltIn"] { return .builtInID }
            let installed: Int = row["version"]
```
With:
```swift
        try queue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT version, isBuiltIn, isEditable FROM pack WHERE id = ?", arguments: [pack.id]) else {
                return .new
            }
            if row["isBuiltIn"] { return .builtInID }
            if row["isEditable"] { return .myEntriesID }
            let installed: Int = row["version"]
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
    // MARK: Changing packs

    /// Adds an imported pack, or replaces the installed pack with the same id. A new pack goes to the top,
    /// so imported content wins over the built-in pack. A replaced pack keeps its place and its enabled state.
    public func install(_ pack: Pack) throws {
        try queue.write { db in
            if try Bool.fetchOne(db, sql: "SELECT isBuiltIn FROM pack WHERE id = ?", arguments: [pack.id]) == true {
                throw PackStoreError.builtInPack(id: pack.id)
            }
            try Self.store(pack, isBuiltIn: false, contentHash: nil, in: db)
```
With:
```swift
    // MARK: Changing packs

    /// Adds an imported pack, or replaces the installed pack with the same id. A new pack goes to the top, just
    /// below My Entries, so imported content wins over the built-in pack and the user's own versions win over both.
    /// A replaced pack keeps its place and its enabled state.
    public func install(_ pack: Pack) throws {
        try queue.write { db in
            try Self.refuseReplacing(packID: pack.id, in: db)
            try Self.store(pack, isBuiltIn: false, contentHash: nil, in: db)
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
        try queue.write { db in
            if try Bool.fetchOne(db, sql: "SELECT isBuiltIn FROM pack WHERE id = ?", arguments: [packID]) == true {
                throw PackStoreError.builtInPack(id: packID)
            }
            try db.execute(sql: "DELETE FROM entry WHERE packID = ?", arguments: [packID])
```
With:
```swift
        try queue.write { db in
            try Self.refuseReplacing(packID: packID, in: db)
            try db.execute(sql: "DELETE FROM entry WHERE packID = ?", arguments: [packID])
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
    // MARK: Storage

    private static func store(_ pack: Pack, isBuiltIn: Bool, contentHash: String?, in db: Database) throws {
        if try Bool.fetchOne(db, sql: "SELECT 1 FROM pack WHERE id = ?", arguments: [pack.id]) == true {
```
With:
```swift
    // MARK: Storage

    /// The built-in pack and My Entries can't be deleted or replaced by an import.
    private static func refuseReplacing(packID: String, in db: Database) throws {
        guard let row = try Row.fetchOne(db, sql: "SELECT isBuiltIn, isEditable FROM pack WHERE id = ?", arguments: [packID]) else { return }
        if row["isBuiltIn"] { throw PackStoreError.builtInPack(id: packID) }
        if row["isEditable"] { throw PackStoreError.myEntries(id: packID) }
    }

    static func entries(packID: String, in db: Database) throws -> [Entry] {
        try Row.fetchAll(db, sql: "SELECT * FROM entry WHERE packID = ? ORDER BY position", arguments: [packID]).map(Self.entry(from:))
    }

    static func store(_ pack: Pack, isBuiltIn: Bool, contentHash: String?, in db: Database) throws {
        if try Bool.fetchOne(db, sql: "SELECT 1 FROM pack WHERE id = ?", arguments: [pack.id]) == true {
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
        } else {
            let edge = isBuiltIn ? "MAX(priority) + 1" : "MIN(priority) - 1"
            let priority = try Int.fetchOne(db, sql: "SELECT \(edge) FROM pack") ?? 0
            try db.execute(
```
With:
```swift
        } else {
            let priority: Int
            if !isBuiltIn, let myEntries = try Int.fetchOne(db, sql: "SELECT priority FROM pack WHERE isEditable") {
                try db.execute(sql: "UPDATE pack SET priority = priority + 1 WHERE priority > ?", arguments: [myEntries])
                priority = myEntries + 1
            } else {
                let edge = isBuiltIn ? "MAX(priority) + 1" : "MIN(priority) - 1"
                priority = try Int.fetchOne(db, sql: "SELECT \(edge) FROM pack") ?? 0
            }
            try db.execute(
```

**Edit: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
Replace:
```swift
        }
        return migrator
```
With:
```swift
        }
        migrator.registerMigration("v4-my-entries") { db in
            try db.alter(table: "pack") { t in
                t.add(column: "isEditable", .boolean).notNull().defaults(to: false)
            }
        }
        return migrator
```

**File: `Packages/PackStore/Sources/PackStore/MyEntriesStorage.swift`**
```swift
import Foundation
import GRDB
import RulesContent

/// The one editable pack, where the user's own entries and their versions of other packs' entries are saved.
public struct MyEntries: Equatable, Sendable {
    public let id: String
    /// Goes up on every save, so a newer export imported elsewhere is an upgrade.
    public let version: Int
    public let isEnabled: Bool
    public let entries: [Entry]
}

extension PackDatabase {
    public static let myEntriesName = "My Entries"

    /// Creates My Entries if it doesn't exist yet: empty, at version 1, above every other pack. Returns its id.
    @discardableResult
    public func createMyEntriesIfNeeded(id: String = "local.my-entries.\(UUID().uuidString.lowercased())") throws -> String {
        try queue.write { db in
            if let existing = try String.fetchOne(db, sql: "SELECT id FROM pack WHERE isEditable") {
                return existing
            }
            let priority = (try Int.fetchOne(db, sql: "SELECT MIN(priority) - 1 FROM pack")) ?? 0
            try db.execute(
                sql: "INSERT INTO pack (id, name, version, ruleset, isBuiltIn, isEnabled, priority, isEditable) VALUES (?, ?, 1, '5e-2014', 0, 1, ?, 1)",
                arguments: [id, Self.myEntriesName, priority]
            )
            return id
        }
    }

    /// My Entries with its entries, in saved order, whether or not it's enabled. Nil before it's created.
    public func myEntries() throws -> MyEntries? {
        try queue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT id, version, isEnabled FROM pack WHERE isEditable") else { return nil }
            let id: String = row["id"]
            return MyEntries(id: id, version: row["version"], isEnabled: row["isEnabled"], entries: try Self.entries(packID: id, in: db))
        }
    }

    /// Replaces My Entries' entries and raises its version by one. The pack is written in the published format and
    /// validated like an imported file before anything is stored, so an invalid entry throws and changes nothing.
    public func saveMyEntries(_ entries: [Entry]) throws {
        try queue.write { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT * FROM pack WHERE isEditable") else {
                throw PackStoreError.noMyEntries
            }
            let version: Int = row["version"]
            let pack = Pack(id: row["id"], name: row["name"], author: row["author"], version: version + 1, ruleset: row["ruleset"], license: row["license"], entries: entries)
            let valid = try PackValidator.validate(PackWriter.encode(pack)).get()
            try Self.store(valid, isBuiltIn: false, contentHash: nil, in: db)
        }
    }

    /// Moves corrections, the mute, and pins from one term to another, after a rename or a new category.
    /// Where the new term already has the same correction or mute, the old one is dropped.
    public func moveTermData(from old: TermKey, to new: TermKey) throws {
        guard old != new else { return }
        let decoder = JSONDecoder()
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try queue.write { db in
            for table in ["correction", "mute"] {
                try db.execute(
                    sql: "UPDATE OR IGNORE \(table) SET category = ?, normalizedName = ? WHERE category = ? AND normalizedName = ?",
                    arguments: [new.category.rawValue, new.normalizedName, old.category.rawValue, old.normalizedName]
                )
                try db.execute(
                    sql: "DELETE FROM \(table) WHERE category = ? AND normalizedName = ?",
                    arguments: [old.category.rawValue, old.normalizedName]
                )
            }
            for row in try Row.fetchAll(db, sql: "SELECT position, terms FROM pin") {
                let terms: String = row["terms"]
                var keys = Set(try decoder.decode([TermKey].self, from: Data(terms.utf8)))
                guard keys.remove(old) != nil else { continue }
                keys.insert(new)
                let moved = String(decoding: try encoder.encode(keys.sorted()), as: UTF8.self)
                try db.execute(sql: "UPDATE pin SET terms = ? WHERE position = ?", arguments: [moved, row["position"]])
            }
        }
    }
}
```

- [ ] **Step 4: Run the storage tests to see them pass**

Run: `swift test --package-path Packages/PackStore 2>&1 | grep -E "Test run with|error:"`
Expected: 47 tests pass (was 38).

- [ ] **Step 5: Handle the new cases in `PackManager`**

The `switch` over `ImportCheck` doesn't compile until it handles `.myEntriesID`.

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
                notice = .rejected(fileName: fileName, reasons: ["The pack's id “\(pack.id)” belongs to the built-in pack. Give the pack its own id."])
            }
```
With:
```swift
                notice = .rejected(fileName: fileName, reasons: ["The pack's id “\(pack.id)” belongs to the built-in pack. Give the pack its own id."])
            case .myEntriesID:
                notice = .rejected(fileName: fileName, reasons: ["This file is an export of your own My Entries."])
            }
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
            succeeded = false
        } catch {
```
With:
```swift
            succeeded = false
        } catch PackStoreError.myEntries {
            notice = .failed("My Entries can't be deleted. Turn it off instead.")
            succeeded = false
        } catch {
```

- [ ] **Step 6: Run the app package tests**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "Test run with|error:"`
Expected: 114 `LiveSession` tests (was 112) and 8 `AppUI` tests pass.

- [ ] **Step 7: Commit**

```bash
git add Packages/PackStore Packages/RulesLawyerApp
git commit -m "Store My Entries in the pack database"
```

---

### Task 3: The entry editor model

**Files:**
- Modify: `Packages/PackStore/Sources/PackStore/MyEntriesStorage.swift` (a public initializer, for tests and the editor)
- Modify: `Sources/LiveSession/CorrectionCheck.swift`
- Create: `Sources/LiveSession/EntryEditor.swift`
- Test: `Tests/LiveSessionTests/EntryEditorTests.swift`

**Interfaces:**
- Consumes: `ContentLibrary` (`entry(for:)`, `sources(for:)`, `index`), `MyEntries`, `EverydayWords`, `CommandParser.parseRequest`, `CorrectionCheck.phraseBlock`, `Normalizer`, and the test `Fixtures.library` (pack "Test": Fireball, Eldritch Blast with the alias "eldridge blast", Light, and Stunned).
- Produces:
  - `MyEntries.init(id:version:isEnabled:entries:)`, public.
  - `CorrectionCheck.isCommon(_ phrase: String, everyday: EverydayWords) -> Bool` and `CorrectionCheck.commonWordsMessage(_ phrase: String) -> String`.
  - `public enum EntryOrigin: Equatable, Sendable`: `.strip(String)`, `.search(String)`, `.notFound(String)`, `.settings`, `.editing(Entry)`.
  - `public struct FactRow: Equatable, Identifiable, Sendable` (`id`, `label`, `value`).
  - `public struct EntryDraft: Equatable, Sendable`: `name`, `category: TermCategory?`, `body`, `subtitle`, `aliases` (one per line), `source`, `displaySize: DisplaySize?` (nil is Automatic), and `facts`. `init()`, `init(_ entry: Entry)`, and `static suggestedFactLabels(for:)`.
  - `@MainActor @Observable public final class EntryEditor`: `init(origin:library:myEntries:everyday:parser:)`; `origin`, `draft`, `savesHeardText`; `editing`, `termKey`, `canSave`, `isDirty`, `entry(id:)`, `duplicate`, `duplicateMessage`, `otherPackNote`, `correctionOffer`, `correctionOfferMessage`, `heardText`, `heardTextWarning`, and `correctionToSave`.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/EntryEditorTests.swift`**
```swift
import Foundation
import PackStore
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct EntryEditorTests {
    static let toll = Entry(id: "toll-the-dead", name: "Toll the Dead", category: .spell, body: "A dolorous bell.")
    static let empty = MyEntries(id: "local.my-entries.test", version: 1, isEnabled: true, entries: [])
    static let withToll = MyEntries(id: "local.my-entries.test", version: 2, isEnabled: true, entries: [toll])
    static let everyday = EverydayWords(["vein", "on", "the", "dead"])

    func editor(_ origin: EntryOrigin, myEntries: MyEntries = empty) -> EntryEditor {
        EntryEditor(origin: origin, library: Fixtures.library, myEntries: myEntries, everyday: Self.everyday)
    }

    @Test func eachOriginPrefillsTheName() {
        #expect(editor(.strip("tol the dead")).draft.name == "tol the dead")
        #expect(editor(.search(" toll the dead ")).draft.name == "toll the dead")
        #expect(editor(.settings).draft.name == "")
        #expect(editor(.strip("tol the dead")).draft.category == nil)
        #expect(editor(.editing(Self.toll)).draft == EntryDraft(Self.toll))
    }

    @Test func aCouldntFindRequestLosesItsCategoryWordAndPicksTheCategory() {
        let editor = editor(.notFound("toll the dead spell"))
        #expect(editor.draft.name == "toll the dead")
        #expect(editor.draft.category == .spell)
        #expect(editor.draft.facts.map(\.label) == ["Casting time", "Range", "Components", "Duration"])
        #expect(!editor.isDirty)
    }

    @Test func savingNeedsANameACategoryAndText() {
        let editor = editor(.strip("toll the dead"))
        #expect(!editor.canSave)
        editor.draft.category = .spell
        #expect(!editor.canSave)
        editor.draft.body = "  "
        #expect(!editor.canSave)
        editor.draft.body = "A dolorous bell."
        #expect(editor.canSave)
        editor.draft.name = " ! "
        #expect(!editor.canSave)
    }

    @Test func choosingACategorySuggestsFactLabelsUntilTheyAreFilledIn() {
        let editor = editor(.settings)
        #expect(editor.draft.facts.isEmpty)
        editor.draft.category = .spell
        #expect(editor.draft.facts.map(\.label) == ["Casting time", "Range", "Components", "Duration"])
        editor.draft.category = .weapon
        #expect(editor.draft.facts.map(\.label) == ["Damage", "Properties"])
        editor.draft.facts[0].value = "1d8 slashing"
        editor.draft.category = .magicItem
        #expect(editor.draft.facts.map(\.label) == ["Damage", "Properties"])
    }

    @Test func editingDoesntAddSuggestedFacts() {
        let editor = editor(.editing(Self.toll), myEntries: Self.withToll)
        #expect(editor.draft.facts.isEmpty)
    }

    @Test func theSameTermInMyEntriesBlocksSaving() {
        let editor = editor(.search("Toll the dead"), myEntries: Self.withToll)
        editor.draft.category = .spell
        editor.draft.body = "Another bell."
        #expect(editor.duplicate == Self.toll)
        #expect(editor.duplicateMessage == "You already have Toll the Dead (spell)")
        #expect(!editor.canSave)
        editor.draft.category = .feat
        #expect(editor.duplicate == nil)
        #expect(editor.canSave)
    }

    @Test func anEntryIsntADuplicateOfItself() {
        let editor = editor(.editing(Self.toll), myEntries: Self.withToll)
        #expect(editor.duplicate == nil)
        #expect(editor.canSave)
    }

    @Test func anotherPacksTermOnlyAddsANote() {
        let editor = editor(.settings)
        editor.draft.name = "Fireball"
        editor.draft.category = .spell
        editor.draft.body = "Homebrew boom."
        #expect(editor.otherPackNote == "Test already has Fireball (spell). Yours will show first, and the Test version stays in the switcher.")
        #expect(editor.canSave)
    }

    @Test func fromTheStripANameThatAlreadyMatchesOffersACorrection() {
        let fromStrip = editor(.strip("eldridge blast"))
        #expect(fromStrip.correctionOffer == Fixtures.eldritchBlast)
        #expect(fromStrip.correctionOfferMessage == "“eldridge blast” already matches Eldritch Blast (spell). Did you mean to add a correction?")
        #expect(editor(.search("eldridge blast")).correctionOffer == nil)
        #expect(editor(.strip("tol the dead")).correctionOffer == nil)
    }

    @Test func theHeardTextShowsOnceTheNameDiffersFromTheSelection() {
        let editor = editor(.strip("tol the dead"))
        #expect(editor.heardText == nil)
        editor.draft.name = "Tol, the Dead"
        #expect(editor.heardText == nil)
        editor.draft.name = "Toll the Dead"
        #expect(editor.heardText == "tol the dead")
        #expect(editor.savesHeardText)
        #expect(editor.correctionToSave == "tol the dead")
        editor.savesHeardText = false
        #expect(editor.correctionToSave == nil)
        #expect(self.editor(.search("tol the dead")).heardText == nil)
    }

    @Test func commonHeardTextWarnsAndAWakePhraseHidesTheCheckbox() {
        let common = editor(.strip("vein on"))
        common.draft.name = "Bane"
        #expect(common.heardTextWarning == "“vein on” is made of common words. Expect false alarms when it's said for other reasons.")
        let rare = editor(.strip("tol the dead"))
        rare.draft.name = "Toll the Dead"
        #expect(rare.heardTextWarning == nil)
        let wake = editor(.strip("rules lawyer toll"))
        wake.draft.name = "Toll the Dead"
        #expect(wake.heardText == nil)
    }

    @Test func heardTextThatIsAlsoAnAliasIsntSavedAsACorrection() {
        let editor = editor(.strip("tol the dead"))
        editor.draft.name = "Toll the Dead"
        editor.draft.aliases = "Toll\ntol the dead"
        #expect(editor.correctionToSave == nil)
    }

    @Test func theEntryIsTrimmedAndLeavesOutEmptyFields() {
        let editor = editor(.settings)
        editor.draft.name = " Toll the Dead "
        editor.draft.category = .spell
        editor.draft.body = "\nA dolorous bell.\n"
        editor.draft.aliases = "tol the dead\n\n toll \ntol the dead"
        editor.draft.facts[1].value = "60 feet"
        editor.draft.subtitle = " "
        #expect(editor.entry(id: "toll-the-dead") == Entry(
            id: "toll-the-dead",
            name: "Toll the Dead",
            category: .spell,
            body: "A dolorous bell.",
            aliases: ["tol the dead", "toll"],
            facts: [Fact(label: "Range", value: "60 feet")]
        ))
    }

    @Test func onlyAChangeMakesTheFormDirty() {
        let editor = editor(.strip("tol the dead"))
        #expect(!editor.isDirty)
        editor.draft.body = "A bell."
        #expect(editor.isDirty)
        editor.draft.body = ""
        #expect(!editor.isDirty)
    }
}
```

- [ ] **Step 2: Run the tests to see them fail**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "Test run with|error:"`
Expected: the build fails with "cannot find 'EntryEditor' in scope".

- [ ] **Step 3: Implement**

**Edit: `Packages/PackStore/Sources/PackStore/MyEntriesStorage.swift`**
Replace:
```swift
    public let entries: [Entry]
}
```
With:
```swift
    public let entries: [Entry]

    public init(id: String, version: Int, isEnabled: Bool, entries: [Entry]) {
        self.id = id
        self.version = version
        self.isEnabled = isEnabled
        self.entries = entries
    }
}
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/CorrectionCheck.swift`**
Replace:
```swift
        var warnings: [Warning] = []
        if !tokens.isEmpty, tokens.allSatisfy(everyday.contains) {
            warnings.append(.commonWords)
```
With:
```swift
        var warnings: [Warning] = []
        if Self.isCommon(text, everyday: everyday) {
            warnings.append(.commonWords)
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/CorrectionCheck.swift`**
Replace:
```swift
        case .commonWords:
            let what = phrase.contains(" ") ? "is made of common words" : "is a common word"
            return "“\(phrase)” \(what). Expect false alarms when it's said for other reasons."
        case .alreadyMatches(let terms):
```
With:
```swift
        case .commonWords:
            return Self.commonWordsMessage(phrase)
        case .alreadyMatches(let terms):
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/CorrectionCheck.swift`**
Replace:
```swift
            return "“\(phrase)” already matches \(names). Both will show."
        }
    }
}
```
With:
```swift
            return "“\(phrase)” already matches \(names). Both will show."
        }
    }

    /// Whether every word of the phrase is an everyday word, so it will also come up in ordinary talk.
    public static func isCommon(_ phrase: String, everyday: EverydayWords) -> Bool {
        let tokens = Normalizer.tokens(phrase)
        return !tokens.isEmpty && tokens.allSatisfy(everyday.contains)
    }

    /// "“vein on” is made of common words. Expect false alarms when it's said for other reasons."
    public static func commonWordsMessage(_ phrase: String) -> String {
        let normalized = Normalizer.normalize(phrase)
        let what = normalized.contains(" ") ? "is made of common words" : "is a common word"
        return "“\(normalized)” \(what). Expect false alarms when it's said for other reasons."
    }
}
```

**File: `Packages/RulesLawyerApp/Sources/LiveSession/EntryEditor.swift`**
```swift
import Foundation
import Observation
import PackStore
import RulesContent
import TermMatcher

/// Where the entry form was opened from, which decides what it's prefilled with.
public enum EntryOrigin: Equatable, Sendable {
    /// **New term…** on the strip, or **Treat as…** with no results. The text is the selection as the strip shows it.
    case strip(String)
    /// A search with no results.
    case search(String)
    /// A voice command's "Couldn't find" card. The text is the request as it was heard.
    case notFound(String)
    /// Settings → My Entries → **Add term**.
    case settings
    /// Editing an entry already in My Entries.
    case editing(Entry)
}

/// One label/value row in the form. Rows with no label or no value are dropped on save.
public struct FactRow: Equatable, Identifiable, Sendable {
    public let id: UUID
    public var label: String
    public var value: String

    public init(id: UUID = UUID(), label: String, value: String = "") {
        self.id = id
        self.label = label
        self.value = value
    }
}

/// The form's fields as typed. Empty text means the field is left out.
public struct EntryDraft: Equatable, Sendable {
    public var name = ""
    public var category: TermCategory?
    public var body = ""
    public var subtitle = ""
    /// One alias per line.
    public var aliases = ""
    public var source = ""
    /// Nil means Automatic.
    public var displaySize: DisplaySize?
    public var facts: [FactRow] = []

    public init() {}

    public init(_ entry: Entry) {
        name = entry.name
        category = entry.category
        body = entry.body
        subtitle = entry.subtitle ?? ""
        aliases = entry.aliases.joined(separator: "\n")
        source = entry.source ?? ""
        displaySize = entry.displaySize
        facts = entry.facts.map { FactRow(label: $0.label, value: $0.value) }
    }

    /// The labels a new entry of this category starts with.
    public static func suggestedFactLabels(for category: TermCategory?) -> [String] {
        switch category {
        case .spell: ["Casting time", "Range", "Components", "Duration"]
        case .weapon: ["Damage", "Properties"]
        case .magicItem: ["Rarity", "Attunement"]
        default: []
        }
    }
}

/// The entry form's rules: what it's prefilled with, when it can save, and what it warns about.
/// It doesn't save anything itself; `PackManager.save(_:)` does.
@MainActor
@Observable
public final class EntryEditor {
    public let origin: EntryOrigin
    public var draft: EntryDraft {
        didSet {
            if draft.category != oldValue.category { swapSuggestedFacts(from: oldValue.category) }
        }
    }
    /// The heard-text checkbox. On by default.
    public var savesHeardText = true
    @ObservationIgnored private let initial: EntryDraft
    @ObservationIgnored private let library: ContentLibrary
    @ObservationIgnored private let myEntries: MyEntries
    @ObservationIgnored private let everyday: EverydayWords

    public init(origin: EntryOrigin, library: ContentLibrary, myEntries: MyEntries, everyday: EverydayWords = .english, parser: CommandParser = CommandParser()) {
        var draft = EntryDraft()
        switch origin {
        case .strip(let text), .search(let text):
            draft.name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        case .notFound(let query):
            let request = parser.parseRequest(Normalizer.tokens(query))
            draft.name = request.tokens.joined(separator: " ")
            draft.category = request.category
        case .settings:
            break
        case .editing(let entry):
            draft = EntryDraft(entry)
        }
        if case .editing = origin {} else {
            draft.facts = EntryDraft.suggestedFactLabels(for: draft.category).map { FactRow(label: $0) }
        }
        self.origin = origin
        self.draft = draft
        self.initial = draft
        self.library = library
        self.myEntries = myEntries
        self.everyday = everyday
    }

    // MARK: Saving

    /// The entry being edited, if any.
    public var editing: Entry? {
        if case .editing(let entry) = origin { entry } else { nil }
    }

    /// The term the entry will be saved as, once it has a name and a category.
    public var termKey: TermKey? {
        guard let category = draft.category, !Normalizer.tokens(draft.name).isEmpty else { return nil }
        return TermKey(category: category, name: draft.name)
    }

    /// Name, category, and text are filled in, and My Entries doesn't already have the term.
    public var canSave: Bool {
        termKey != nil && !draft.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && duplicate == nil
    }

    /// Something was typed, chosen, or changed since the form opened. Cancel asks before discarding it.
    public var isDirty: Bool {
        draft != initial
    }

    /// The entry the draft describes, with this id. Text is trimmed, and empty optional fields and fact rows are left out.
    public func entry(id: String) -> Entry? {
        guard let category = draft.category else { return nil }
        let aliases = draft.aliases.split(whereSeparator: \.isNewline).compactMap { Self.trimmed(String($0)) }
        return Entry(
            id: id,
            name: draft.name.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category,
            body: draft.body.trimmingCharacters(in: .whitespacesAndNewlines),
            subtitle: Self.trimmed(draft.subtitle),
            aliases: aliases.reduce(into: []) { if !$0.contains($1) { $0.append($1) } },
            displaySize: draft.displaySize,
            facts: draft.facts.compactMap { row in
                guard let label = Self.trimmed(row.label), let value = Self.trimmed(row.value) else { return nil }
                return Fact(label: label, value: value)
            },
            source: Self.trimmed(draft.source)
        )
    }

    // MARK: Collisions

    /// The entry in My Entries that already has this term. Saving is blocked until the name or category changes.
    public var duplicate: Entry? {
        guard let termKey else { return nil }
        return myEntries.entries.first { $0.termKey == termKey && $0.id != editing?.id }
    }

    /// "You already have Toll the Dead (spell)"
    public var duplicateMessage: String? {
        duplicate.map { "You already have \($0.labelWithCategory)" }
    }

    /// Another enabled pack has this term. Saving isn't blocked; the user's version shows first.
    public var otherPackNote: String? {
        guard let termKey, let other = library.sources(for: termKey).first(where: { $0.packID != myEntries.id }) else { return nil }
        return "\(other.packName) already has \(other.entry.labelWithCategory). Yours will show first, and the \(other.packName) version stays in the switcher."
    }

    /// From the strip only: a term the name already matches. The user may have meant to add a correction to it.
    public var correctionOffer: TermKey? {
        guard case .strip = origin else { return nil }
        let tokens = Normalizer.tokens(draft.name)
        guard !tokens.isEmpty else { return nil }
        return library.index.matches(in: tokens, fuzzy: .none)
            .filter { $0.tokenRange == 0..<tokens.count }
            .flatMap(\.keys)
            .sorted()
            .first
    }

    /// "“grappled” already matches Grappled (condition). Did you mean to add a correction?"
    public var correctionOfferMessage: String? {
        correctionOffer.map { "“\(Normalizer.normalize(draft.name))” already matches \(library.label(for: $0)). Did you mean to add a correction?" }
    }

    // MARK: Heard text

    /// From the strip, once the name no longer matches the selection: the selection, which can be saved as a
    /// correction to the new term. Hidden when the selection can never be a correction.
    public var heardText: String? {
        guard case .strip(let selection) = origin,
              Normalizer.normalize(selection) != Normalizer.normalize(draft.name),
              CorrectionCheck.phraseBlock(selection) == nil else { return nil }
        return selection
    }

    /// Shown under the checkbox when every heard word is an everyday word.
    public var heardTextWarning: String? {
        guard let heardText, CorrectionCheck.isCommon(heardText, everyday: everyday) else { return nil }
        return CorrectionCheck.commonWordsMessage(heardText)
    }

    /// The correction phrase to store with the entry: the heard text, if the checkbox is on and the entry doesn't
    /// already match it by name or alias.
    public var correctionToSave: String? {
        guard savesHeardText, let heardText else { return nil }
        let phrase = Normalizer.normalize(heardText)
        let names = [draft.name] + draft.aliases.split(whereSeparator: \.isNewline).map(String.init)
        return names.map(Normalizer.normalize).contains(phrase) ? nil : heardText
    }

    // MARK: Private

    /// Rows that are still the old category's untouched suggestions become the new category's.
    private func swapSuggestedFacts(from oldCategory: TermCategory?) {
        guard draft.facts.allSatisfy({ $0.value.isEmpty }),
              draft.facts.map(\.label) == EntryDraft.suggestedFactLabels(for: oldCategory) else { return }
        draft.facts = EntryDraft.suggestedFactLabels(for: draft.category).map { FactRow(label: $0) }
    }

    private static func trimmed(_ text: String) -> String? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "Test run with|error:"; swift test --package-path Packages/PackStore 2>&1 | grep -E "Test run with|error:"`
Expected: 128 `LiveSession` tests (was 114) and 8 `AppUI` tests pass; `PackStore` still has 47.

- [ ] **Step 5: Commit**

```bash
git add Packages/PackStore Packages/RulesLawyerApp
git commit -m "Add the entry editor model"
```

---

### Task 4: Save, delete, and rename My Entries

**Files:**
- Modify: `Sources/LiveSession/EverydayWords.swift`, `Sources/LiveSession/ContentLibrary.swift`, `Sources/LiveSession/SessionModel.swift`, `Sources/LiveSession/PackManager.swift`
- Test: `Tests/LiveSessionTests/MyEntriesTests.swift`

**Interfaces:**
- Consumes: Task 2's storage, Task 3's `EntryEditor`, `EntryID.make`, `SessionModel.showCorrected`, `openSearchResult`, and `cancelSelection`, and the test helpers `TestClock`, `DrivenEngine`, `DatabasePreferencesStore`, and `PackManagerTests.data`.
- Produces:
  - `EverydayWords.words: Set<String>`, public.
  - `ContentLibrary` resolves Automatic display size with the everyday-word list.
  - `SessionModel.holdsFeed: Bool` (true keeps the feed held on every tick), `reloadPreferences()`, and `showSaved(_ term: TermKey, fromStrip: Bool)`.
  - `public struct EntryToast: Equatable, Identifiable, Sendable` with `message` and `deleted: Entry?`.
  - `PackManager.myEntries`, `toast`, `editor(for:) -> EntryEditor?`, `save(_:at:) -> Bool` (discardable), `deleteEntry(id:)`, and `undoDelete()`.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/MyEntriesTests.swift`**
```swift
import Feed
import Foundation
@testable import PackStore
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct MyEntriesTests {
    let clock = TestClock()
    let database: PackDatabase
    let session: SessionModel
    let manager: PackManager
    let myEntriesID = "local.my-entries.test"
    let toll = TermKey(category: .spell, name: "Toll the Dead")

    init() throws {
        database = try PackDatabase.inMemory()
        try database.installBuiltIn(PackManagerTests.data(Fixtures.pack))
        try database.createMyEntriesIfNeeded(id: myEntriesID)
        let preferences = DatabasePreferencesStore(database: database)
        let library = ContentLibrary(packs: try database.enabledPacks(), corrections: [])
        session = SessionModel(library: library, engine: DrivenEngine(), preferences: preferences, now: { [clock] in clock.now }, sleep: { _ in })
        manager = PackManager(database: database, session: session)
    }

    /// A filled-in form for Toll the Dead.
    func tollForm(_ origin: EntryOrigin = .settings, name: String = "Toll the Dead") -> EntryEditor {
        let editor = manager.editor(for: origin)!
        editor.draft.name = name
        editor.draft.category = .spell
        editor.draft.body = "A dolorous bell."
        return editor
    }

    @Test func aNewEntryIsSavedSearchableAndOpened() throws {
        #expect(manager.save(tollForm()))
        let saved = try #require(manager.myEntries?.entries.first)
        #expect(saved.id == "toll-the-dead")
        #expect(manager.myEntries?.version == 2)
        #expect(manager.search("toll") == [toll])
        #expect(session.feed.selection == .terms([toll]))
        #expect(session.feed.heard.first?.origin == .asked)
        #expect(manager.toast?.message == "Added Toll the Dead to My Entries.")
    }

    @Test func fromTheStripTheTermIsHeardAndTheMisheardWordsLightUp() throws {
        session.handle(.finalized("I cast tol the dead."))
        #expect(manager.save(tollForm(.strip("tol the dead"))))
        #expect(manager.corrections.map(\.phrase) == ["tol the dead"])
        #expect(session.feed.heard.first?.id == .terms([toll]))
        #expect(session.feed.heard.first?.origin == .heard)
        #expect(session.feed.selection == .terms([toll]))
        let tol = try #require(session.stripWords.first { $0.text == "tol" })
        #expect(tol.runs == [StripRun("tol", .card(.spell), keys: [toll])])
    }

    @Test func aSecondEntryWithTheSameNameInAnotherCategoryGetsItsOwnID() throws {
        manager.save(tollForm())
        let feat = tollForm()
        feat.draft.category = .feat
        #expect(manager.save(feat))
        #expect(manager.myEntries?.entries.map(\.id) == ["toll-the-dead", "toll-the-dead-2"])
    }

    @Test func editingKeepsTheIDAndSaysSaved() throws {
        manager.save(tollForm())
        let entry = try #require(manager.myEntries?.entries.first)
        let editor = try #require(manager.editor(for: .editing(entry)))
        editor.draft.body = "A louder bell."
        #expect(manager.save(editor))
        #expect(manager.myEntries?.entries.map(\.id) == ["toll-the-dead"])
        #expect(session.library.entry(for: toll)?.body == "A louder bell.")
        #expect(manager.toast?.message == "Saved Toll the Dead.")
    }

    @Test func aRenameMovesCorrectionsTheMuteAndPinsToTheNewTerm() throws {
        manager.save(tollForm(name: "Tol the Dead"))
        let old = TermKey(category: .spell, name: "Tol the Dead")
        manager.addCorrection("toll dead", for: old, at: Fixtures.start)
        session.pin(.terms([old]))
        session.mute([old])

        let entry = try #require(manager.myEntries?.entries.first)
        let editor = try #require(manager.editor(for: .editing(entry)))
        editor.draft.name = "Toll the Dead"
        #expect(manager.save(editor))

        #expect(manager.corrections.map(\.term) == [toll])
        #expect(session.isMuted(toll))
        #expect(!session.isMuted(old))
        #expect(session.isPinned(.terms([toll])))
        #expect(try database.pinnedItems() == [[toll]])
    }

    @Test func aRenameMovesNothingWhileAnotherPackStillHasTheOldTerm() throws {
        let fireball = manager.editor(for: .settings)!
        fireball.draft.name = "Fireball"
        fireball.draft.category = .spell
        fireball.draft.body = "Homebrew boom."
        manager.save(fireball)
        session.mute([Fixtures.fireball])

        let entry = try #require(manager.myEntries?.entries.first)
        let editor = try #require(manager.editor(for: .editing(entry)))
        editor.draft.name = "Fireball II"
        manager.save(editor)

        #expect(session.isMuted(Fixtures.fireball))
        #expect(session.library.entry(for: Fixtures.fireball)?.body == "Boom.")
    }

    @Test func savingWhileMyEntriesIsOffSavesWithoutOpeningIt() {
        manager.setEnabled(false, packID: myEntriesID)
        #expect(manager.save(tollForm()))
        #expect(manager.myEntries?.entries.count == 1)
        #expect(session.feed.selection == nil)
        #expect(manager.toast?.message == "Added Toll the Dead to My Entries. My Entries is turned off, so it won't be detected.")
    }

    @Test func aFormThatCantSaveSavesNothing() {
        let editor = manager.editor(for: .settings)!
        editor.draft.name = "Toll the Dead"
        #expect(!manager.save(editor))
        #expect(manager.myEntries?.entries.isEmpty == true)
    }

    @Test func deletingKeepsTheTermsCorrectionsAndUndoPutsItBack() throws {
        manager.save(tollForm(.strip("tol the dead")))
        manager.deleteEntry(id: "toll-the-dead")
        #expect(manager.myEntries?.entries.isEmpty == true)
        #expect(session.library.entry(for: toll) == nil)
        #expect(manager.corrections.map(\.phrase) == ["tol the dead"])
        #expect(manager.toast?.message == "Deleted Toll the Dead from My Entries.")

        manager.undoDelete()
        #expect(manager.myEntries?.entries.map(\.id) == ["toll-the-dead"])
        #expect(session.library.entry(for: toll) != nil)
        #expect(manager.toast == nil)
    }

    @Test func theFeedStaysHeldWhileTheFormIsOpen() {
        session.holdsFeed = true
        #expect(session.feed.isFrozen)
        clock.advance(120)
        session.tick()
        #expect(session.feed.isFrozen)

        session.holdsFeed = false
        clock.advance(25)
        session.tick()
        #expect(!session.feed.isFrozen)
    }

    @Test func automaticDisplaySizeMakesOneEverydayWordAChip() {
        let library = ContentLibrary(packs: [Pack(id: "mine", name: "Mine", version: 1, ruleset: "5e-2014", entries: [
            Entry(id: "hold", name: "Hold", category: .rule, body: "Wait."),
            Entry(id: "dash", name: "Dash", category: .action, body: "Run."),
            Entry(id: "toll-the-dead", name: "Toll the Dead", category: .spell, body: "Bell."),
        ])], corrections: [])
        #expect(library.displaySize(for: TermKey(category: .rule, name: "Hold")) == .chip)
        #expect(library.displaySize(for: TermKey(category: .action, name: "Dash")) == .card)
        #expect(library.displaySize(for: toll) == .card)
    }
}
```

- [ ] **Step 2: Run the tests to see them fail**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "Test run with|error:"`
Expected: the build fails: `editor(for:)`, `save`, `toast`, and `holdsFeed` don't exist.

- [ ] **Step 3: Implement**

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/EverydayWords.swift`**
Replace:
```swift
public struct EverydayWords: Sendable {
    private let words: Set<String>

    public init(_ words: some Sequence<String>) {
```
With:
```swift
public struct EverydayWords: Sendable {
    /// Normalized.
    public let words: Set<String>

    public init(_ words: some Sequence<String>) {
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`**
Replace:
```swift
    /// Each correction becomes an exact-only phrase of its term, if an enabled pack has that term.
    public init(packs: [Pack], corrections: [Correction]) {
```
With:
```swift
    /// Each correction becomes an exact-only phrase of its term, if an enabled pack has that term.
    /// An entry without a display size is a chip if its name is one everyday word, and a card otherwise.
    public init(packs: [Pack], corrections: [Correction]) {
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`**
Replace:
```swift
        }
        let resolver = DisplaySizeResolver(everydayWords: [])
        let corrected = Dictionary(grouping: corrections, by: \.term).mapValues { $0.map(\.phrase) }
```
With:
```swift
        }
        let resolver = DisplaySizeResolver(everydayWords: EverydayWords.english.words)
        let corrected = Dictionary(grouping: corrections, by: \.term).mapValues { $0.map(\.phrase) }
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
Replace:
```swift
        didSet { applySettings() }
    }
```
With:
```swift
        didSet { applySettings() }
    }
    /// While true, the feed stays held however long it's been since a touch. The entry form sets it while it's open.
    public var holdsFeed = false {
        didSet { if holdsFeed { touch() } }
    }
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
Replace:
```swift
        let at = now()
        feed.tick(now: at)
```
With:
```swift
        let at = now()
        if holdsFeed { feed.touch(at: at) }
        feed.tick(now: at)
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`**
Replace:
```swift
        restorePins()
    }
```
With:
```swift
        restorePins()
    }

    /// Reads mutes and pins from storage again, after a rename moved them to the new term there.
    /// Call it before `replaceLibrary`, which shows the pins.
    public func reloadPreferences() {
        preferences = store.load()
        detector.muted = preferences.muted
    }

    /// Shows the term the entry form just saved. From the strip, it's revealed as heard, like a saved correction,
    /// and the selection ends. Otherwise it opens like a search result.
    public func showSaved(_ term: TermKey, fromStrip: Bool) {
        if fromStrip {
            showCorrected(term)
        } else if library.entry(for: term) != nil {
            openSearchResult(term)
        }
    }
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
}

extension InstalledPack {
```
With:
```swift
}

/// A short confirmation after changing My Entries. After a delete, Undo puts the entry back.
public struct EntryToast: Equatable, Identifiable, Sendable {
    public let id = UUID()
    public let message: String
    public let deleted: Entry?

    public init(message: String, deleted: Entry? = nil) {
        self.message = message
        self.deleted = deleted
    }
}

extension InstalledPack {
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
    public private(set) var corrections: [Correction] = []
    /// The message to show, if any. Set it to nil once the user has seen it.
    public var notice: PackNotice?
    /// Goes up each time the enabled content changes, so search results know to refresh.
```
With:
```swift
    public private(set) var corrections: [Correction] = []
    /// The user's editable pack. Nil only if it hasn't been created.
    public private(set) var myEntries: MyEntries?
    /// The message to show, if any. Set it to nil once the user has seen it.
    public var notice: PackNotice?
    /// The confirmation to show after saving or deleting an entry. Set it to nil once it's been shown.
    public var toast: EntryToast?
    /// Goes up each time the enabled content changes, so search results know to refresh.
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
        corrections = (try? database.corrections()) ?? []
    }
```
With:
```swift
        corrections = (try? database.corrections()) ?? []
        myEntries = try? database.myEntries()
    }
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
    }

    // MARK: Searching
```
With:
```swift
    }

    // MARK: My Entries

    /// A form for adding or editing an entry, checked against the current content. Nil if My Entries doesn't exist.
    public func editor(for origin: EntryOrigin) -> EntryEditor? {
        myEntries.map { EntryEditor(origin: origin, library: session.library, myEntries: $0) }
    }

    /// Saves the form's entry into My Entries, with its heard-text correction, and shows it in the reader.
    /// A new entry gets an id from its name; an edited one keeps its id. When a rename or a new category changes
    /// the term, its corrections, mute, and pins move along, unless another pack still has the old term.
    /// Returns whether it saved.
    @discardableResult
    public func save(_ editor: EntryEditor, at date: Date = Date()) -> Bool {
        guard editor.canSave, let myEntries, let term = editor.termKey else { return false }
        let id = editor.editing?.id ?? EntryID.make(from: editor.draft.name, existing: Set(myEntries.entries.map(\.id)))
        guard let entry = editor.entry(id: id) else { return false }
        var entries = myEntries.entries
        if let index = entries.firstIndex(where: { $0.id == id }) {
            entries[index] = entry
        } else {
            entries.append(entry)
        }
        let oldTerm = editor.editing?.termKey
        let moves = oldTerm.map { old in old != term && !session.library.sources(for: old).contains { $0.packID != myEntries.id } } ?? false
        let saved = change {
            try database.saveMyEntries(entries)
            if let phrase = editor.correctionToSave {
                try database.add(Correction(phrase: phrase, term: term, createdAt: date))
            }
            if moves, let oldTerm {
                try database.moveTermData(from: oldTerm, to: term)
                session.reloadPreferences()
            }
        }
        guard saved else { return false }
        let fromStrip = if case .strip = editor.origin { true } else { false }
        let message = editor.editing == nil ? "Added \(entry.name) to My Entries." : "Saved \(entry.name)."
        if myEntries.isEnabled {
            session.showSaved(term, fromStrip: fromStrip)
            toast = EntryToast(message: message)
        } else {
            session.cancelSelection()
            toast = EntryToast(message: "\(message) My Entries is turned off, so it won't be detected.")
        }
        return true
    }

    /// Deletes an entry from My Entries. Its corrections, mute, and pins are kept, because they belong to the term.
    public func deleteEntry(id: String) {
        guard let myEntries, let entry = myEntries.entries.first(where: { $0.id == id }) else { return }
        if change({ try database.saveMyEntries(myEntries.entries.filter { $0.id != id }) }) {
            toast = EntryToast(message: "Deleted \(entry.name) from My Entries.", deleted: entry)
        }
    }

    /// Puts back the entry the current toast says was deleted, unless an entry with its id or term was added since.
    public func undoDelete() {
        guard let entry = toast?.deleted, let myEntries else { return }
        toast = nil
        guard !myEntries.entries.contains(where: { $0.id == entry.id || $0.termKey == entry.termKey }) else { return }
        change { try database.saveMyEntries(myEntries.entries + [entry]) }
    }

    // MARK: Searching
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
Replace:
```swift
            corrections = try database.corrections()
            session.replaceLibrary(ContentLibrary(packs: try database.enabledPacks(), corrections: corrections))
```
With:
```swift
            corrections = try database.corrections()
            myEntries = try database.myEntries()
            session.replaceLibrary(ContentLibrary(packs: try database.enabledPacks(), corrections: corrections))
```

- [ ] **Step 4: Run the tests to see them pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "Test run with|error:"`
Expected: 139 `LiveSession` tests (was 128) and 8 `AppUI` tests pass.

- [ ] **Step 5: Check that the rename test guards the move**

In `PackManager.save`, temporarily change `if moves, let oldTerm {` to `if false, let oldTerm {`, then run the same command. Expected: `aRenameMovesCorrectionsTheMuteAndPinsToTheNewTerm` fails. Undo that one change by editing it back (don't use `git checkout`, which would also discard this task's uncommitted work), and run the command again: 139 and 8 pass.

- [ ] **Step 6: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Save, delete, and rename My Entries"
```

---

### Task 5: The entry form and New term… on the strip

**Files:**
- Create: `Sources/AppUI/EntryFormView.swift`
- Modify: `Sources/AppUI/TranscriptStripView.swift`, `Sources/AppUI/MainScreen.swift`, `Sources/AppUI/CorrectionViews.swift`, `Sources/AppUI/AppRootView.swift`, `Sources/AppUI/PackViews.swift`
- Test: `App/RulesLawyerUITests/EntriesUITests.swift`

**Interfaces:**
- Consumes: Task 4's `PackManager` and `SessionModel` API, and Task 3's `EntryEditor`.
- Produces:
  - `EntryFormView(editor:session:packs:onAddCorrection:)`. Identifiers: `entryNameField`, `entryCategoryPicker`, `entryTextField`, `moreDetails`, `editDuplicateButton`, `addCorrectionInsteadButton`, `heardTextToggle`, `cancelEntryButton`, and `saveEntryButton`.
  - `EntryToastView(toast:packs:)`, identifier `entryToast`, with `undoDeleteButton` after a delete. It hides itself after five seconds.
  - `TranscriptStripView(session:onTreatAs:onNewTerm:)`, with `newTermButton` between **Treat as…** and **Cancel**.
  - `CorrectionPickerView(session:packs:phrase:startingTerm:)`: with a starting term, it opens on that term's confirm screen. The form's correction offer uses it.
  - `AppLaunch.make` creates My Entries after installing the built-in pack.
  - Content packs offers no swipe-to-delete for My Entries, as for the built-in pack.

**Why a custom category list:** in the simulator, a menu picker inside the form sheet didn't take the tapped option in UI tests (the existing "Resume the feed after" menu picker in Settings behaves the same way), and the system's navigation-link picker doesn't go back to the form after a pick. `CategoryList` sets the category and goes back.

- [ ] **Step 1: Write the failing UI test**

**File: `App/RulesLawyerUITests/EntriesUITests.swift`**
```swift
import XCTest

final class EntriesUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testANewTermFromTheStripIsSavedAndLightsUpWhatWasHeard() {
        let app = launchAndPause(once: "dash")
        app.staticTexts["vein"].press(forDuration: 1)
        let newTerm = app.buttons["newTermButton"]
        XCTAssertTrue(newTerm.waitForExistence(timeout: 5))
        newTerm.tap()

        let name = app.textFields["entryNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "vein")
        XCTAssertFalse(app.buttons["saveEntryButton"].isEnabled)
        name.tap()
        name.typeText(" of the Earth")
        choose("Spell", in: app.buttons["entryCategoryPicker"], app: app)
        let text = app.textFields["entryTextField"]
        text.tap()
        text.typeText("Stone grips the target.")

        let heard = app.switches["heardTextToggle"]
        XCTAssertTrue(heard.waitForExistence(timeout: 5))
        XCTAssertEqual(heard.label, "Also match what was heard: “vein”")
        XCTAssertEqual(heard.value as? String, "1")
        app.buttons["saveEntryButton"].tap()

        XCTAssertTrue(app.buttons["feedRow.vein of the Earth"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Added vein of the Earth to My Entries."].exists)
        XCTAssertTrue(app.buttons["vein"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["newTermButton"].exists)
    }

    /// Picks an option from a picker that pushes its list, and waits to be back on the form.
    @MainActor
    private func choose(_ option: String, in picker: XCUIElement, app: XCUIApplication) {
        picker.tap()
        let item = app.buttons[option]
        XCTAssertTrue(item.waitForExistence(timeout: 5))
        item.tap()
        let chosen = expectation(for: NSPredicate(format: "label ENDSWITH %@", option), evaluatedWith: picker)
        wait(for: [chosen], timeout: 5)
    }

    /// Listens to the demo until `word` appears, then pauses. Pausing clears the line in progress, so `word` should
    /// come from the demo line after the last one the test needs.
    @MainActor
    private func launchAndPause(once word: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-resetDemoData", "-showLiveTranscript", "YES", "-transcriptStripCollapsed", "NO"]
        app.launch()

        app.buttons["listeningButton"].tap()
        XCTAssertTrue(app.staticTexts["vein"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.descendants(matching: .any)[word].waitForExistence(timeout: 30))
        app.buttons["listeningButton"].tap()
        return app
    }
}
```

- [ ] **Step 2: Run it to see it fail**

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -derivedDataPath /tmp/rules-lawyer-dd test -only-testing:RulesLawyerUITests/EntriesUITests 2>&1 | grep -E "error:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)"`
Expected: `testANewTermFromTheStripIsSavedAndLightsUpWhatWasHeard` fails waiting for `newTermButton`.

- [ ] **Step 3: Add the form**

**File: `Packages/RulesLawyerApp/Sources/AppUI/EntryFormView.swift`**
```swift
import LiveSession
import RulesContent
import SwiftUI

/// The entry form, for adding a term to My Entries or editing one. Listening continues while it's open,
/// and the feed stays held.
struct EntryFormView: View {
    @State private var editor: EntryEditor
    let session: SessionModel
    let packs: PackManager
    /// The name already matches a term, and the user chose to add a correction to it instead: the phrase and the term.
    let onAddCorrection: (String, TermKey) -> Void
    @State private var showingDetails = false
    @State private var confirmingDiscard = false
    @Environment(\.dismiss) private var dismiss

    init(editor: EntryEditor, session: SessionModel, packs: PackManager, onAddCorrection: @escaping (String, TermKey) -> Void = { _, _ in }) {
        _editor = State(initialValue: editor)
        self.session = session
        self.packs = packs
        self.onAddCorrection = onAddCorrection
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $editor.draft.name)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("entryNameField")
                    NavigationLink {
                        CategoryList(selection: $editor.draft.category)
                    } label: {
                        LabeledContent("Category", value: editor.draft.category?.displayName ?? "Choose")
                    }
                    .accessibilityIdentifier("entryCategoryPicker")
                    TextField("Text", text: $editor.draft.body, axis: .vertical)
                        .lineLimit(5...14)
                        .accessibilityIdentifier("entryTextField")
                } footer: {
                    Text("The text can use **bold**, *italic*, and lists.")
                }
                messages
                Section {
                    DisclosureGroup("More details", isExpanded: $showingDetails) {
                        TextField("Subtitle, such as “Necromancy cantrip”", text: $editor.draft.subtitle)
                        TextField("Aliases, one per line", text: $editor.draft.aliases, axis: .vertical)
                            .autocorrectionDisabled()
                        TextField("Source", text: $editor.draft.source)
                        LabeledContent("Display size") {
                            Picker("Display size", selection: $editor.draft.displaySize) {
                                Text("Automatic").tag(DisplaySize?.none)
                                Text("Card").tag(Optional(DisplaySize.card))
                                Text("Chip").tag(Optional(DisplaySize.chip))
                            }
                            .pickerStyle(.segmented)
                            .fixedSize()
                        }
                        ForEach($editor.draft.facts) { $fact in
                            HStack {
                                TextField("Label", text: $fact.label).frame(maxWidth: 180)
                                TextField("Value", text: $fact.value)
                            }
                        }
                        .onDelete { editor.draft.facts.remove(atOffsets: $0) }
                        Button("Add fact", systemImage: "plus") { editor.draft.facts.append(FactRow(label: "")) }
                    }
                    .accessibilityIdentifier("moreDetails")
                }
            }
            .navigationTitle(editor.editing.map { "Edit \($0.name)" } ?? "New term")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { editor.isDirty ? confirmingDiscard = true : dismiss() }
                        .accessibilityIdentifier("cancelEntryButton")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if packs.save(editor) { dismiss() }
                    }
                    .disabled(!editor.canSave)
                    .accessibilityIdentifier("saveEntryButton")
                }
            }
            .confirmationDialog("Discard this entry?", isPresented: $confirmingDiscard, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { dismiss() }
            }
        }
        .interactiveDismissDisabled(editor.isDirty)
        .modifier(PackNoticePresenter(packs: packs, isActive: true))
        .onAppear { session.holdsFeed = true }
        .onDisappear { session.holdsFeed = false }
    }

    @ViewBuilder private var messages: some View {
        if let duplicate = editor.duplicate, let message = editor.duplicateMessage {
            Section {
                Label(message, systemImage: "nosign")
                Button("Edit that one") {
                    if let other = packs.editor(for: .editing(duplicate)) { editor = other }
                }
                .accessibilityIdentifier("editDuplicateButton")
            }
        }
        if let note = editor.otherPackNote {
            Section {
                Label(note, systemImage: "info.circle")
            }
        }
        if let term = editor.correctionOffer, let message = editor.correctionOfferMessage, case .strip(let phrase) = editor.origin {
            Section {
                Label(message, systemImage: "questionmark.circle")
                Button("Add a correction instead") {
                    onAddCorrection(phrase, term)
                    dismiss()
                }
                .accessibilityIdentifier("addCorrectionInsteadButton")
            }
        }
        if let heard = editor.heardText {
            Section {
                Toggle("Also match what was heard: “\(heard)”", isOn: $editor.savesHeardText)
                    .accessibilityIdentifier("heardTextToggle")
                if let warning = editor.heardTextWarning {
                    Label(warning, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(Theme.gold)
                }
            }
        }
    }
}

/// The categories to choose from. Choosing one goes back to the form.
private struct CategoryList: View {
    @Binding var selection: TermCategory?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List(TermCategory.allCases, id: \.self) { category in
            Button {
                selection = category
                dismiss()
            } label: {
                HStack {
                    Text(category.displayName)
                    Spacer()
                    if selection == category { Image(systemName: "checkmark").accessibilityHidden(true) }
                }
                .contentShape(Rectangle())
            }
            .foregroundStyle(.primary)
            .accessibilityAddTraits(selection == category ? .isSelected : [])
        }
        .navigationTitle("Category")
    }
}

/// "Added Toll the Dead to My Entries." It hides after five seconds. After a delete, it offers Undo.
struct EntryToastView: View {
    let toast: EntryToast
    let packs: PackManager

    var body: some View {
        HStack(spacing: 16) {
            Text(toast.message)
            if toast.deleted != nil {
                Button("Undo") { packs.undoDelete() }
                    .bold()
                    .foregroundStyle(Theme.gold)
                    .accessibilityIdentifier("undoDeleteButton")
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: Capsule())
        .padding(.bottom, 16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("entryToast")
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .task(id: toast.id) {
            try? await Task.sleep(for: .seconds(5))
            if packs.toast?.id == toast.id { packs.toast = nil }
        }
    }
}
```

- [ ] **Step 4: Add New term… to the strip**

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/TranscriptStripView.swift`**
Replace:
```swift
/// It follows the newest text until the user scrolls back, and returns when they jump back or the feed resumes.
/// Long-pressing a finalized word selects it, to save as a correction.
struct TranscriptStripView: View {
    let session: SessionModel
    /// Opens the correction picker for the selected phrase.
    let onTreatAs: (String) -> Void
    @AppStorage(SettingsKey.transcriptCollapsed) private var collapsed = false
```
With:
```swift
/// It follows the newest text until the user scrolls back, and returns when they jump back or the feed resumes.
/// Long-pressing a finalized word selects it, to save as a correction or a new term.
struct TranscriptStripView: View {
    let session: SessionModel
    /// Opens the correction picker for the selected phrase.
    let onTreatAs: (String) -> Void
    /// Opens the entry form, named after the selected phrase.
    let onNewTerm: (String) -> Void
    @AppStorage(SettingsKey.transcriptCollapsed) private var collapsed = false
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/TranscriptStripView.swift`**
Replace:
```swift
            .accessibilityIdentifier("treatAsButton")
            Button("Cancel") { session.cancelSelection() }
```
With:
```swift
            .accessibilityIdentifier("treatAsButton")
            Button("New term…") {
                if let text = session.selectedText { onNewTerm(text) }
            }
            .buttonStyle(.bordered)
            .tint(Theme.gold)
            .accessibilityIdentifier("newTermButton")
            Button("Cancel") { session.cancelSelection() }
```

- [ ] **Step 5: Let the picker open on a term**

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/CorrectionViews.swift`**
Replace:
```swift
/// "Treat as…": picks the term a misheard phrase should find. Suggestions show until the user searches.
struct CorrectionPickerView: View {
    let session: SessionModel
    let packs: PackManager
    let phrase: String
    @State private var query = ""
```
With:
```swift
/// "Treat as…": picks the term a misheard phrase should find. Suggestions show until the user searches.
/// With a starting term, it opens on the confirm screen for that term.
struct CorrectionPickerView: View {
    let session: SessionModel
    let packs: PackManager
    let phrase: String
    @State private var path: [TermKey]
    @State private var query = ""
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/CorrectionViews.swift`**
Replace:
```swift
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
```
With:
```swift
    @Environment(\.dismiss) private var dismiss

    init(session: SessionModel, packs: PackManager, phrase: String, startingTerm: TermKey? = nil) {
        self.session = session
        self.packs = packs
        self.phrase = phrase
        _path = State(initialValue: startingTerm.map { [$0] } ?? [])
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
```

- [ ] **Step 6: Present the form and the toast**

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
import LiveSession
import SwiftUI
```
With:
```swift
import LiveSession
import RulesContent
import SwiftUI
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
#endif

/// The phrase the correction picker was opened for.
private struct CorrectionPhrase: Identifiable {
    let id = UUID()
    let text: String
}
```
With:
```swift
#endif

/// The phrase the correction picker was opened for, and the term to open it on, if one was already chosen.
private struct CorrectionPhrase: Identifiable {
    let id = UUID()
    let text: String
    var term: TermKey?
}

/// An open entry form.
private struct EntryForm: Identifiable {
    let id = UUID()
    let editor: EntryEditor
}
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
    @State private var correctionPhrase: CorrectionPhrase?

    var body: some View {
```
With:
```swift
    @State private var correctionPhrase: CorrectionPhrase?
    @State private var entryForm: EntryForm?
    /// The correction picker to open once the entry form has closed.
    @State private var correctionAfterForm: CorrectionPhrase?

    var body: some View {
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
                    MuteToastView(toast: toast) { session.undoMute() }
                }
            }
            .animation(.default, value: session.muteToast)
            if showLiveTranscript {
                TranscriptStripView(session: session) { correctionPhrase = CorrectionPhrase(text: $0) }
            }
```
With:
```swift
                    MuteToastView(toast: toast) { session.undoMute() }
                } else if let toast = packs.toast, !showingSettings {
                    EntryToastView(toast: toast, packs: packs)
                }
            }
            .animation(.default, value: session.muteToast)
            .animation(.default, value: packs.toast)
            if showLiveTranscript {
                TranscriptStripView(session: session) {
                    correctionPhrase = CorrectionPhrase(text: $0)
                } onNewTerm: {
                    openForm(.strip($0))
                }
            }
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
                session.touch()
                if correctionPhrase == nil { session.cancelSelection() }
            }
```
With:
```swift
                session.touch()
                if correctionPhrase == nil, entryForm == nil { session.cancelSelection() }
            }
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
        .sheet(item: $correctionPhrase, onDismiss: { session.cancelSelection() }) { phrase in
            CorrectionPickerView(session: session, packs: packs, phrase: phrase.text)
        }
        .modifier(PackNoticePresenter(packs: packs, isActive: !showingSettings))
        .task {
```
With:
```swift
        .sheet(item: $correctionPhrase, onDismiss: { session.cancelSelection() }) { phrase in
            CorrectionPickerView(session: session, packs: packs, phrase: phrase.text, startingTerm: phrase.term)
        }
        .sheet(item: $entryForm, onDismiss: {
            if let next = correctionAfterForm {
                correctionAfterForm = nil
                correctionPhrase = next
            } else {
                session.cancelSelection()
            }
        }) { form in
            EntryFormView(editor: form.editor, session: session, packs: packs) { phrase, term in
                correctionAfterForm = CorrectionPhrase(text: phrase, term: term)
            }
        }
        .modifier(PackNoticePresenter(packs: packs, isActive: !showingSettings && entryForm == nil))
        .task {
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
            #endif
        }
    }

    private var isSearching: Bool {
```
With:
```swift
            #endif
        }
    }

    private func openForm(_ origin: EntryOrigin) {
        if let editor = packs.editor(for: origin) { entryForm = EntryForm(editor: editor) }
    }

    private var isSearching: Bool {
```

- [ ] **Step 7: Create My Entries at launch, and keep it from being deleted**

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/AppRootView.swift`**
Replace:
```swift
            try database.installBuiltIn(Data(contentsOf: url))
            let preferences = DatabasePreferencesStore(database: database)
```
With:
```swift
            try database.installBuiltIn(Data(contentsOf: url))
            try database.createMyEntriesIfNeeded()
            let preferences = DatabasePreferencesStore(database: database)
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/PackViews.swift`**
Replace:
```swift
                    .accessibilityIdentifier("packToggle.\(pack.id)")
                    .deleteDisabled(pack.isBuiltIn)
                }
```
With:
```swift
                    .accessibilityIdentifier("packToggle.\(pack.id)")
                    .deleteDisabled(pack.isBuiltIn || pack.isEditable)
                }
```

- [ ] **Step 8: Build, then run the UI test to see it pass**

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/rules-lawyer-dd build 2>&1 | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)" | sort -u`
Expected: "BUILD SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found."

Then run Step 2's command. Expected: the test passes, then "TEST SUCCEEDED".

- [ ] **Step 9: Commit**

```bash
git add Packages/RulesLawyerApp App/RulesLawyerUITests
git commit -m "Add the entry form and New term on the strip"
```

---

### Task 6: The other ways to add an entry

**Files:**
- Modify: `Sources/AppUI/CorrectionViews.swift`, `Sources/AppUI/SearchViews.swift`, `Sources/AppUI/FeedListView.swift`, `Sources/AppUI/ReaderView.swift`, `Sources/AppUI/MainScreen.swift`, `Sources/AppUI/EntryFormView.swift`, `Sources/AppUI/SettingsView.swift`, `Sources/LiveSession/DemoScript.swift`
- Create: `Sources/AppUI/MyEntriesListView.swift`
- Test: `App/RulesLawyerUITests/EntriesUITests.swift`

**Interfaces:**
- Consumes: Task 5's form and `EntryOrigin`'s `.search`, `.notFound`, `.settings`, and `.editing`.
- Produces:
  - `CorrectionPickerView(…, onNewTerm:)`: a search with no results offers **New term “vein”** (`newTermFromPickerButton`). `MainScreen` opens the form once the picker has closed.
  - `SearchResultsView(session:packs:query:onAdd:)`: no results offers **Add “text”** (`addSearchTextButton`). The label still begins "No Results", which `PacksUITests` checks.
  - `FeedListView(session:onAdd:)` and `ReaderView(session:onAdd:)`: a "Couldn't find" item has **Add** (`addNotFoundButton` in the feed, `addNotFoundReaderButton` in the reader).
  - `EntryForm` (an open form) moves from `MainScreen` to `EntryFormView.swift`, so Settings can use it.
  - `MyEntriesListView(session:packs:)`: sorted by name, `myEntry.<name>` rows, `addEntryButton`, swipe to delete, the toast with Undo, and the empty state "No entries yet". `SettingsView` links it with `myEntriesLink`, below Content packs.

- [ ] **Step 1: Write the failing UI tests**

**Edit: `App/RulesLawyerUITests/EntriesUITests.swift`**
Replace:
```swift
    }

    /// Picks an option from a picker that pushes its list, and waits to be back on the form.
```
With:
```swift
    }

    @MainActor
    func testTreatAsWithNoResultsOffersANewTerm() {
        let app = launchAndPause(once: "dash")
        app.staticTexts["vein"].press(forDuration: 1)
        let treatAs = app.buttons["treatAsButton"]
        XCTAssertTrue(treatAs.waitForExistence(timeout: 5))
        treatAs.tap()
        let search = app.searchFields["Search terms"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("zzz")
        let newTerm = app.buttons["newTermFromPickerButton"]
        XCTAssertTrue(newTerm.waitForExistence(timeout: 5))
        XCTAssertEqual(newTerm.label, "New term “vein”")
        newTerm.tap()

        let name = app.textFields["entryNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "vein")
    }

    @MainActor
    func testTheCouldntFindCardAddsTheTermWithoutTheCategoryWord() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-demoFast", "-resetDemoData"]
        app.launch()
        app.buttons["listeningButton"].tap()
        let add = app.buttons["addNotFoundButton"]
        XCTAssertTrue(add.waitForExistence(timeout: 30))
        add.tap()

        let name = app.textFields["entryNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        XCTAssertEqual(name.value as? String, "toll the dead")
        XCTAssertEqual(app.buttons["entryCategoryPicker"].label, "Category, Spell")
        let text = app.textFields["entryTextField"]
        text.tap()
        text.typeText("A dolorous bell.")
        app.buttons["saveEntryButton"].tap()

        XCTAssertTrue(app.buttons["feedRow.toll the dead"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testAnEntryAddedInSettingsIsFoundBySearch() {
        let app = XCUIApplication()
        app.launchArguments = ["-demo", "-resetDemoData"]
        app.launch()
        app.buttons["settingsButton"].tap()
        app.buttons["myEntriesLink"].tap()
        XCTAssertTrue(app.staticTexts["No entries yet"].waitForExistence(timeout: 5))
        app.buttons["addEntryButton"].tap()

        let name = app.textFields["entryNameField"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Toll the Dead")
        choose("Spell", in: app.buttons["entryCategoryPicker"], app: app)
        let text = app.textFields["entryTextField"]
        text.tap()
        text.typeText("A dolorous bell.")
        app.buttons["saveEntryButton"].tap()

        XCTAssertTrue(app.buttons["myEntry.Toll the Dead"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Added Toll the Dead to My Entries."].exists)
        app.navigationBars.buttons["Settings"].tap()
        app.buttons["Done"].tap()

        let field = app.textFields["searchField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("toll the")
        XCTAssertTrue(app.buttons["searchResult.Toll the Dead"].waitForExistence(timeout: 5))
    }

    /// Picks an option from a picker that pushes its list, and waits to be back on the form.
```

- [ ] **Step 2: Run them to see them fail**

Run Task 5's Step 2 command. Expected: the strip test passes; `testTreatAsWithNoResultsOffersANewTerm`, `testTheCouldntFindCardAddsTheTermWithoutTheCategoryWord`, and `testAnEntryAddedInSettingsIsFoundBySearch` fail waiting for their buttons.

- [ ] **Step 3: New term from Treat as… with no results**

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/CorrectionViews.swift`**
Replace:
```swift
    let phrase: String
    @State private var path: [TermKey]
```
With:
```swift
    let phrase: String
    /// The search found nothing, and the user chose to add the phrase as a new term. The picker closes itself.
    let onNewTerm: () -> Void
    @State private var path: [TermKey]
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/CorrectionViews.swift`**
Replace:
```swift
    @Environment(\.dismiss) private var dismiss

    init(session: SessionModel, packs: PackManager, phrase: String, startingTerm: TermKey? = nil) {
        self.session = session
        self.packs = packs
        self.phrase = phrase
        _path = State(initialValue: startingTerm.map { [$0] } ?? [])
```
With:
```swift
    @Environment(\.dismiss) private var dismiss

    init(session: SessionModel, packs: PackManager, phrase: String, startingTerm: TermKey? = nil, onNewTerm: @escaping () -> Void = {}) {
        self.session = session
        self.packs = packs
        self.phrase = phrase
        self.onNewTerm = onNewTerm
        _path = State(initialValue: startingTerm.map { [$0] } ?? [])
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/CorrectionViews.swift`**
Replace:
```swift
            if searching, results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
```
With:
```swift
            if searching, results.isEmpty {
                ContentUnavailableView {
                    Label("No Results for “\(query)”", systemImage: "magnifyingglass")
                } description: {
                    Text("If no pack has it, add it as a new term.")
                } actions: {
                    Button("New term “\(phrase)”") {
                        onNewTerm()
                        dismiss()
                    }
                    .accessibilityIdentifier("newTermFromPickerButton")
                }
            }
```

- [ ] **Step 4: Add from an empty search and from "Couldn't find"**

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/SearchViews.swift`**
Replace:
```swift
    let query: String
    @State private var results: [TermKey] = []
```
With:
```swift
    let query: String
    /// Nothing matched, and the user chose to add the search text to My Entries.
    let onAdd: () -> Void
    @State private var results: [TermKey] = []
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/SearchViews.swift`**
Replace:
```swift
            if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
```
With:
```swift
            if results.isEmpty {
                ContentUnavailableView {
                    Label("No Results for “\(query)”", systemImage: "magnifyingglass")
                } description: {
                    Text("If no pack has it, add it to My Entries.")
                } actions: {
                    Button("Add “\(query.trimmingCharacters(in: .whitespaces))”", action: onAdd)
                        .accessibilityIdentifier("addSearchTextButton")
                }
            }
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/FeedListView.swift`**
Replace:
```swift
    let session: SessionModel
    @State private var confirmingClear = false
```
With:
```swift
    let session: SessionModel
    /// **Add** on a "Couldn't find" row: the request as it was heard.
    let onAdd: (String) -> Void
    @State private var confirmingClear = false
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/FeedListView.swift`**
Replace:
```swift
                        ForEach(session.feed.pinned) { item in
                            FeedItemRow(session: session, item: item, now: context.date, isPinned: true)
                        }
```
With:
```swift
                        ForEach(session.feed.pinned) { item in
                            FeedItemRow(session: session, item: item, now: context.date, isPinned: true, onAdd: onAdd)
                        }
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/FeedListView.swift`**
Replace:
```swift
                            case .item(let item):
                                FeedItemRow(session: session, item: item, now: context.date, isPinned: false)
                            case .chipGroup(let items):
```
With:
```swift
                            case .item(let item):
                                FeedItemRow(session: session, item: item, now: context.date, isPinned: false, onAdd: onAdd)
                            case .chipGroup(let items):
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/FeedListView.swift`**
Replace:
```swift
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
```
With:
```swift
    let isPinned: Bool
    let onAdd: (String) -> Void

    var body: some View {
        let title = session.title(for: item.id)
        HStack {
            Button { session.select(item.id) } label: {
                content(title: title)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("feedRow.\(title)")
            if case .notFound(let query) = item.id {
                Button("Add") { onAdd(query) }
                    .buttonStyle(.bordered)
                    .tint(Theme.gold)
                    .accessibilityIdentifier("addNotFoundButton")
            }
        }
        .listRowBackground(session.feed.selection == item.id ? Color.white.opacity(0.1) : Color.clear)
        .modifier(FeedItemActions(session: session, key: item.id))
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/ReaderView.swift`**
Replace:
```swift
    let session: SessionModel

    var body: some View {
```
With:
```swift
    let session: SessionModel
    /// **Add** on a "Couldn't find" card: the request as it was heard.
    let onAdd: (String) -> Void

    var body: some View {
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/ReaderView.swift`**
Replace:
```swift
                case .notFound(let query)?:
                    ContentUnavailableView("Couldn't find “\(query)”", systemImage: "questionmark.circle", description: Text("No entry in your packs matches what was asked."))
                case nil:
```
With:
```swift
                case .notFound(let query)?:
                    ContentUnavailableView {
                        Label("Couldn't find “\(query)”", systemImage: "questionmark.circle")
                    } description: {
                        Text("No entry in your packs matches what was asked.")
                    } actions: {
                        Button("Add") { onAdd(query) }
                            .buttonStyle(.bordered)
                            .tint(Theme.gold)
                            .accessibilityIdentifier("addNotFoundReaderButton")
                    }
                case nil:
```

- [ ] **Step 5: Wire them up in the main screen**

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/EntryFormView.swift`**
Replace:
```swift
import SwiftUI

/// The entry form, for adding a term to My Entries or editing one. Listening continues while it's open,
```
With:
```swift
import SwiftUI

/// An open entry form.
struct EntryForm: Identifiable {
    let id = UUID()
    let editor: EntryEditor
}

/// The entry form, for adding a term to My Entries or editing one. Listening continues while it's open,
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
    var term: TermKey?
}

/// An open entry form.
private struct EntryForm: Identifiable {
    let id = UUID()
    let editor: EntryEditor
}
```
With:
```swift
    var term: TermKey?
}
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
    @State private var correctionAfterForm: CorrectionPhrase?

    var body: some View {
```
With:
```swift
    @State private var correctionAfterForm: CorrectionPhrase?
    /// The entry form to open once the correction picker has closed.
    @State private var formAfterPicker: EntryOrigin?

    var body: some View {
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
                        if isSearching {
                            SearchResultsView(session: session, packs: packs, query: searchText)
                        } else {
                            FeedListView(session: session)
                        }
                    }
                    .frame(width: geometry.size.width * 0.36)
                    Divider()
                    ReaderView(session: session)
                }
```
With:
```swift
                        if isSearching {
                            SearchResultsView(session: session, packs: packs, query: searchText) {
                                openForm(.search(searchText))
                            }
                        } else {
                            FeedListView(session: session) { openForm(.notFound($0)) }
                        }
                    }
                    .frame(width: geometry.size.width * 0.36)
                    Divider()
                    ReaderView(session: session) { openForm(.notFound($0)) }
                }
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`**
Replace:
```swift
        .sheet(isPresented: $showingSettings) { SettingsView(session: session, packs: packs) }
        .sheet(item: $correctionPhrase, onDismiss: { session.cancelSelection() }) { phrase in
            CorrectionPickerView(session: session, packs: packs, phrase: phrase.text, startingTerm: phrase.term)
        }
```
With:
```swift
        .sheet(isPresented: $showingSettings) { SettingsView(session: session, packs: packs) }
        .sheet(item: $correctionPhrase, onDismiss: {
            if let origin = formAfterPicker {
                formAfterPicker = nil
                openForm(origin)
            } else {
                session.cancelSelection()
            }
        }) { phrase in
            CorrectionPickerView(session: session, packs: packs, phrase: phrase.text, startingTerm: phrase.term) {
                formAfterPicker = .strip(phrase.text)
            }
        }
```

- [ ] **Step 6: Settings → My Entries**

**File: `Packages/RulesLawyerApp/Sources/AppUI/MyEntriesListView.swift`**
```swift
import LiveSession
import RulesContent
import SwiftUI

/// Settings → My Entries: the terms the user added. Tapping one edits it, and swiping deletes it, with Undo.
struct MyEntriesListView: View {
    let session: SessionModel
    let packs: PackManager
    @State private var form: EntryForm?

    var body: some View {
        let entries = entries
        List {
            ForEach(entries) { entry in
                Button { open(.editing(entry)) } label: {
                    HStack(spacing: 8) {
                        Text(entry.name).font(.body.weight(.semibold))
                        CategoryTag(category: entry.category)
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .foregroundStyle(.primary)
                .accessibilityIdentifier("myEntry.\(entry.name)")
            }
            .onDelete { offsets in
                for offset in offsets { packs.deleteEntry(id: entries[offset].id) }
            }
        }
        .overlay {
            if entries.isEmpty {
                ContentUnavailableView(
                    "No entries yet",
                    systemImage: "square.and.pencil",
                    description: Text("Add a term your packs don't have, or long-press words in the live transcript and choose New term….")
                )
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = packs.toast {
                EntryToastView(toast: toast, packs: packs)
            }
        }
        .animation(.default, value: packs.toast)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Add term", systemImage: "plus") { open(.settings) }
                    .accessibilityIdentifier("addEntryButton")
            }
        }
        .navigationTitle("My Entries")
        .sheet(item: $form) { form in
            EntryFormView(editor: form.editor, session: session, packs: packs)
        }
    }

    private var entries: [Entry] {
        (packs.myEntries?.entries ?? []).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func open(_ origin: EntryOrigin) {
        if let editor = packs.editor(for: origin) { form = EntryForm(editor: editor) }
    }
}
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/SettingsView.swift`**
Replace:
```swift
import SwiftUI

/// Settings: Listening, and Content with packs and corrections. The other sections arrive with the settings step.
struct SettingsView: View {
```
With:
```swift
import SwiftUI

/// Settings: Listening, and Content with packs, My Entries, and corrections. The other sections arrive with the settings step.
struct SettingsView: View {
```

**Edit: `Packages/RulesLawyerApp/Sources/AppUI/SettingsView.swift`**
Replace:
```swift
                        .accessibilityIdentifier("contentPacksLink")
                    NavigationLink("Corrections") { CorrectionsListView(session: session, packs: packs) }
```
With:
```swift
                        .accessibilityIdentifier("contentPacksLink")
                    NavigationLink("My Entries") { MyEntriesListView(session: session, packs: packs) }
                        .accessibilityIdentifier("myEntriesLink")
                    NavigationLink("Corrections") { CorrectionsListView(session: session, packs: packs) }
```

**Edit: `Packages/RulesLawyerApp/Sources/LiveSession/DemoScript.swift`**
Replace:
```swift
/// cards, chips, a fuzzy match ("Eldridge blast"), voice commands, a line with no matches, and a "Couldn't find."
/// `CorrectionsUITests` relies on the wording of the "vein", "dash", and "concentrating" lines.
public enum DemoScript {
```
With:
```swift
/// cards, chips, a fuzzy match ("Eldridge blast"), voice commands, a line with no matches, and a "Couldn't find."
/// `CorrectionsUITests` and `EntriesUITests` rely on the wording of the "vein", "dash", "concentrating", and "toll the dead" lines.
public enum DemoScript {
```

- [ ] **Step 7: Run the UI tests to see them pass**

Run Task 5's Step 2 command. Expected: all 4 `EntriesUITests` pass, then "TEST SUCCEEDED".

- [ ] **Step 8: Commit**

```bash
git add Packages/RulesLawyerApp App/RulesLawyerUITests
git commit -m "Add the other ways to add an entry"
```

---

### Task 7: Verify everything

- [ ] **Step 1: Run every package's tests**

Run: `for p in RulesLawyerCore PackStore Listening RulesLawyerApp; do echo "== $p"; swift test --package-path Packages/$p 2>&1 | grep -E "Test run with|error:"; done`
Expected: `RulesLawyerCore` has 76, 27, and 51 tests; `PackStore` 47; `Listening` 18; `RulesLawyerApp` 139 and 8. All pass.

- [ ] **Step 2: Build for iOS**

Run Task 5's Step 8 build command. Expected: "BUILD SUCCEEDED", with only the allowed AppIntents warning.

- [ ] **Step 3: Run all UI tests, twice**

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -derivedDataPath /tmp/rules-lawyer-dd test 2>&1 | grep -E "error:|warning:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)"`
Expected: 18 test cases pass (4 in `CorrectionsUITests`, 4 in `EntriesUITests`, 2 in `LiveStripUITests`, 3 in `MainScreenUITests`, 3 in `PacksUITests`, 2 in `TranscriptScrollUITests`), then "TEST SUCCEEDED". The only allowed warning is the AppIntents one. Run it a second time; it must pass again.

- [ ] **Step 4: Report**

Report the counts, and stop. Task 8 is for the owner.

---

### Task 8: Check on the iPad (owner, by hand)

An agent can't do this task. Agents executing this plan stop after Task 7 and report.

Build and run the `RulesLawyer` scheme on the iPad from Xcode, open the live transcript to three lines, and start listening.

- [ ] **New term… from the strip:** say "I cast tol the dead on the goblin" and pause. Long-press "tol", tap "the" and "dead", and tap **New term…**. The form opens with "tol the dead", and the feed stays still while it's open, even past the resume time.
- [ ] **The form:** fix the name to "Toll the Dead", pick Spell (the list goes back to the form), and type some text with a **bold** word. Open **More details**: Casting time, Range, Components, and Duration are suggested. The heard-text box is checked: "Also match what was heard: “tol the dead”". Tap **Save**. Toll the Dead opens in the reader, "tol the dead" lights up in the strip, and a toast says it was added.
- [ ] **It matches now:** say "I cast tol the dead again." Toll the Dead is heard. Say "Rules lawyer, look up toll the dead." It's marked Asked.
- [ ] **Cancel:** open **New term…** again, type a letter, and tap **Cancel**. It asks "Discard this entry?" Swiping the sheet down does nothing until you discard.
- [ ] **A term that already matches:** select "fireball" in the strip and tap **New term…**. The form says it already matches Fireball and offers **Add a correction instead**, which opens Treat as… on Fireball's confirm screen.
- [ ] **Treat as… with no results:** select a word, tap **Treat as…**, and search "zzz". **New term “…”** opens the form with the selection.
- [ ] **Search:** search "steady hands". **Add “steady hands”** opens the form with that name.
- [ ] **Couldn't find:** say "Rules lawyer, look up the moonbeam spell" if the SRD lacks it, or any spell it lacks. On the "Couldn't find" card, **Add** opens the form with the name and Spell already chosen, in both the feed and the reader.
- [ ] **Settings → My Entries:** Toll the Dead is listed. Tap it, rename it to "Toll the Dead (XGE)", and save; the toast says "Saved". Swipe to delete it, then tap **Undo** in the toast; it's back.
- [ ] **Turned off:** in Content packs, turn My Entries off, then add an entry. It saves, the reader doesn't open, and the toast says it won't be detected. Turn My Entries back on. Swiping My Entries in Content packs offers no Delete.
- [ ] **Settings → Resume the feed after:** pick 60 seconds. It shows 60 seconds. (In the simulator's UI tests this menu picker didn't take a tapped option; this checks whether that's a real bug.)
- [ ] Note anything about the form that felt slow or awkward with the keyboard up. That's input for 7b.

## Deferred to later steps

| Item | Step |
|---|---|
| Browsing a pack's entries, **Edit** on another pack's entry, and overrides | 7b |
| Export and Share of My Entries | 7c |
| A Markdown preview of the text, and Fill with Claude | 8 |
