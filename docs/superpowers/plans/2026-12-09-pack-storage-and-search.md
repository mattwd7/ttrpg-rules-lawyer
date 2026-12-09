# Pack Storage and Search Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Keep content packs in a SQLite database and add the last game-day features:
- **Importing packs:** from Settings → Content packs, or by opening a JSON file from Files, AirDrop, or the share sheet. Invalid packs are rejected with every problem listed. Re-importing the same or an older version asks first.
- **Managing packs:** turn packs on and off, drag to set priority, and delete imported packs. The built-in SRD pack can be turned off but not deleted.
- **Search:** a search field in the top bar does full-text search across enabled packs, including muted terms.
- **The pack switcher:** when two packs have the same term, the reader shows the higher-priority pack's version, with a switcher for the others.
- **Saved state:** pins and mutes move from `preferences.json` into the database, with a one-time import of the old file.

**Architecture:**
- **A new package, `Packages/PackStore`,** wraps GRDB 7.12.1 (SQLite with FTS5). Its `PackDatabase` stores packs, their entries, a full-text index, and pins and mutes. It installs the bundled pack through the same `PackValidator` as imports.
- **`LiveSession` (in `Packages/RulesLawyerApp`) gains:**
  - `DatabasePreferencesStore`, which keeps pins and mutes in the database and imports the old file.
  - `LibraryStorage.openDatabase`, which sets aside a database it can't open.
  - Per-pack sources in `ContentLibrary`.
  - `SessionModel.replaceLibrary` and `openSearchResult`.
  - `PackManager`, which runs imports, pack changes, search, and the messages shown afterwards.
- **`AppUI`** gains the search field and results, the Content packs screen, the import alerts, and the pack switcher. The app now launches from the database and handles opened files.
- **No Xcode project file changes.** `PackStore` reaches the app through the `RulesLawyerApp` package, and the new UI test file joins its target through the synchronized folder. `Info.plist` declares that the app opens JSON files.

**Tech Stack:** Swift 6.4 (Xcode 27.2), GRDB 7.12.1, SQLite FTS5 (the system SQLite), CryptoKit, SwiftUI, Observation, UniformTypeIdentifiers, Swift Testing, XCTest UI tests.

**Depends on:** the [listening and live strip plan](2026-12-09-listening-and-strip.md) and the [main screen plan](2026-12-09-main-screen.md), both merged to `main`. This plan modifies their `ContentLibrary`, `SessionModel`, `TermPreferences`, and `AppUI` files, and `MainScreenUITests`.

**Network:** the first build of `Packages/PackStore` (Task 1) and of `Packages/RulesLawyerApp` (Task 4) downloads GRDB from GitHub. After that, builds work offline.

**Verified:**
- Every file block was extracted onto the state the main screen plan produces, then built and tested task by task with Xcode 27.2. The intermediate test counts are the ones listed below.
- Final results: `PackStore` has 28 tests and `RulesLawyerApp` has 72 `LiveSession` tests and 4 `AppUI` tests, all passing. 20 repeated runs of each package were all clean. The iOS builds have no warnings.
- All 8 UI tests pass on the iPad Pro 13-inch (M5) simulator (iOS 27.2).
- Search results, the pack switcher, the Content packs screen, and the import alert were checked by eye in landscape and portrait.
- Searching the full SRD pack takes about 1 ms for a typical query and 12 ms for a single letter. Installing it into an empty database takes about 70 ms.
- Not verifiable in the simulator: AirDrop, opening a file from the Files app, the system file picker, and keeping pins from a step 3 build. Task 9 covers them by hand.
- Last verified 2026-12-09.

**Spec:** [`docs/superpowers/specs/2026-12-08-rules-lawyer-v1-design.md`](../specs/2026-12-08-rules-lawyer-v1-design.md): "Content model and packs" (import, update, priority, name collisions, keys), "Search", the reader's pack switcher in "Main screen: list + reader", "Session lifecycle" (persistence), the "Pack import invalid" error row, and the `PackStore` row in "Architecture". Build order step 4 in [`docs/superpowers/specs/2026-12-09-live-transcript-design.md`](../specs/2026-12-09-live-transcript-design.md#build-order-and-game-day-line); this is the last game-day must-have.

## Global Constraints

- **Privacy:** the database holds packs and term keys (category plus normalized name) for pins and mutes. Never write transcript text, audio, or anything heard to it or anywhere else.
- **Pins and mutes are keyed by `TermKey`**, never by entry ID or pack, so they survive pack updates, turning packs off, and deleting them.
  - A pin is shown only while every one of its terms is in an enabled pack. Otherwise it stays saved but hidden, and it comes back, in pin order, when its terms do.
- **Validation:** a pack is validated with `PackValidator` on import. Any problem rejects the whole file, and the user sees every issue as `PackIssue.description` gives it ("Entry \"x\": body is required"). Packs are never partly imported.
- **Updates:** importing a pack with the same `id` and a higher `version` replaces it without asking. The same or a lower version asks first: "Replace “Name”?" A replaced pack keeps its place in the order and its on or off state.
- **Priority:** a newly imported pack goes to the top, so imported content wins over the SRD. When packs share a term key, the first enabled pack's entry is used for matching, search, and the reader, and the reader's switcher lists the others in order.
- **The built-in pack (`srd-5.1`):**
  - It's installed from the app bundle through `PackValidator`, below any imported packs.
  - It's rewritten only when the bundled file's contents change, which is checked with SHA-256. A rewrite keeps its place and its on or off state.
  - It can be turned off but never deleted, and an import can't use its `id`.
- **Search:**
  - It covers names, aliases, and body text in enabled packs, including muted terms, which show a "Muted" badge.
  - Every word matches as a prefix, and there's one result per term key. Exact name or alias matches come first, then names and aliases that start with the query, then everything else by relevance.
  - Opening a result adds it to the top of the feed as an asked item and holds the feed. Typing in the search field also holds the feed.
- **Demo mode:**
  - `-demo` keeps its database in a temporary folder (`RulesLawyerDemo`), never the real one.
  - `-resetDemoData` empties that folder at launch. It replaces step 3's `-resetPreferences`.
  - `-openPack <path>` imports a pack file at launch, but only in demo mode. The UI tests depend on all three.
- **Files:** the real database is `Application Support/RulesLawyer/library.sqlite`. A database that can't be opened is renamed to `library.sqlite.unreadable` and replaced with a new one.
- **GRDB is pinned exactly to 7.12.1.** Commit every `Package.resolved` that the builds create.
- **Out of scope here:**
  - Corrections (step 5).
  - The Attributions & licenses screen, the muted-terms manager, and moving the Listening settings out of `UserDefaults` (step 6).
  - My Entries and export (step 7), and "Fill with AI" or "Add manually" on a search miss or a "Couldn't find" item (steps 7 and 8).
  - The everyday-word list for inferring display sizes. Until it exists, an imported entry without `displaySize` is a card.
  - A notice for a pack whose ruleset doesn't match the table. v1 allows only `5e-2014` and `any`, and both match.
- **Don't modify `Packages/RulesLawyerCore`, `Packages/Listening`, `content/`, or the Xcode project file.** If something there seems wrong, stop and report.
- Commit messages: imperative mood, subject under 50 characters, no trailers.
- **Swift Testing gotcha:** `#require` and `#expect` can't wrap a call to a `mutating` method. Store the result in a `let` first.

## File Structure

| Path | Responsibility |
|---|---|
| `Packages/PackStore/Package.swift` | The package and its GRDB dependency |
| `Packages/PackStore/Sources/PackStore/PackDatabase.swift` | The schema; installing, listing, ordering, turning on and off, and deleting packs; the built-in pack |
| `Packages/PackStore/Sources/PackStore/PackSearch.swift` | Full-text search and result order |
| `Packages/PackStore/Sources/PackStore/TermPreferencesStorage.swift` | Saved pins and mutes |
| `Packages/RulesLawyerApp/Package.swift` | Adds `PackStore` |
| `Sources/LiveSession/LibraryStorage.swift` | `DatabasePreferencesStore`, the one-time file import, and opening the database |
| `Sources/LiveSession/ContentLibrary.swift` | Adds every pack's version of a term |
| `Sources/LiveSession/SessionModel.swift` | Adds `replaceLibrary` and `openSearchResult` |
| `Sources/LiveSession/PackManager.swift` | Imports, pack changes, search, and the messages about them |
| `Sources/AppUI/AppRootView.swift` | Launches from the database; opened files; demo flags |
| `Sources/AppUI/SearchViews.swift` | The search field and results |
| `Sources/AppUI/PackViews.swift` | The Content packs screen and the import alerts |
| `Sources/AppUI/ReaderView.swift` | Adds the pack switcher |
| `App/Config/Info.plist` | Declares JSON documents |
| `App/RulesLawyerUITests/PacksUITests.swift` | Search, import and override, the switcher, turning a pack off, re-importing |

`Sources/…` and `Tests/…` paths without a package are relative to `Packages/RulesLawyerApp/`. Commands run from the repository root.

---

### Task 1: The pack database

**Files:**
- Create: `Packages/PackStore/Package.swift`
- Create: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`
- Test: `Packages/PackStore/Tests/PackStoreTests/Fixtures.swift`, `Packages/PackStore/Tests/PackStoreTests/PackDatabaseTests.swift`
- Commit: `Packages/PackStore/Package.resolved` (created by the first build)

**Interfaces:**
- Consumes: `Pack`, `Entry`, `Fact`, `TermKey`, `Normalizer`, and `PackValidator` from `RulesContent`.
- Produces:
  - `final class PackDatabase: Sendable`, with `init(url:)` (creates the folder) and `PackDatabase.inMemory()`.
  - `installedPacks() -> [InstalledPack]` in priority order. `InstalledPack` has `id`, `name`, `author`, `version`, `license`, `isBuiltIn`, `isEnabled`, and `entryCount`.
  - `enabledPacks() -> [Pack]` in priority order, with entries in file order.
  - `check(_ pack:) -> ImportCheck`, which is `.new`, `.upgrade(from:)`, `.replacesSameOrNewer(installed:)`, or `.builtInID`.
  - `install(_ pack:)` and `installBuiltIn(_ data:) -> Bool`.
  - `setEnabled(_:packID:)`, `reorder(_ packIDs:)`, and `delete(packID:)`.
  - `PackStoreError.builtInPack(id:)`.
  - All of these throw.
  - The schema also creates the `mute` and `pin` tables and the `entrySearch` full-text table, which Tasks 2 and 3 use through the internal `queue`.

- [ ] **Step 1: Confirm the main screen plan is merged**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep "Test run"`
Expected: two passing runs, with 49 tests and 4 tests. If `Packages/RulesLawyerApp/Sources/AppUI/FeedListView.swift` is missing, stop: the main screen plan must be merged first. If `Packages/PackStore` already exists, stop and report.

- [ ] **Step 2: Create the package and write the failing tests**

**File: `Packages/PackStore/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PackStore",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "PackStore", targets: ["PackStore"]),
    ],
    dependencies: [
        .package(path: "../RulesLawyerCore"),
        .package(url: "https://github.com/groue/GRDB.swift", exact: "7.12.1"),
    ],
    targets: [
        .target(
            name: "PackStore",
            dependencies: [
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),
        .testTarget(
            name: "PackStoreTests",
            dependencies: [
                "PackStore",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
            ]
        ),
    ]
)
```

**File: `Packages/PackStore/Tests/PackStoreTests/Fixtures.swift`**
```swift
import Foundation
import RulesContent

enum Fixtures {
    static let fireball = Entry(
        id: "fireball",
        name: "Fireball",
        category: .spell,
        body: "A bright streak flashes from your pointing finger and blossoms into an explosion of flame.",
        subtitle: "3rd-level evocation",
        aliases: ["fire ball"],
        displaySize: .card,
        facts: [Fact(label: "Range", value: "150 feet"), Fact(label: "Save", value: "Dexterity")],
        source: "Test source"
    )
    static let fireBolt = Entry(id: "fire-bolt", name: "Fire Bolt", category: .spell, body: "You hurl a mote of fire.")
    static let grappled = Entry(id: "grappled", name: "Grappled", category: .condition, body: "A grappled creature's speed becomes 0.")
    static let grapple = Entry(id: "grapple", name: "Grapple", category: .action, body: "Use the Attack action to make a special melee attack, a grapple.")
    static let lightSpell = Entry(id: "light", name: "Light", category: .spell, body: "You touch one object, and it sheds bright light.")
    static let melfsArrow = Entry(id: "melfs-acid-arrow", name: "Melf's Acid Arrow", category: .spell, body: "A shimmering green arrow streaks toward a target.", aliases: ["acid arrow"])
    static let blinded = Entry(id: "blinded", name: "Blinded", category: .condition, body: "A blinded creature can't see.", aliases: ["blindness"])
    static let tollTheDead = Entry(id: "toll-the-dead", name: "Toll the Dead", category: .spell, body: "You point at one creature and the sound of a dolorous bell fills the air.")

    static func pack(_ id: String, version: Int = 1, name: String? = nil, entries: [Entry]) -> Pack {
        Pack(id: id, name: name ?? id.capitalized, author: "Tester", version: version, ruleset: "5e-2014", license: "Free to use.", entries: entries)
    }

    /// Sorted keys, so encoding the same pack twice gives the same bytes.
    static func data(_ pack: Pack) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try! encoder.encode(pack)
    }

    static var bundledPackURL: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("../../../../content/srd-5.1.json")
            .standardizedFileURL
    }
}
```

**File: `Packages/PackStore/Tests/PackStoreTests/PackDatabaseTests.swift`**
```swift
import Foundation
import RulesContent
import Testing
@testable import PackStore

@Suite struct PackDatabaseTests {
    let database = try! PackDatabase.inMemory()

    @Test func anInstalledPackReadsBackExactly() throws {
        let pack = Fixtures.pack("homebrew", entries: [Fixtures.fireball, Fixtures.grappled])
        try database.install(pack)
        #expect(try database.enabledPacks() == [pack])
    }

    @Test func listsPacksNewestImportFirstWithEntryCounts() throws {
        try database.install(Fixtures.pack("first", entries: [Fixtures.fireball, Fixtures.grappled]))
        try database.install(Fixtures.pack("second", version: 3, name: "Second Pack", entries: [Fixtures.lightSpell]))
        let packs = try database.installedPacks()
        #expect(packs.map(\.id) == ["second", "first"])
        #expect(packs.map(\.entryCount) == [1, 2])
        #expect(packs[0] == InstalledPack(id: "second", name: "Second Pack", author: "Tester", version: 3, license: "Free to use.", isBuiltIn: false, isEnabled: true, entryCount: 1))
    }

    @Test func checkComparesVersionsWithTheInstalledPack() throws {
        #expect(try database.check(Fixtures.pack("homebrew", version: 2, entries: [])) == .new)
        try database.install(Fixtures.pack("homebrew", version: 2, entries: []))
        #expect(try database.check(Fixtures.pack("homebrew", version: 3, entries: [])) == .upgrade(from: 2))
        #expect(try database.check(Fixtures.pack("homebrew", version: 2, entries: [])) == .replacesSameOrNewer(installed: 2))
        #expect(try database.check(Fixtures.pack("homebrew", version: 1, entries: [])) == .replacesSameOrNewer(installed: 2))
    }

    @Test func replacingAPackKeepsItsPlaceAndEnabledState() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball]))
        try database.install(Fixtures.pack("other", entries: [Fixtures.grappled]))
        try database.setEnabled(false, packID: "homebrew")

        let updated = Fixtures.pack("homebrew", version: 2, entries: [Fixtures.tollTheDead, Fixtures.lightSpell])
        try database.install(updated)
        let packs = try database.installedPacks()
        #expect(packs.map(\.id) == ["other", "homebrew"])
        #expect(packs[1].isEnabled == false)
        #expect(packs[1].version == 2)
        #expect(packs[1].entryCount == 2)

        try database.setEnabled(true, packID: "homebrew")
        #expect(try database.enabledPacks().last == updated)
    }

    @Test func disabledPacksAreLeftOutOfTheEnabledPacks() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball]))
        try database.install(Fixtures.pack("other", entries: [Fixtures.grappled]))
        try database.setEnabled(false, packID: "other")
        #expect(try database.enabledPacks().map(\.id) == ["homebrew"])
        try database.setEnabled(true, packID: "other")
        #expect(try database.enabledPacks().map(\.id) == ["other", "homebrew"])
    }

    @Test func reorderSetsThePriority() throws {
        for id in ["a", "b", "c"] {
            try database.install(Fixtures.pack(id, entries: []))
        }
        #expect(try database.installedPacks().map(\.id) == ["c", "b", "a"])
        try database.reorder(["a", "c", "b"])
        #expect(try database.installedPacks().map(\.id) == ["a", "c", "b"])
        #expect(try database.enabledPacks().map(\.id) == ["a", "c", "b"])
    }

    @Test func deleteRemovesThePack() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball]))
        try database.install(Fixtures.pack("other", entries: [Fixtures.grappled]))
        try database.delete(packID: "homebrew")
        #expect(try database.installedPacks().map(\.id) == ["other"])
        #expect(try database.check(Fixtures.pack("homebrew", entries: [])) == .new)
    }

    @Test func theBuiltInPackGoesBelowImportsAndCantBeReplacedOrDeleted() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.tollTheDead]))
        let builtIn = Fixtures.pack("srd", entries: [Fixtures.fireball])
        #expect(try database.installBuiltIn(Fixtures.data(builtIn)))

        let packs = try database.installedPacks()
        #expect(packs.map(\.id) == ["homebrew", "srd"])
        #expect(packs.map(\.isBuiltIn) == [false, true])
        #expect(try database.check(Fixtures.pack("srd", version: 9, entries: [])) == .builtInID)
        #expect(throws: PackStoreError.builtInPack(id: "srd")) { try database.install(Fixtures.pack("srd", version: 9, entries: [])) }
        #expect(throws: PackStoreError.builtInPack(id: "srd")) { try database.delete(packID: "srd") }
    }

    @Test func theBuiltInPackIsOnlyRewrittenWhenTheBundledFileChanges() throws {
        let original = Fixtures.pack("srd", entries: [Fixtures.fireball])
        #expect(try database.installBuiltIn(Fixtures.data(original)))
        #expect(try database.installBuiltIn(Fixtures.data(original)) == false)

        try database.install(Fixtures.pack("homebrew", entries: []))
        try database.reorder(["srd", "homebrew"])
        try database.setEnabled(false, packID: "srd")
        let changed = Fixtures.pack("srd", entries: [Fixtures.fireball, Fixtures.grappled])
        #expect(try database.installBuiltIn(Fixtures.data(changed)))

        let packs = try database.installedPacks()
        #expect(packs.map(\.id) == ["srd", "homebrew"])
        #expect(packs[0].isEnabled == false)
        #expect(packs[0].entryCount == 2)
    }

    @Test func anInvalidBuiltInFileThrowsTheValidationError() {
        #expect(throws: PackValidationError.self) { try database.installBuiltIn(Data("{}".utf8)) }
    }

    @Test func theBundledSRDPackInstalls() throws {
        try database.installBuiltIn(Data(contentsOf: Fixtures.bundledPackURL))
        let packs = try database.installedPacks()
        #expect(packs.map(\.id) == ["srd-5.1"])
        #expect(packs[0].entryCount == 740)
        #expect(try database.enabledPacks()[0] == PackValidator.validate(Data(contentsOf: Fixtures.bundledPackURL)).get())
    }

    @Test func aDatabaseFileKeepsItsPacksWhenReopened() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "PackStoreTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "nested/library.sqlite")
        let pack = Fixtures.pack("homebrew", entries: [Fixtures.fireball])
        try PackDatabase(url: url).install(pack)

        let reopened = try PackDatabase(url: url)
        #expect(try reopened.enabledPacks() == [pack])
    }
}
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `swift test --package-path Packages/PackStore`
Expected: GRDB downloads, then the build fails with "target 'PackStore' referenced in product 'PackStore' is empty."

- [ ] **Step 4: Implement**

Priority is a number per pack, lowest first. A new import takes one less than the current minimum, and the built-in pack takes one more than the maximum. The full-text table is kept in step with `entry` by GRDB's triggers (`synchronize(withTable:)`). Entries are deleted explicitly before their pack, so the triggers always see the deletes.

**File: `Packages/PackStore/Sources/PackStore/PackDatabase.swift`**
```swift
import CryptoKit
import Foundation
import GRDB
import RulesContent

/// A pack as the Content packs screen lists it.
public struct InstalledPack: Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let author: String?
    public let version: Int
    public let license: String?
    public let isBuiltIn: Bool
    public let isEnabled: Bool
    public let entryCount: Int
}

/// What importing a pack would do, given what's installed.
public enum ImportCheck: Equatable, Sendable {
    case new
    case upgrade(from: Int)
    /// The installed copy has the same or a higher version. The user is asked before it's replaced.
    case replacesSameOrNewer(installed: Int)
    /// The pack uses the built-in pack's id. Imports never replace the built-in pack.
    case builtInID
}

public enum PackStoreError: Error, Equatable {
    /// The built-in pack can't be deleted or replaced by an import.
    case builtInPack(id: String)
}

/// Packs, their entries, and the user's pins and mutes, in one SQLite database.
/// Priority is a number per pack: lower comes first, and the first pack wins when two share a term.
public final class PackDatabase: Sendable {
    let queue: DatabaseQueue

    /// Opens the database file, creating it and its folder if needed.
    public convenience init(url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try self.init(queue: DatabaseQueue(path: url.path))
    }

    /// A private database that disappears with this object. For tests and previews.
    public static func inMemory() throws -> PackDatabase {
        try PackDatabase(queue: DatabaseQueue())
    }

    private init(queue: DatabaseQueue) throws {
        self.queue = queue
        try Self.migrator.migrate(queue)
    }

    // MARK: Reading

    /// Every installed pack, in priority order.
    public func installedPacks() throws -> [InstalledPack] {
        try queue.read { db in
            try Row.fetchAll(db, sql: """
                SELECT pack.*, (SELECT COUNT(*) FROM entry WHERE entry.packID = pack.id) AS entryCount
                FROM pack ORDER BY priority
                """).map { row in
                InstalledPack(
                    id: row["id"],
                    name: row["name"],
                    author: row["author"],
                    version: row["version"],
                    license: row["license"],
                    isBuiltIn: row["isBuiltIn"],
                    isEnabled: row["isEnabled"],
                    entryCount: row["entryCount"]
                )
            }
        }
    }

    /// The enabled packs with their entries, in priority order. This is what the matcher and reader use.
    public func enabledPacks() throws -> [Pack] {
        try queue.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM pack WHERE isEnabled ORDER BY priority").map { row in
                let id: String = row["id"]
                let entries = try Row.fetchAll(db, sql: "SELECT * FROM entry WHERE packID = ? ORDER BY position", arguments: [id])
                    .map(Self.entry(from:))
                return Pack(id: id, name: row["name"], author: row["author"], version: row["version"], ruleset: row["ruleset"], license: row["license"], entries: entries)
            }
        }
    }

    public func check(_ pack: Pack) throws -> ImportCheck {
        try queue.read { db in
            guard let row = try Row.fetchOne(db, sql: "SELECT version, isBuiltIn FROM pack WHERE id = ?", arguments: [pack.id]) else {
                return .new
            }
            if row["isBuiltIn"] { return .builtInID }
            let installed: Int = row["version"]
            return pack.version > installed ? .upgrade(from: installed) : .replacesSameOrNewer(installed: installed)
        }
    }

    // MARK: Changing packs

    /// Adds an imported pack, or replaces the installed pack with the same id. A new pack goes to the top,
    /// so imported content wins over the built-in pack. A replaced pack keeps its place and its enabled state.
    public func install(_ pack: Pack) throws {
        try queue.write { db in
            if try Bool.fetchOne(db, sql: "SELECT isBuiltIn FROM pack WHERE id = ?", arguments: [pack.id]) == true {
                throw PackStoreError.builtInPack(id: pack.id)
            }
            try Self.store(pack, isBuiltIn: false, contentHash: nil, in: db)
        }
    }

    /// Installs the pack bundled with the app, or refreshes it when the bundled file has changed.
    /// The first install puts it below any imported packs; a refresh keeps its place and enabled state.
    /// Returns whether anything changed.
    @discardableResult
    public func installBuiltIn(_ data: Data) throws -> Bool {
        let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let current = try queue.read { db in
            try Bool.fetchOne(db, sql: "SELECT 1 FROM pack WHERE isBuiltIn AND contentHash = ?", arguments: [hash]) ?? false
        }
        guard !current else { return false }
        let pack = try PackValidator.validate(data).get()
        try queue.write { db in
            try Self.store(pack, isBuiltIn: true, contentHash: hash, in: db)
        }
        return true
    }

    public func setEnabled(_ isEnabled: Bool, packID: String) throws {
        try queue.write { db in
            try db.execute(sql: "UPDATE pack SET isEnabled = ? WHERE id = ?", arguments: [isEnabled, packID])
        }
    }

    /// Sets the priority order. `packIDs` lists every installed pack, first wins.
    public func reorder(_ packIDs: [String]) throws {
        try queue.write { db in
            for (priority, id) in packIDs.enumerated() {
                try db.execute(sql: "UPDATE pack SET priority = ? WHERE id = ?", arguments: [priority, id])
            }
        }
    }

    public func delete(packID: String) throws {
        try queue.write { db in
            if try Bool.fetchOne(db, sql: "SELECT isBuiltIn FROM pack WHERE id = ?", arguments: [packID]) == true {
                throw PackStoreError.builtInPack(id: packID)
            }
            try db.execute(sql: "DELETE FROM entry WHERE packID = ?", arguments: [packID])
            try db.execute(sql: "DELETE FROM pack WHERE id = ?", arguments: [packID])
        }
    }

    // MARK: Storage

    private static func store(_ pack: Pack, isBuiltIn: Bool, contentHash: String?, in db: Database) throws {
        if try Bool.fetchOne(db, sql: "SELECT 1 FROM pack WHERE id = ?", arguments: [pack.id]) == true {
            try db.execute(sql: "DELETE FROM entry WHERE packID = ?", arguments: [pack.id])
            try db.execute(
                sql: "UPDATE pack SET name = ?, author = ?, version = ?, ruleset = ?, license = ?, isBuiltIn = ?, contentHash = ? WHERE id = ?",
                arguments: [pack.name, pack.author, pack.version, pack.ruleset, pack.license, isBuiltIn, contentHash, pack.id]
            )
        } else {
            let edge = isBuiltIn ? "MAX(priority) + 1" : "MIN(priority) - 1"
            let priority = try Int.fetchOne(db, sql: "SELECT \(edge) FROM pack") ?? 0
            try db.execute(
                sql: "INSERT INTO pack (id, name, author, version, ruleset, license, isBuiltIn, isEnabled, priority, contentHash) VALUES (?, ?, ?, ?, ?, ?, ?, 1, ?, ?)",
                arguments: [pack.id, pack.name, pack.author, pack.version, pack.ruleset, pack.license, isBuiltIn, priority, contentHash]
            )
        }
        let insert = try db.cachedStatement(sql: """
            INSERT INTO entry (packID, position, entryID, name, category, normalizedName, normalizedAliases, body, subtitle, aliases, displaySize, facts, source)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """)
        let encoder = JSONEncoder()
        for (position, entry) in pack.entries.enumerated() {
            try insert.execute(arguments: [
                pack.id,
                position,
                entry.id,
                entry.name,
                entry.category.rawValue,
                entry.termKey.normalizedName,
                entry.aliases.map(Normalizer.normalize).joined(separator: "\n"),
                entry.body,
                entry.subtitle,
                String(decoding: try encoder.encode(entry.aliases), as: UTF8.self),
                entry.displaySize?.rawValue,
                String(decoding: try encoder.encode(entry.facts), as: UTF8.self),
                entry.source,
            ])
        }
    }

    private static func entry(from row: Row) throws -> Entry {
        let decoder = JSONDecoder()
        let category: String = row["category"]
        let displaySize: String? = row["displaySize"]
        let aliases: String = row["aliases"]
        let facts: String = row["facts"]
        return Entry(
            id: row["entryID"],
            name: row["name"],
            category: TermCategory(rawValue: category) ?? .other,
            body: row["body"],
            subtitle: row["subtitle"],
            aliases: try decoder.decode([String].self, from: Data(aliases.utf8)),
            displaySize: displaySize.flatMap(DisplaySize.init(rawValue:)),
            facts: try decoder.decode([Fact].self, from: Data(facts.utf8)),
            source: row["source"]
        )
    }

    private static let migrator: DatabaseMigrator = {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.create(table: "pack") { t in
                t.primaryKey("id", .text)
                t.column("name", .text).notNull()
                t.column("author", .text)
                t.column("version", .integer).notNull()
                t.column("ruleset", .text).notNull()
                t.column("license", .text)
                t.column("isBuiltIn", .boolean).notNull()
                t.column("isEnabled", .boolean).notNull()
                t.column("priority", .integer).notNull()
                t.column("contentHash", .text)
            }
            try db.create(table: "entry") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("packID", .text).notNull().references("pack", onDelete: .cascade)
                t.column("position", .integer).notNull()
                t.column("entryID", .text).notNull()
                t.column("name", .text).notNull()
                t.column("category", .text).notNull()
                t.column("normalizedName", .text).notNull()
                t.column("normalizedAliases", .text).notNull()
                t.column("body", .text).notNull()
                t.column("subtitle", .text)
                t.column("aliases", .text).notNull()
                t.column("displaySize", .text)
                t.column("facts", .text).notNull()
                t.column("source", .text)
                t.uniqueKey(["packID", "entryID"])
            }
            try db.create(virtualTable: "entrySearch", using: FTS5()) { t in
                t.synchronize(withTable: "entry")
                t.tokenizer = .porter(wrapping: .unicode61())
                t.column("normalizedName")
                t.column("normalizedAliases")
                t.column("body")
            }
            try db.create(table: "mute") { t in
                t.column("category", .text).notNull()
                t.column("normalizedName", .text).notNull()
                t.primaryKey(["category", "normalizedName"])
            }
            try db.create(table: "pin") { t in
                t.primaryKey("position", .integer)
                t.column("terms", .text).notNull()
            }
        }
        return migrator
    }()
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `swift test --package-path Packages/PackStore 2>&1 | grep -E "warning:|Test run"`
Expected: 12 tests pass, with no warnings.

- [ ] **Step 6: Commit**

```bash
git add Packages/PackStore
git commit -m "Add PackStore with pack database"
```

### Task 2: Search

**Files:**
- Create: `Packages/PackStore/Sources/PackStore/PackSearch.swift`
- Test: `Packages/PackStore/Tests/PackStoreTests/PackSearchTests.swift`

**Interfaces:**
- Consumes: Task 1's `PackDatabase`, its `queue`, and the `entrySearch` table. That table indexes `normalizedName`, `normalizedAliases` (one normalized alias per line), and `body` with the Porter stemmer over `unicode61`.
- Produces: `PackDatabase.search(_ text: String, limit: Int = 50) throws -> [TermKey]`, best first, with one result per term.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/PackStore/Tests/PackStoreTests/PackSearchTests.swift`**
```swift
import Foundation
import RulesContent
import Testing
@testable import PackStore

@Suite struct PackSearchTests {
    let database = try! PackDatabase.inMemory()

    @Test func findsANameFromItsFirstLetters() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball, Fixtures.grappled, Fixtures.tollTheDead]))
        #expect(try database.search("fireb") == [Fixtures.fireball.termKey])
        #expect(try database.search("toll the d") == [Fixtures.tollTheDead.termKey])
    }

    @Test func namesStartingWithTheQueryComeBeforeBodyMatches() throws {
        let flameBlade = Entry(id: "flame-blade", name: "Flame Blade", category: .spell, body: "The blade deals fire damage.")
        try database.install(Fixtures.pack("homebrew", entries: [flameBlade, Fixtures.fireball, Fixtures.fireBolt]))
        let results = try database.search("fire")
        #expect(Set(results.prefix(2)) == [Fixtures.fireball.termKey, Fixtures.fireBolt.termKey])
        #expect(results.last == flameBlade.termKey)
        #expect(results.count == 3)
    }

    @Test func anExactNameComesFirstAndRelatedWordsFollow() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.grapple, Fixtures.grappled]))
        #expect(try database.search("grappled") == [Fixtures.grappled.termKey, Fixtures.grapple.termKey])
        #expect(try database.search("Grapple") == [Fixtures.grapple.termKey, Fixtures.grappled.termKey])
    }

    @Test func aliasesApostrophesAndAccentsMatch() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.blinded, Fixtures.melfsArrow, Fixtures.fireball]))
        #expect(try database.search("blindness") == [Fixtures.blinded.termKey])
        #expect(try database.search("melfs") == [Fixtures.melfsArrow.termKey])
        #expect(try database.search("Melf\u{2019}s acid") == [Fixtures.melfsArrow.termKey])
        #expect(try database.search("acid arrow") == [Fixtures.melfsArrow.termKey])
        #expect(try database.search("Fíreball") == [Fixtures.fireball.termKey])
    }

    @Test func aTermInSeveralPacksIsOneResult() throws {
        let homebrewFireball = Entry(id: "fireball", name: "Fireball", category: .spell, body: "Homebrew fireball.")
        try database.install(Fixtures.pack("srd", entries: [Fixtures.fireball]))
        try database.install(Fixtures.pack("homebrew", entries: [homebrewFireball]))
        #expect(try database.search("fireball") == [Fixtures.fireball.termKey])
    }

    @Test func termsThatShareANameAreSeparateResults() throws {
        let lightProperty = Entry(id: "light-property", name: "Light", category: .weaponProperty, body: "A light weapon is small and easy to handle.")
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.lightSpell, lightProperty]))
        #expect(Set(try database.search("light")) == [Fixtures.lightSpell.termKey, lightProperty.termKey])
    }

    @Test func onlyEnabledPacksAreSearched() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.tollTheDead]))
        try database.setEnabled(false, packID: "homebrew")
        #expect(try database.search("toll").isEmpty)
        try database.setEnabled(true, packID: "homebrew")
        #expect(try database.search("toll") == [Fixtures.tollTheDead.termKey])
        try database.delete(packID: "homebrew")
        #expect(try database.search("toll").isEmpty)
    }

    @Test func aReplacedPackIsSearchedWithItsNewEntries() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.tollTheDead]))
        try database.install(Fixtures.pack("homebrew", version: 2, entries: [Fixtures.lightSpell]))
        #expect(try database.search("toll").isEmpty)
        #expect(try database.search("light") == [Fixtures.lightSpell.termKey])
    }

    @Test func aQueryWithNoWordsFindsNothing() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball]))
        #expect(try database.search("").isEmpty)
        #expect(try database.search("  ?! ").isEmpty)
    }

    @Test func theLimitCapsTheResults() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball, Fixtures.fireBolt]))
        #expect(try database.search("fire", limit: 1).count == 1)
    }

    @Test func theSRDPackFindsCommonLookups() throws {
        try database.installBuiltIn(Data(contentsOf: Fixtures.bundledPackURL))
        #expect(try database.search("fireball").first == TermKey(category: .spell, name: "Fireball"))
        #expect(try database.search("eldr").first == TermKey(category: .spell, name: "Eldritch Blast"))
        #expect(try database.search("grappled").first == TermKey(category: .condition, name: "Grappled"))
        #expect(try database.search("opportunity").first == TermKey(category: .rule, name: "Opportunity Attack"))
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/PackStore`
Expected: the build fails with "value of type 'PackDatabase' has no member 'search'."

- [ ] **Step 3: Implement**

The query goes through `Normalizer.tokens`, the same normalizer the index uses, so apostrophes, curly quotes, and accents behave the same on both sides. Each word becomes a quoted prefix term (`"fire"*`), which can't break FTS5's query syntax. The `bm25` weights favor the name (10) over aliases (5) and the body (1). The Swift code then puts exact and prefix matches first and keeps each term's best row.

**File: `Packages/PackStore/Sources/PackStore/PackSearch.swift`**
```swift
import GRDB
import RulesContent

extension PackDatabase {
    /// Full-text search of names, aliases, and body text in the enabled packs. Every word matches as a prefix,
    /// so results appear while typing. One result per term, best first: an exact name or alias, then names
    /// and aliases that start with the query, then everything else by relevance.
    public func search(_ text: String, limit: Int = 50) throws -> [TermKey] {
        let words = Normalizer.tokens(text)
        guard !words.isEmpty else { return [] }
        let query = words.joined(separator: " ")
        let pattern = words.map { "\"\($0)\"*" }.joined(separator: " ")
        let rows = try queue.read { db in
            try Row.fetchAll(db, sql: """
                SELECT entry.category, entry.normalizedName, entry.normalizedAliases
                FROM entrySearch
                JOIN entry ON entry.id = entrySearch.rowid
                JOIN pack ON pack.id = entry.packID
                WHERE entrySearch MATCH ? AND pack.isEnabled
                ORDER BY bm25(entrySearch, 10.0, 5.0, 1.0)
                """, arguments: [pattern])
        }

        var best: [TermKey: (tier: Int, rank: Int)] = [:]
        for (rank, row) in rows.enumerated() {
            guard let category = TermCategory(rawValue: row["category"]) else { continue }
            let name: String = row["normalizedName"]
            let aliases: String = row["normalizedAliases"]
            let phrases = [name] + aliases.split(separator: "\n").map(String.init)
            let tier = phrases.contains(query) ? 0 : phrases.contains { $0.hasPrefix(query) } ? 1 : 2
            let key = TermKey(category: category, name: name)
            if let current = best[key], (current.tier, current.rank) <= (tier, rank) { continue }
            best[key] = (tier, rank)
        }
        return best.sorted { ($0.value.tier, $0.value.rank) < ($1.value.tier, $1.value.rank) }.prefix(limit).map(\.key)
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/PackStore 2>&1 | grep -E "warning:|Test run"`
Expected: 23 tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/PackStore
git commit -m "Add full-text pack search"
```

### Task 3: Pins and mutes in the database

**Files:**
- Create: `Packages/PackStore/Sources/PackStore/TermPreferencesStorage.swift`
- Test: `Packages/PackStore/Tests/PackStoreTests/TermPreferencesStorageTests.swift`

**Interfaces:**
- Consumes: Task 1's `mute` table (`category`, `normalizedName`) and `pin` table (`position`, `terms`, a JSON array of `TermKey`).
- Produces: `PackDatabase.mutedTerms() -> Set<TermKey>`, `pinnedItems() -> [Set<TermKey>]` in pin order, and `savePreferences(muted:pinned:)`, which replaces everything saved. All three throw.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/PackStore/Tests/PackStoreTests/TermPreferencesStorageTests.swift`**
```swift
import Foundation
import RulesContent
import Testing
@testable import PackStore

@Suite struct TermPreferencesStorageTests {
    let database = try! PackDatabase.inMemory()
    let fireball = Fixtures.fireball.termKey
    let grappled = Fixtures.grappled.termKey
    let grapple = Fixtures.grapple.termKey
    let light = Fixtures.lightSpell.termKey

    @Test func nothingIsSavedAtFirst() throws {
        #expect(try database.mutedTerms().isEmpty)
        #expect(try database.pinnedItems().isEmpty)
    }

    @Test func savedMutesAndPinsReadBackInPinOrder() throws {
        try database.savePreferences(muted: [light, grappled], pinned: [[fireball], [grapple, grappled], [light]])
        #expect(try database.mutedTerms() == [light, grappled])
        #expect(try database.pinnedItems() == [[fireball], [grapple, grappled], [light]])
    }

    @Test func savingReplacesWhatWasSavedBefore() throws {
        try database.savePreferences(muted: [light, grappled], pinned: [[fireball], [light]])
        try database.savePreferences(muted: [fireball], pinned: [[light]])
        #expect(try database.mutedTerms() == [fireball])
        #expect(try database.pinnedItems() == [[light]])
    }

    @Test func pinsAndMutesSurviveUpdatingDisablingAndDeletingTheirPack() throws {
        try database.install(Fixtures.pack("homebrew", entries: [Fixtures.fireball, Fixtures.grappled]))
        try database.savePreferences(muted: [grappled], pinned: [[fireball]])

        try database.install(Fixtures.pack("homebrew", version: 2, entries: [Fixtures.fireball]))
        try database.setEnabled(false, packID: "homebrew")
        try database.delete(packID: "homebrew")
        #expect(try database.mutedTerms() == [grappled])
        #expect(try database.pinnedItems() == [[fireball]])
    }

    @Test func pinsAndMutesAreKeptInTheDatabaseFile() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "PackStoreTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.sqlite")
        try PackDatabase(url: url).savePreferences(muted: [grappled], pinned: [[fireball], [light]])

        let reopened = try PackDatabase(url: url)
        #expect(try reopened.mutedTerms() == [grappled])
        #expect(try reopened.pinnedItems() == [[fireball], [light]])
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/PackStore`
Expected: the build fails with "value of type 'PackDatabase' has no member 'mutedTerms'."

- [ ] **Step 3: Implement**

**File: `Packages/PackStore/Sources/PackStore/TermPreferencesStorage.swift`**
```swift
import Foundation
import GRDB
import RulesContent

/// Muted terms and pinned items, keyed by term rather than by pack entry, so they survive pack updates,
/// disabling, and deletion.
extension PackDatabase {
    public func mutedTerms() throws -> Set<TermKey> {
        try queue.read { db in
            Set(try Row.fetchAll(db, sql: "SELECT category, normalizedName FROM mute").compactMap { row in
                TermCategory(rawValue: row["category"]).map { TermKey(category: $0, name: row["normalizedName"]) }
            })
        }
    }

    /// Pinned items in the order they were pinned. Each is the set of terms in one feed item.
    public func pinnedItems() throws -> [Set<TermKey>] {
        let decoder = JSONDecoder()
        return try queue.read { db in
            try String.fetchAll(db, sql: "SELECT terms FROM pin ORDER BY position").map { terms in
                Set(try decoder.decode([TermKey].self, from: Data(terms.utf8)))
            }
        }
    }

    /// Replaces all saved mutes and pins at once.
    public func savePreferences(muted: Set<TermKey>, pinned: [Set<TermKey>]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        try queue.write { db in
            try db.execute(sql: "DELETE FROM mute")
            try db.execute(sql: "DELETE FROM pin")
            for key in muted {
                try db.execute(sql: "INSERT INTO mute (category, normalizedName) VALUES (?, ?)", arguments: [key.category.rawValue, key.normalizedName])
            }
            for (position, keys) in pinned.enumerated() {
                let terms = String(decoding: try encoder.encode(keys.sorted()), as: UTF8.self)
                try db.execute(sql: "INSERT INTO pin (position, terms) VALUES (?, ?)", arguments: [position, terms])
            }
        }
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/PackStore 2>&1 | grep -E "warning:|Test run"`
Expected: 28 tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/PackStore
git commit -m "Store pins and mutes in the database"
```

### Task 4: Move the app's pins and mutes into the database

**Files:**
- Modify: `Packages/RulesLawyerApp/Package.swift` (adds `PackStore` to `LiveSession`, `AppUI`, and `LiveSessionTests`)
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/LibraryStorage.swift`
- Modify: `Packages/RulesLawyerApp/Sources/LiveSession/TermPreferences.swift` (doc comments only)
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/LibraryStorageTests.swift`
- Commit: `Packages/RulesLawyerApp/Package.resolved` (created by the first build)

**Interfaces:**
- Consumes: Task 3's preference methods, `TermPreferences`, `TermPreferencesStore`, and `FileTermPreferencesStore` (from the main screen plan), and `DrivenEngine` and `Fixtures` from the existing `LiveSessionTests`.
- Produces:
  - `DatabasePreferencesStore(database:)`, a `TermPreferencesStore`.
  - `DatabasePreferencesStore.importFile(_ file: FileTermPreferencesStore) throws`. It merges the file into the database (mutes are combined, and pins are added after the saved ones unless already pinned), then deletes the file. A missing file does nothing.
  - `LibraryStorage.openDatabase(at:) throws -> PackDatabase`.

- [ ] **Step 1: Add the dependency and write the failing tests**

**File: `Packages/RulesLawyerApp/Package.swift`**
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RulesLawyerApp",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "LiveSession", targets: ["LiveSession"]),
        .library(name: "AppUI", targets: ["AppUI"]),
    ],
    dependencies: [
        .package(path: "../RulesLawyerCore"),
        .package(path: "../Listening"),
        .package(path: "../PackStore"),
    ],
    targets: [
        .target(
            name: "LiveSession",
            dependencies: [
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "TermMatcher", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
                .product(name: "PackStore", package: "PackStore"),
            ]
        ),
        .target(
            name: "AppUI",
            dependencies: [
                "LiveSession",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
                .product(name: "PackStore", package: "PackStore"),
            ]
        ),
        .testTarget(
            name: "LiveSessionTests",
            dependencies: [
                "LiveSession",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "TermMatcher", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
                .product(name: "PackStore", package: "PackStore"),
            ]
        ),
        .testTarget(name: "AppUITests", dependencies: ["AppUI"]),
    ]
)
```

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/LibraryStorageTests.swift`**
```swift
import Foundation
import PackStore
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct LibraryStorageTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "LibraryStorageTests-\(UUID().uuidString)")
    let database = try! PackDatabase.inMemory()

    @Test func pinsAndMutesAreSavedInTheDatabase() throws {
        let store = DatabasePreferencesStore(database: database)
        store.save(TermPreferences(muted: [Fixtures.stunned], pinned: [[Fixtures.fireball], [Fixtures.lightSpell]]))
        #expect(try database.mutedTerms() == [Fixtures.stunned])
        #expect(store.load() == TermPreferences(muted: [Fixtures.stunned], pinned: [[Fixtures.fireball], [Fixtures.lightSpell]]))
    }

    @Test func aSessionRestoresPinsAndMutesFromTheDatabase() {
        let store = DatabasePreferencesStore(database: database)
        let session = SessionModel(library: Fixtures.library, engine: DrivenEngine(), preferences: store, sleep: { _ in })
        session.pin(.terms([Fixtures.fireball]))
        session.mute([Fixtures.stunned])

        let relaunched = SessionModel(library: Fixtures.library, engine: DrivenEngine(), preferences: store, sleep: { _ in })
        #expect(relaunched.feed.pinned.map(\.id) == [.terms([Fixtures.fireball])])
        #expect(relaunched.isMuted(Fixtures.stunned))
    }

    @Test func theOldPreferencesFileIsImportedOnceThenDeleted() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = FileTermPreferencesStore(url: folder.appending(path: "preferences.json"))
        file.save(TermPreferences(muted: [Fixtures.stunned], pinned: [[Fixtures.fireball], [Fixtures.lightSpell]]))
        try database.savePreferences(muted: [Fixtures.eldritchBlast], pinned: [[Fixtures.lightSpell]])

        let store = DatabasePreferencesStore(database: database)
        try store.importFile(file)
        #expect(try database.mutedTerms() == [Fixtures.eldritchBlast, Fixtures.stunned])
        #expect(try database.pinnedItems() == [[Fixtures.lightSpell], [Fixtures.fireball]])
        #expect(!FileManager.default.fileExists(atPath: file.url.path))

        try store.importFile(file)
        #expect(try database.pinnedItems() == [[Fixtures.lightSpell], [Fixtures.fireball]])
    }

    @Test func anUnreadablePreferencesFileIsSetAsideAndNothingIsImported() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = FileTermPreferencesStore(url: folder.appending(path: "preferences.json"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: file.url)

        try DatabasePreferencesStore(database: database).importFile(file)
        #expect(try database.mutedTerms().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.url.path))
        #expect(FileManager.default.fileExists(atPath: file.url.appendingPathExtension("unreadable").path))
    }

    @Test func anUnreadableDatabaseIsSetAsideAndReplaced() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.sqlite")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(repeating: 7, count: 4096).write(to: url)

        let opened = try LibraryStorage.openDatabase(at: url)
        #expect(try opened.installedPacks().isEmpty)
        #expect(try Data(contentsOf: url.appendingPathExtension("unreadable")) == Data(repeating: 7, count: 4096))
    }

    @Test func aGoodDatabaseIsOpenedAsIs() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appending(path: "library.sqlite")
        try PackDatabase(url: url).install(Pack(id: "homebrew", name: "Homebrew", version: 1, ruleset: "5e-2014", entries: []))

        #expect(try LibraryStorage.openDatabase(at: url).installedPacks().map(\.id) == ["homebrew"])
        #expect(!FileManager.default.fileExists(atPath: url.appendingPathExtension("unreadable").path))
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: GRDB downloads if needed, then the build fails with "cannot find 'DatabasePreferencesStore' in scope."

- [ ] **Step 3: Implement**

`importFile` relies on `FileTermPreferencesStore.load()`, which renames an unreadable file to `.unreadable` and returns nothing. That's why the file is checked again before deleting it.

**File: `Packages/RulesLawyerApp/Sources/LiveSession/LibraryStorage.swift`**
```swift
import Foundation
import PackStore
import RulesContent

/// Keeps pins and mutes in the pack database, next to the packs.
public struct DatabasePreferencesStore: TermPreferencesStore {
    public let database: PackDatabase

    public init(database: PackDatabase) {
        self.database = database
    }

    public func load() -> TermPreferences {
        TermPreferences(muted: (try? database.mutedTerms()) ?? [], pinned: (try? database.pinnedItems()) ?? [])
    }

    public func save(_ preferences: TermPreferences) {
        try? database.savePreferences(muted: preferences.muted, pinned: preferences.pinned)
    }

    /// Moves pins and mutes from the `preferences.json` file that earlier builds wrote into the database,
    /// then deletes the file. It merges with what's already saved, so running it again is harmless.
    public func importFile(_ file: FileTermPreferencesStore) throws {
        guard FileManager.default.fileExists(atPath: file.url.path) else { return }
        let old = file.load()
        let pinned = try database.pinnedItems()
        try database.savePreferences(
            muted: try database.mutedTerms().union(old.muted),
            pinned: pinned + old.pinned.filter { !pinned.contains($0) }
        )
        if FileManager.default.fileExists(atPath: file.url.path) {
            try FileManager.default.removeItem(at: file.url)
        }
    }
}

public enum LibraryStorage {
    /// Opens the pack database. A file that can't be opened is moved aside to `<name>.unreadable` and replaced
    /// with a new database, so the app still starts; imported packs, pins, and mutes then need adding again.
    public static func openDatabase(at url: URL) throws -> PackDatabase {
        do {
            return try PackDatabase(url: url)
        } catch {
            let aside = url.appendingPathExtension("unreadable")
            try? FileManager.default.removeItem(at: aside)
            try FileManager.default.moveItem(at: url, to: aside)
            return try PackDatabase(url: url)
        }
    }
}
```

Update the doc comments in `TermPreferences.swift`. The code doesn't change.

**File: `Packages/RulesLawyerApp/Sources/LiveSession/TermPreferences.swift`**
```swift
import Foundation
import RulesContent

/// What the app remembers between launches: muted terms and pinned items, keyed by term so they survive pack updates.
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

/// Stores preferences as one small JSON file. Builds before the pack database used it; the app now only reads it
/// once, to import it with `DatabasePreferencesStore.importFile`.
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

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run"`
Expected: 55 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Keep pins and mutes in the pack database"
```

### Task 5: Switching content while the app runs

**Files:**
- Modify: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`
- Modify: `Packages/RulesLawyerApp/Sources/LiveSession/SessionModel.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/LibraryChangeTests.swift`

**Interfaces:**
- Consumes: `FeedModel.unpin`, `removeTerm`, `pin`, `apply`, and `select` (Core, unchanged).
- Produces:
  - `SourcedEntry {packID, packName, entry}` and `ContentLibrary.sources(for: TermKey) -> [SourcedEntry]`, highest priority first. `entry(for:)` returns the first source's entry.
  - `SessionModel.library` is now `public private(set) var`.
  - `SessionModel.replaceLibrary(_:)`.
  - `SessionModel.openSearchResult(_ term: TermKey)`.
  - Restoring pins at launch now uses the same rule as `replaceLibrary`: every term must be in the library.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/LibraryChangeTests.swift`**
```swift
import Feed
import Foundation
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct LibraryChangeTests {
    let clock = TestClock()
    let store = MemoryPreferencesStore()
    static let tollTheDead = Entry(id: "toll-the-dead", name: "Toll the Dead", category: .spell, body: "A dolorous bell.", displaySize: .card)
    static let homebrewFireball = Entry(id: "fireball", name: "Fireball", category: .spell, body: "Homebrew boom.", displaySize: .card)
    let homebrew = Pack(id: "homebrew", name: "Homebrew", version: 1, ruleset: "5e-2014", entries: [tollTheDead, homebrewFireball])

    func makeSession() -> SessionModel {
        SessionModel(library: Fixtures.library, engine: DrivenEngine(), preferences: store, now: { [clock] in clock.now }, sleep: { _ in })
    }

    /// The test pack without one of its entries.
    func library(without removed: TermKey, plus extra: [Pack] = []) -> ContentLibrary {
        let entries = Fixtures.pack.entries.filter { $0.termKey != removed }
        return ContentLibrary(packs: extra + [Pack(id: "test", name: "Test", version: 1, ruleset: "5e-2014", entries: entries)])
    }

    @Test func eachTermListsEveryPacksVersionHighestPriorityFirst() {
        let library = ContentLibrary(packs: [homebrew, Fixtures.pack])
        #expect(library.sources(for: Fixtures.fireball).map(\.packName) == ["Homebrew", "Test"])
        #expect(library.entry(for: Fixtures.fireball)?.body == "Homebrew boom.")
        #expect(library.sources(for: Fixtures.stunned).map(\.packID) == ["test"])
        #expect(library.sources(for: TermKey(category: .spell, name: "Missing")).isEmpty)
    }

    @Test func matchingUsesTheNewLibrary() {
        let session = makeSession()
        session.replaceLibrary(library(without: Fixtures.fireball, plus: [Pack(id: "homebrew", name: "Homebrew", version: 1, ruleset: "5e-2014", entries: [Self.tollTheDead])]))
        session.handle(.finalized("Fireball, then toll the dead"))
        #expect(session.feed.heard.map(\.id) == [.terms([Self.tollTheDead.termKey])])
    }

    @Test func itemsWhoseTermsAreGoneLeaveTheFeed() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.handle(.finalized("Stunned"))
        session.replaceLibrary(library(without: Fixtures.stunned))
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball])])
        #expect(session.title(for: .terms([Fixtures.fireball])) == "Fireball")
    }

    @Test func hiddenPinsComeBackInPinOrderWithTheirTerms() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.pin(.terms([Fixtures.stunned]))
        session.pin(.terms([Fixtures.fireball]))
        session.pin(.terms([Fixtures.eldritchBlast]))

        session.replaceLibrary(library(without: Fixtures.fireball))
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.eldritchBlast])])
        #expect(store.saved.pinned == [[Fixtures.stunned], [Fixtures.fireball], [Fixtures.eldritchBlast]])

        session.replaceLibrary(Fixtures.library)
        #expect(session.feed.pinned.map(\.id) == [.terms([Fixtures.stunned]), .terms([Fixtures.fireball]), .terms([Fixtures.eldritchBlast])])
    }

    @Test func aPinnedItemKeepsItsHeardCountAcrossALibraryChange() {
        let session = makeSession()
        session.handle(.finalized("Fireball"))
        session.handle(.finalized("Fireball"))
        session.pin(.terms([Fixtures.fireball]))
        session.replaceLibrary(ContentLibrary(packs: [homebrew, Fixtures.pack]))
        #expect(session.feed.pinned.map(\.heardCount) == [2])
        #expect(session.feed.heard.isEmpty)
    }

    @Test func openingASearchResultAddsItAsAskedAndHoldsTheFeed() {
        let session = makeSession()
        session.handle(.finalized("Stunned"))
        session.mute([Fixtures.fireball])
        session.openSearchResult(Fixtures.fireball)
        #expect(session.feed.heard.map(\.id) == [.terms([Fixtures.fireball]), .terms([Fixtures.stunned])])
        #expect(session.feed.heard.first?.origin == .asked)
        #expect(session.feed.selection == .terms([Fixtures.fireball]))
        #expect(session.feed.isFrozen)
        #expect(session.isMuted(Fixtures.fireball))
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "value of type 'ContentLibrary' has no member 'sources'."

- [ ] **Step 3: Implement**

`replaceLibrary` unpins everything and then pins the saved pins again, in saved order. `FeedModel.unpin` moves a heard item back into the heard list, and `pin` takes it from there, so heard counts survive. Items whose terms are gone are removed with `removeTerm`, which also narrows ambiguous items and cleans the "N new" queue.

**File: `Packages/RulesLawyerApp/Sources/LiveSession/ContentLibrary.swift`**
```swift
import Foundation
import RulesContent
import TermMatcher

/// One pack's version of a term, for the reader's pack switcher.
public struct SourcedEntry: Equatable, Identifiable, Sendable {
    public let packID: String
    public let packName: String
    public let entry: Entry

    public var id: String { packID }
}

/// The enabled content and the phrase index built from it.
public struct ContentLibrary: Sendable {
    public let packs: [Pack]
    public let index: PhraseIndex
    private let sourcesByKey: [TermKey: [SourcedEntry]]

    /// Packs in priority order: when two packs share a term key, the first one's entry is used.
    public init(packs: [Pack]) {
        var sources: [TermKey: [SourcedEntry]] = [:]
        for pack in packs {
            for entry in pack.entries where !(sources[entry.termKey]?.contains { $0.packID == pack.id } ?? false) {
                sources[entry.termKey, default: []].append(SourcedEntry(packID: pack.id, packName: pack.name, entry: entry))
            }
        }
        let resolver = DisplaySizeResolver(everydayWords: [])
        self.packs = packs
        self.sourcesByKey = sources
        self.index = PhraseIndex(terms: sources.values.map { MatchableTerm.from($0[0].entry, displaySize: resolver.resolve($0[0].entry)) })
    }

    public static func bundled(at url: URL) throws -> ContentLibrary {
        let pack = try PackValidator.validate(Data(contentsOf: url)).get()
        return ContentLibrary(packs: [pack])
    }

    /// The highest-priority pack's entry for a term.
    public func entry(for key: TermKey) -> Entry? {
        sourcesByKey[key]?.first?.entry
    }

    /// Every enabled pack's entry for a term, highest priority first.
    public func sources(for key: TermKey) -> [SourcedEntry] {
        sourcesByKey[key] ?? []
    }

    /// Entries for every term in a feed item, sorted by category and name.
    public func entries(for keys: Set<TermKey>) -> [Entry] {
        keys.sorted().compactMap { entry(for: $0) }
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

    /// Opens a search result. It joins the top of the feed like an asked term, even a muted one,
    /// and holds the feed so it stays open for reading.
    public func openSearchResult(_ term: TermKey) {
        let at = now()
        feed.apply(.asked(keys: [term]), at: at)
        feed.select(.terms([term]), at: at)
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

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run"`
Expected: 61 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Switch content and open search results"
```

### Task 6: The pack manager

**Files:**
- Create: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`
- Test: `Packages/RulesLawyerApp/Tests/LiveSessionTests/PackManagerTests.swift`

**Interfaces:**
- Consumes: Tasks 1–3's `PackDatabase`, and Task 5's `ContentLibrary(packs:)` and `SessionModel.replaceLibrary`.
- Produces:
  - `@MainActor @Observable final class PackManager(database:session:)`.
  - Properties: `packs: [InstalledPack]`, `notice: PackNotice?` (settable, so views can clear it), and `revision: Int`.
  - Methods: `importFile(at:)`, `importPack(_:fileName:)`, `confirmReplace()`, `setEnabled(_:packID:)`, `move(fromOffsets:toOffset:)`, `delete(packID:)`, and `search(_:) -> [TermKey]`.
  - `PackNotice`: `.added(packName:entryCount:)`, `.updated(packName:version:)`, `.confirmReplace(PendingImport)`, `.rejected(fileName:reasons:)`, or `.failed(String)`, each with a `title` and `message`.
  - `InstalledPack.details`.

- [ ] **Step 1: Write the failing tests**

**File: `Packages/RulesLawyerApp/Tests/LiveSessionTests/PackManagerTests.swift`**
```swift
import Foundation
import PackStore
import RulesContent
import Testing
@testable import LiveSession

@MainActor
@Suite struct PackManagerTests {
    let database: PackDatabase
    let session: SessionModel
    let manager: PackManager
    static let tollTheDead = Entry(id: "toll-the-dead", name: "Toll the Dead", category: .spell, body: "A dolorous bell.", displaySize: .card)
    static let homebrewFireball = Entry(id: "fireball", name: "Fireball", category: .spell, body: "Homebrew boom.", displaySize: .card)

    init() throws {
        database = try PackDatabase.inMemory()
        try database.installBuiltIn(Self.data(Fixtures.pack))
        session = SessionModel(library: ContentLibrary(packs: try database.enabledPacks()), engine: DrivenEngine(), sleep: { _ in })
        manager = PackManager(database: database, session: session)
    }

    static func homebrew(version: Int = 1, entries: [Entry] = [tollTheDead]) -> Pack {
        Pack(id: "homebrew", name: "Homebrew", author: "Tester", version: version, ruleset: "5e-2014", entries: entries)
    }

    static func data(_ pack: Pack) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try! encoder.encode(pack)
    }

    @Test func importingANewPackAddsItAboveTheBuiltInPackAndMatchesItsTerms() {
        let revision = manager.revision
        manager.importPack(Self.data(Self.homebrew()), fileName: "homebrew.json")
        #expect(manager.notice == .added(packName: "Homebrew", entryCount: 1))
        #expect(manager.packs.map(\.id) == ["homebrew", "test"])
        #expect(manager.revision > revision)

        session.handle(.finalized("I cast toll the dead"))
        #expect(session.feed.heard.map(\.id) == [.terms([Self.tollTheDead.termKey])])
        #expect(manager.search("toll") == [Self.tollTheDead.termKey])
    }

    @Test func aNewerVersionReplacesTheOldOneWithoutAsking() {
        manager.importPack(Self.data(Self.homebrew()))
        manager.importPack(Self.data(Self.homebrew(version: 2, entries: [Self.homebrewFireball])))
        #expect(manager.notice == .updated(packName: "Homebrew", version: 2))
        #expect(session.library.entry(for: Self.tollTheDead.termKey) == nil)
        #expect(session.library.entry(for: Fixtures.fireball)?.body == "Homebrew boom.")
    }

    @Test func theSameOrAnOlderVersionAsksBeforeReplacing() {
        manager.importPack(Self.data(Self.homebrew(version: 2)))
        let older = Self.homebrew(version: 1, entries: [Self.homebrewFireball])
        manager.importPack(Self.data(older))
        #expect(manager.notice == .confirmReplace(PendingImport(pack: older, installedVersion: 2)))
        #expect(session.library.entry(for: Self.tollTheDead.termKey) != nil)

        manager.confirmReplace()
        #expect(manager.notice == .updated(packName: "Homebrew", version: 1))
        #expect(session.library.entry(for: Self.tollTheDead.termKey) == nil)
        #expect(manager.packs.first?.version == 1)
    }

    @Test func anInvalidPackIsRejectedWithEveryProblemAndNothingChanges() {
        let file = Data(#"{"format": "rules-lawyer-pack", "schemaVersion": 1, "id": "bad", "name": "Bad", "version": 1, "ruleset": "5e-2014", "entries": [{"id": "x", "name": "X", "category": "spell"}, {"id": "y", "name": "Y", "category": "monster", "body": "Grr."}]}"#.utf8)
        manager.importPack(file, fileName: "bad.json")
        #expect(manager.notice == .rejected(fileName: "bad.json", reasons: [
            "Entry \"x\": body is required",
            "Entry \"y\": category must be one of: condition, spell, action, rule, classFeature, speciesTrait, weapon, weaponProperty, armor, magicItem, feat, other",
        ]))
        #expect(manager.packs.map(\.id) == ["test"])
    }

    @Test func aPackUsingTheBuiltInPacksIDIsRejected() {
        manager.importPack(Self.data(Pack(id: "test", name: "Impostor", version: 5, ruleset: "5e-2014", entries: [])), fileName: "impostor.json")
        #expect(manager.notice == .rejected(fileName: "impostor.json", reasons: ["The pack's id “test” belongs to the built-in pack. Give the pack its own id."]))
    }

    @Test func importsAFileAndRejectsOneThatCantBeRead() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "PackManagerTests-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        manager.importFile(at: url)
        #expect(manager.notice == .rejected(fileName: url.lastPathComponent, reasons: ["The file couldn't be read."]))

        try Self.data(Self.homebrew()).write(to: url)
        manager.importFile(at: url)
        #expect(manager.notice == .added(packName: "Homebrew", entryCount: 1))
    }

    @Test func turningAPackOffRemovesItsTermsFromTheFeedMatchingAndSearch() {
        manager.importPack(Self.data(Self.homebrew()))
        session.handle(.finalized("Toll the dead"))
        manager.setEnabled(false, packID: "homebrew")
        #expect(manager.packs.map(\.isEnabled) == [false, true])
        #expect(session.feed.heard.isEmpty)
        #expect(manager.search("toll").isEmpty)

        session.handle(.finalized("Toll the dead"))
        #expect(session.feed.heard.isEmpty)
        manager.setEnabled(true, packID: "homebrew")
        session.handle(.finalized("Toll the dead"))
        #expect(session.feed.heard.count == 1)
    }

    @Test func reorderingChangesWhichPacksVersionComesFirst() {
        manager.importPack(Self.data(Self.homebrew(entries: [Self.homebrewFireball])))
        #expect(session.library.entry(for: Fixtures.fireball)?.body == "Homebrew boom.")

        manager.move(fromOffsets: [0], toOffset: 2)
        #expect(manager.packs.map(\.id) == ["test", "homebrew"])
        #expect(session.library.entry(for: Fixtures.fireball)?.body == "Boom.")
        #expect(session.library.sources(for: Fixtures.fireball).map(\.packID) == ["test", "homebrew"])

        manager.move(fromOffsets: [1], toOffset: 0)
        #expect(manager.packs.map(\.id) == ["homebrew", "test"])
    }

    @Test func deletingRemovesAPackButNotTheBuiltInOne() {
        manager.importPack(Self.data(Self.homebrew()))
        manager.delete(packID: "homebrew")
        #expect(manager.packs.map(\.id) == ["test"])
        #expect(session.library.entry(for: Self.tollTheDead.termKey) == nil)

        manager.delete(packID: "test")
        #expect(manager.notice == .failed("The built-in pack can't be deleted. Turn it off instead."))
        #expect(manager.packs.map(\.id) == ["test"])
    }

    @Test func searchIncludesMutedTerms() {
        session.mute([Fixtures.fireball])
        #expect(manager.search("fireball") == [Fixtures.fireball])
    }

    @Test func noticesAndPackDetailsReadNaturally() {
        let pending = PendingImport(pack: Self.homebrew(version: 2), installedVersion: 2)
        let older = PendingImport(pack: Self.homebrew(version: 1), installedVersion: 3)
        #expect(PackNotice.added(packName: "Homebrew", entryCount: 1).message == "1 entry is now detected and searchable.")
        #expect(PackNotice.added(packName: "Homebrew", entryCount: 12).title == "Added “Homebrew”")
        #expect(PackNotice.confirmReplace(pending).title == "Replace “Homebrew”?")
        #expect(PackNotice.confirmReplace(pending).message == "Version 2 is already installed. Importing replaces it with this file.")
        #expect(PackNotice.confirmReplace(older).message == "Version 3 is installed. This file is version 1, which is older.")
        #expect(PackNotice.rejected(fileName: nil, reasons: []).title == "Couldn't import the pack")

        #expect(manager.packs[0].details == "Built in · Version 1 · 4 entries")
        manager.importPack(Self.data(Self.homebrew()))
        #expect(manager.packs[0].details == "Version 1 · 1 entry · Tester")
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `swift test --package-path Packages/RulesLawyerApp`
Expected: the build fails with "cannot find type 'PackManager' in scope."

- [ ] **Step 3: Implement**

Every change ends in `reload()`. It refreshes `packs`, rebuilds the session's `ContentLibrary` from the enabled packs, and bumps `revision`, which tells open search results to run their query again. `move(fromOffsets:toOffset:)` uses the offsets the way SwiftUI's `onMove` reports them.

**File: `Packages/RulesLawyerApp/Sources/LiveSession/PackManager.swift`**
```swift
import Foundation
import Observation
import PackStore
import RulesContent

/// A pack waiting for the user to confirm it may replace the installed copy.
public struct PendingImport: Equatable, Sendable {
    public let pack: Pack
    public let installedVersion: Int
}

/// What the app tells the user after importing or changing packs.
public enum PackNotice: Equatable, Sendable {
    case added(packName: String, entryCount: Int)
    case updated(packName: String, version: Int)
    case confirmReplace(PendingImport)
    case rejected(fileName: String?, reasons: [String])
    case failed(String)

    public var title: String {
        switch self {
        case .added(let name, _): "Added “\(name)”"
        case .updated(let name, _): "Updated “\(name)”"
        case .confirmReplace(let pending): "Replace “\(pending.pack.name)”?"
        case .rejected(let fileName?, _): "Couldn't import “\(fileName)”"
        case .rejected(nil, _): "Couldn't import the pack"
        case .failed: "Couldn't change packs"
        }
    }

    public var message: String {
        switch self {
        case .added(_, let count):
            count == 1 ? "1 entry is now detected and searchable." : "\(count) entries are now detected and searchable."
        case .updated(_, let version):
            "Now at version \(version)."
        case .confirmReplace(let pending) where pending.pack.version == pending.installedVersion:
            "Version \(pending.installedVersion) is already installed. Importing replaces it with this file."
        case .confirmReplace(let pending):
            "Version \(pending.installedVersion) is installed. This file is version \(pending.pack.version), which is older."
        case .rejected:
            "Nothing was imported. Fix these problems in the file and import it again."
        case .failed(let reason):
            reason
        }
    }
}

extension InstalledPack {
    /// "Built in · Version 1 · 740 entries · System Reference Document 5.1", ending with the author.
    public var details: String {
        [
            isBuiltIn ? "Built in" : nil,
            "Version \(version)",
            entryCount == 1 ? "1 entry" : "\(entryCount) entries",
            author,
        ].compactMap(\.self).joined(separator: " · ")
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
    public private(set) var revision = 0
    @ObservationIgnored private let database: PackDatabase
    @ObservationIgnored private let session: SessionModel

    public init(database: PackDatabase, session: SessionModel) {
        self.database = database
        self.session = session
        packs = (try? database.installedPacks()) ?? []
    }

    // MARK: Importing

    /// Imports a pack file chosen in the app or opened from another app.
    public func importFile(at url: URL) {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            notice = .rejected(fileName: url.lastPathComponent, reasons: ["The file couldn't be read."])
            return
        }
        importPack(data, fileName: url.lastPathComponent)
    }

    /// Validates and installs a pack. A pack is never partly imported: any problem rejects the whole file.
    public func importPack(_ data: Data, fileName: String? = nil) {
        let pack: Pack
        switch PackValidator.validate(data) {
        case .success(let valid):
            pack = valid
        case .failure(let error):
            notice = .rejected(fileName: fileName, reasons: error.issues.map(\.description))
            return
        }
        do {
            switch try database.check(pack) {
            case .new:
                install(pack, then: .added(packName: pack.name, entryCount: pack.entries.count))
            case .upgrade:
                install(pack, then: .updated(packName: pack.name, version: pack.version))
            case .replacesSameOrNewer(let installed):
                notice = .confirmReplace(PendingImport(pack: pack, installedVersion: installed))
            case .builtInID:
                notice = .rejected(fileName: fileName, reasons: ["The pack's id “\(pack.id)” belongs to the built-in pack. Give the pack its own id."])
            }
        } catch {
            notice = .rejected(fileName: fileName, reasons: ["It couldn't be saved: \(error.localizedDescription)"])
        }
    }

    /// The user agreed to replace the installed copy.
    public func confirmReplace() {
        guard case .confirmReplace(let pending) = notice else { return }
        install(pending.pack, then: .updated(packName: pending.pack.name, version: pending.pack.version))
    }

    // MARK: Managing

    public func setEnabled(_ isEnabled: Bool, packID: String) {
        change { try database.setEnabled(isEnabled, packID: packID) }
    }

    /// Moves packs in the priority order, as a list's drag-to-reorder reports it.
    public func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let ids = packs.map(\.id)
        var reordered = ids.enumerated().filter { !source.contains($0.offset) }.map(\.element)
        let target = destination - source.count(in: 0..<destination)
        reordered.insert(contentsOf: source.map { ids[$0] }, at: target)
        change { try database.reorder(reordered) }
    }

    public func delete(packID: String) {
        change { try database.delete(packID: packID) }
    }

    // MARK: Searching

    /// Terms in the enabled packs matching the query, best first. Muted terms are included.
    public func search(_ text: String) -> [TermKey] {
        (try? database.search(text)) ?? []
    }

    // MARK: Private

    private func install(_ pack: Pack, then success: PackNotice) {
        do {
            try database.install(pack)
            notice = success
        } catch {
            notice = .rejected(fileName: nil, reasons: ["It couldn't be saved: \(error.localizedDescription)"])
        }
        reload()
    }

    private func change(_ operation: () throws -> Void) {
        do {
            try operation()
        } catch PackStoreError.builtInPack {
            notice = .failed("The built-in pack can't be deleted. Turn it off instead.")
        } catch {
            notice = .failed(error.localizedDescription)
        }
        reload()
    }

    private func reload() {
        do {
            packs = try database.installedPacks()
            session.replaceLibrary(ContentLibrary(packs: try database.enabledPacks()))
        } catch {
            notice = .failed(error.localizedDescription)
        }
        revision += 1
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run"`
Expected: 72 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

- [ ] **Step 5: Commit**

```bash
git add Packages/RulesLawyerApp
git commit -m "Add pack manager for imports and search"
```

### Task 7: Search, Content packs, and the pack switcher

**Files:**
- Modify: `Packages/RulesLawyerApp/Sources/AppUI/AppRootView.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/SearchViews.swift`
- Create: `Packages/RulesLawyerApp/Sources/AppUI/PackViews.swift`
- Modify: `Packages/RulesLawyerApp/Sources/AppUI/MainScreen.swift`
- Modify: `Packages/RulesLawyerApp/Sources/AppUI/ReaderView.swift`
- Modify: `Packages/RulesLawyerApp/Sources/AppUI/SettingsView.swift`
- Modify: `App/Config/Info.plist`
- Modify: `App/RulesLawyerUITests/MainScreenUITests.swift` (`-resetPreferences` becomes `-resetDemoData`)
- Commit: `App/RulesLawyer.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` (created by the app build)

**Interfaces:**
- Consumes: everything from Tasks 4–6.
- Produces, for Task 8's UI tests:
  - Accessibility identifiers: `searchField`, `clearSearchButton`, `searchResult.<name>`, `packSwitcher` (a segmented control with one segment per pack name), `contentPacksLink`, `packToggle.<pack id>`, and `importPackButton`.
  - Alerts titled with `PackNotice.title`, with the buttons "OK", "Replace", and "Cancel".
  - The launch arguments `-resetDemoData` and `-openPack <path>`.

- [ ] **Step 1: Launch from the database**

`AppLaunch` opens the database, installs or refreshes the bundled pack, and imports the old `preferences.json` once (never in demo mode). It then builds the library from the enabled packs. `onOpenURL` receives files opened from other apps, and `-openPack` takes the same path in demo runs.

**File: `Packages/RulesLawyerApp/Sources/AppUI/AppRootView.swift`**
```swift
import Foundation
import Listening
import LiveSession
import PackStore
import SwiftUI

/// The app's whole window. Launch with `-demo` to replay `DemoScript` instead of using the microphone.
public struct AppRootView: View {
    @State private var launch = AppLaunch.make(arguments: ProcessInfo.processInfo.arguments, bundle: .main)

    public init() {}

    public var body: some View {
        Group {
            switch launch {
            case .success(let app):
                MainScreen(session: app.session, packs: app.packs)
                    .onOpenURL { app.packs.importFile(at: $0) }
                    .task {
                        if let url = AppLaunch.packToOpen(arguments: ProcessInfo.processInfo.arguments) {
                            app.packs.importFile(at: url)
                        }
                    }
            case .failure(let error):
                ContentUnavailableView("Rules couldn't be loaded", systemImage: "exclamationmark.triangle", description: Text(String(describing: error)))
            }
        }
        .preferredColorScheme(.dark)
    }
}

@MainActor
struct LaunchedApp {
    let session: SessionModel
    let packs: PackManager
}

@MainActor
enum AppLaunch {
    static func make(arguments: [String], bundle: Bundle) -> Result<LaunchedApp, any Error> {
        Result {
            guard let url = bundle.url(forResource: "srd-5.1", withExtension: "json") else {
                throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: "srd-5.1.json"])
            }
            let isDemo = arguments.contains("-demo")
            let folder = dataFolder(isDemo: isDemo, reset: arguments.contains("-resetDemoData"))
            let database = try LibraryStorage.openDatabase(at: folder.appending(path: "library.sqlite"))
            try database.installBuiltIn(Data(contentsOf: url))
            let preferences = DatabasePreferencesStore(database: database)
            if !isDemo {
                try? preferences.importFile(.standard())
            }

            let engine: any TranscriptionEngine
            if isDemo {
                let fast = arguments.contains("-demoFast")
                engine = ScriptedEngine(lines: DemoScript.lines, wordDelay: .milliseconds(fast ? 40 : 250), linePause: .seconds(fast ? 0.3 : 2))
            } else {
                engine = AppleSpeechEngine.preferred(contextualStrings: SpeechHints.contextualStrings)
            }
            let library = ContentLibrary(packs: try database.enabledPacks())
            let session = SessionModel(library: library, engine: engine, preferences: preferences, chime: Chime.play)
            return LaunchedApp(session: session, packs: PackManager(database: database, session: session))
        }
    }

    /// `Application Support/RulesLawyer`. Demo runs use a separate temporary folder so they never touch real packs,
    /// pins, or mutes, and `-resetDemoData` empties it first.
    static func dataFolder(isDemo: Bool, reset: Bool) -> URL {
        guard isDemo else {
            return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appending(path: "RulesLawyer")
        }
        let folder = FileManager.default.temporaryDirectory.appending(path: "RulesLawyerDemo")
        if reset {
            try? FileManager.default.removeItem(at: folder)
        }
        return folder
    }

    /// In demo runs, `-openPack <path>` imports a pack file at launch, the same way opening it from Files does.
    static func packToOpen(arguments: [String]) -> URL? {
        guard arguments.contains("-demo"), let index = arguments.firstIndex(of: "-openPack"), index + 1 < arguments.count else { return nil }
        return URL(fileURLWithPath: arguments[index + 1])
    }
}
```

- [ ] **Step 2: Add the search views**

The results view runs the query when the text changes and when `packs.revision` changes. It reads the entries from `session.library` at draw time, so a muted badge updates as soon as the reader mutes the term.

**File: `Packages/RulesLawyerApp/Sources/AppUI/SearchViews.swift`**
```swift
import LiveSession
import RulesContent
import SwiftUI

/// The search field in the top bar.
struct SearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search rules", text: $text)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .submitLabel(.search)
                .accessibilityIdentifier("searchField")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
                .accessibilityIdentifier("clearSearchButton")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.fill.tertiary, in: Capsule())
        .frame(maxWidth: 320)
    }
}

/// Replaces the feed in the left column while there's a search. Tapping a result opens it in the reader.
struct SearchResultsView: View {
    let session: SessionModel
    let packs: PackManager
    let query: String
    @State private var results: [TermKey] = []

    var body: some View {
        List {
            ForEach(results, id: \.self) { key in
                if let entry = session.library.entry(for: key) {
                    SearchResultRow(session: session, entry: entry)
                }
            }
        }
        .listStyle(.plain)
        .overlay {
            if results.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .onChange(of: query, initial: true) { refresh() }
        .onChange(of: packs.revision) { refresh() }
    }

    private func refresh() {
        results = packs.search(query)
    }
}

private struct SearchResultRow: View {
    let session: SessionModel
    let entry: Entry

    var body: some View {
        Button { session.openSearchResult(entry.termKey) } label: {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        CategoryTag(category: entry.category)
                        if let subtitle = entry.subtitle, subtitle != entry.category.displayName {
                            Text(subtitle).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Text(entry.name).font(.title3.weight(.semibold))
                }
                Spacer()
                if session.isMuted(entry.termKey) {
                    Text("Muted")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.fill.secondary, in: Capsule())
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(session.feed.selection == .terms([entry.termKey]) ? Color.white.opacity(0.1) : Color.clear)
        .accessibilityIdentifier("searchResult.\(entry.name)")
    }
}
```

- [ ] **Step 3: Add the Content packs screen and the import alerts**

`PackNoticePresenter` goes on the main screen and on Settings. Only the frontmost one is active, because SwiftUI can't present from a view that's covered by a sheet. Each binding clears the notice only if it's still the one being shown. That way, the dismissal that follows "Replace" doesn't wipe the "Updated" notice that "Replace" just set. The two alerts are attached to different views, so they never compete.

**File: `Packages/RulesLawyerApp/Sources/AppUI/PackViews.swift`**
```swift
import LiveSession
import PackStore
import SwiftUI
import UniformTypeIdentifiers

/// Settings → Content packs: turn packs on and off, drag to set priority, swipe to delete, and import.
struct PackListView: View {
    let packs: PackManager
    @State private var choosingFile = false

    var body: some View {
        List {
            Section {
                ForEach(packs.packs) { pack in
                    Toggle(isOn: Binding(get: { pack.isEnabled }, set: { packs.setEnabled($0, packID: pack.id) })) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pack.name)
                            Text(pack.details).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("packToggle.\(pack.id)")
                    .deleteDisabled(pack.isBuiltIn)
                }
                .onMove { packs.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { offsets in
                    for id in offsets.map({ packs.packs[$0].id }) {
                        packs.delete(packID: id)
                    }
                }
            } footer: {
                Text("When two packs have the same term, the reader shows the pack higher in this list first. Drag to reorder. Turned-off packs aren't detected or searched.")
            }
        }
        .navigationTitle("Content packs")
        .toolbar {
            ToolbarItem {
                Button("Import", systemImage: "square.and.arrow.down") { choosingFile = true }
                    .accessibilityIdentifier("importPackButton")
            }
            #if os(iOS)
            ToolbarItem { EditButton() }
            #endif
        }
        .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result {
                packs.importFile(at: url)
            }
        }
    }
}

/// Shows import results and pack errors. Apply it to the frontmost view only (`isActive`), so a notice
/// is never presented twice.
struct PackNoticePresenter: ViewModifier {
    let packs: PackManager
    let isActive: Bool

    func body(content: Content) -> some View {
        let notice = isActive ? packs.notice : nil
        content
            .alert(notice?.title ?? "", isPresented: showing(notice) { $0.kind == .confirmReplace }) {
                Button("Replace", role: .destructive) { packs.confirmReplace() }
                Button("Cancel", role: .cancel) { packs.notice = nil }
            } message: {
                Text(notice?.message ?? "")
            }
            .background {
                Color.clear
                    .alert(notice?.title ?? "", isPresented: showing(notice) { [.added, .updated, .failed].contains($0.kind) }) {
                        Button("OK") { packs.notice = nil }
                    } message: {
                        Text(notice?.message ?? "")
                    }
            }
            .sheet(isPresented: showing(notice) { $0.kind == .rejected }) {
                if case .rejected(_, let reasons) = notice {
                    ImportProblemsView(title: notice?.title ?? "", message: notice?.message ?? "", reasons: reasons) { packs.notice = nil }
                }
            }
    }

    /// True while `notice` is showing and matches. Dismissing clears the notice only if it's still the one shown,
    /// so a notice set by a button (Replace → Updated) isn't wiped by the dismissal that follows.
    private func showing(_ notice: PackNotice?, _ matches: @escaping (PackNotice) -> Bool) -> Binding<Bool> {
        Binding(
            get: { notice.map(matches) ?? false },
            set: { isShown in
                if !isShown, packs.notice == notice { packs.notice = nil }
            }
        )
    }
}

private extension PackNotice {
    enum Kind { case added, updated, confirmReplace, rejected, failed }

    var kind: Kind {
        switch self {
        case .added: .added
        case .updated: .updated
        case .confirmReplace: .confirmReplace
        case .rejected: .rejected
        case .failed: .failed
        }
    }
}

private struct ImportProblemsView: View {
    let title: String
    let message: String
    let reasons: [String]
    let done: () -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(reasons.enumerated()), id: \.offset) { _, reason in
                        Text(reason)
                    }
                } header: {
                    Text(message)
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: done)
                }
            }
        }
        .accessibilityIdentifier("importProblems")
    }
}
```

- [ ] **Step 4: Update the main screen, the reader, and Settings**

While the search field has text, search results replace the feed in the left column. The reader's switcher appears only when more than one enabled pack has the term. It resets when another item opens.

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
    let packs: PackManager
    @AppStorage(SettingsKey.showLiveTranscript) private var showLiveTranscript = true
    @AppStorage(SettingsKey.voiceCommandEnabled) private var voiceCommandEnabled = true
    @AppStorage(SettingsKey.chimeEnabled) private var chimeEnabled = true
    @AppStorage(SettingsKey.resumeAfterSeconds) private var resumeAfterSeconds = 20
    @State private var showingSettings = false
    @State private var contentFrame = CGRect.zero
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            DeviceBannersView(banners: session.device.banners)
            GeometryReader { geometry in
                HStack(spacing: 0) {
                    Group {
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
        .sheet(isPresented: $showingSettings) { SettingsView(session: session, packs: packs) }
        .modifier(PackNoticePresenter(packs: packs, isActive: !showingSettings))
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                session.tick()
            }
        }
        .task { await AudioSessionMonitor.run(for: session.listening) }
        .task { await DeviceMonitor.run(for: session) }
        .onChange(of: searchText) { session.touch() }
        .onChange(of: settings, initial: true) { _, settings in
            session.settings = settings
        }
        .onChange(of: session.listening.isActive, initial: true) { _, active in
            #if canImport(UIKit)
            UIApplication.shared.isIdleTimerDisabled = active
            #endif
        }
    }

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var settings: ListeningSettings {
        ListeningSettings(commandsEnabled: voiceCommandEnabled, chimeEnabled: chimeEnabled, resumeAfter: TimeInterval(resumeAfterSeconds))
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Text("Rules Lawyer").font(.title2.bold())
            ListeningIndicator(session: session)
            Spacer()
            SearchField(text: $searchText)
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
                    NothingOpenView()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("reader")
    }
}

private struct NothingOpenView: View {
    var body: some View {
        ContentUnavailableView("Nothing open", systemImage: "book", description: Text("The newest term you mention opens here. Tap any item to read it."))
    }
}

/// One feed item. An ambiguous item shows its first term and links to the others. A term in several packs
/// shows the highest-priority pack's version, with a switcher for the rest.
private struct ItemReader: View {
    let session: SessionModel
    let item: FeedItemKey
    let entries: [Entry]
    @State private var chosen: TermKey?
    @State private var chosenPack: String?

    var body: some View {
        let entry = entries.first { $0.termKey == chosen } ?? entries.first
        if let entry {
            let sources = session.library.sources(for: entry.termKey)
            let shown = sources.first { $0.packID == chosenPack } ?? sources.first
            ScrollView {
                EntryReader(
                    session: session,
                    item: item,
                    entry: shown?.entry ?? entry,
                    others: entries.filter { $0.termKey != entry.termKey },
                    sources: sources,
                    shownPack: Binding(get: { shown?.packID ?? "" }, set: { chosenPack = $0 })
                ) {
                    chosen = $0
                    chosenPack = nil
                }
                .padding(28)
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(entry.termKey)
            .onChange(of: item) {
                chosen = nil
                chosenPack = nil
            }
        } else {
            NothingOpenView()
        }
    }
}

private struct EntryReader: View {
    let session: SessionModel
    let item: FeedItemKey
    let entry: Entry
    let others: [Entry]
    let sources: [SourcedEntry]
    @Binding var shownPack: String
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

            if sources.count > 1 {
                Picker("Pack", selection: $shownPack) {
                    ForEach(sources) { source in
                        Text(source.packName).tag(source.packID)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 420)
                .accessibilityIdentifier("packSwitcher")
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

**File: `Packages/RulesLawyerApp/Sources/AppUI/SettingsView.swift`**
```swift
import LiveSession
import SwiftUI

/// Settings: Listening and Content packs. The other sections arrive with the settings step.
struct SettingsView: View {
    let session: SessionModel
    let packs: PackManager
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
                Section("Content") {
                    NavigationLink("Content packs") { PackListView(packs: packs) }
                        .accessibilityIdentifier("contentPacksLink")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .modifier(PackNoticePresenter(packs: packs, isActive: true))
    }
}
```

- [ ] **Step 5: Declare JSON documents and rename the demo reset flag**

`LSHandlerRank` `Alternate` offers Rules Lawyer for JSON files without claiming them from other apps. `LSSupportsOpeningDocumentsInPlace` lets the Files app hand over the original file, which `PackManager.importFile` reads with security-scoped access. Declaring it also avoids a build warning.

**File: `App/Config/Info.plist`**
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDocumentTypes</key>
	<array>
		<dict>
			<key>CFBundleTypeName</key>
			<string>Rules Lawyer content pack</string>
			<key>CFBundleTypeRole</key>
			<string>Viewer</string>
			<key>LSHandlerRank</key>
			<string>Alternate</string>
			<key>LSItemContentTypes</key>
			<array>
				<string>public.json</string>
			</array>
		</dict>
	</array>
	<key>LSSupportsOpeningDocumentsInPlace</key>
	<true/>
	<key>UIBackgroundModes</key>
	<array>
		<string>audio</string>
	</array>
</dict>
</plist>
```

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
        app.launchArguments = ["-demo", "-demoFast", "-resetDemoData"] + extraArguments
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

- [ ] **Step 6: Run the tests and build for iOS**

Run: `swift test --package-path Packages/RulesLawyerApp 2>&1 | grep -E "warning:|Test run"`
Expected: 72 `LiveSession` tests and 4 `AppUI` tests pass, with no warnings.

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/rules-lawyer-dd build 2>&1 | grep -E "error:|warning:|BUILD (SUCCEEDED|FAILED)"`
Expected: "BUILD SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found."

- [ ] **Step 7: Commit**

```bash
git add Packages/RulesLawyerApp App
git commit -m "Add search, content packs, and pack switcher"
```

### Task 8: Pack and search UI tests

**Files:**
- Test: `App/RulesLawyerUITests/PacksUITests.swift`

**Interfaces:**
- Consumes: Task 7's identifiers, alerts, and launch arguments. The tests write a pack file into the test runner's temporary folder, which the app in the simulator can read.

- [ ] **Step 1: Add the tests**

**File: `App/RulesLawyerUITests/PacksUITests.swift`**
```swift
import XCTest

final class PacksUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// A pack with its own Fireball, which wins over the SRD's because imports go to the top, and a spell the SRD lacks.
    private func writeHomebrewPack() throws -> URL {
        let pack = """
        {
          "format": "rules-lawyer-pack", "schemaVersion": 1, "id": "test.table-homebrew", "name": "Table Homebrew",
          "version": 1, "ruleset": "5e-2014",
          "entries": [
            {"id": "fireball", "name": "Fireball", "category": "spell", "body": "House rule: fireball damage dice are maximized."},
            {"id": "toll-the-dead", "name": "Toll the Dead", "category": "spell", "body": "The sound of a dolorous bell fills the air."}
          ]
        }
        """
        let url = FileManager.default.temporaryDirectory.appending(path: "table-homebrew.json")
        try pack.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @MainActor
    private func launch(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"] + arguments
        app.launch()
        return app
    }

    @MainActor
    private func search(_ text: String, in app: XCUIApplication) {
        if app.buttons["clearSearchButton"].exists {
            app.buttons["clearSearchButton"].tap()
        }
        let field = app.textFields["searchField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(text)
    }

    @MainActor
    func testSearchOpensAResultInTheReaderAndTheFeed() {
        let app = launch(["-resetDemoData"])
        search("fireb", in: app)
        let result = app.buttons["searchResult.Fireball"]
        XCTAssertTrue(result.waitForExistence(timeout: 5))
        result.tap()
        XCTAssertTrue(app.staticTexts["Casting time"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["readerPinButton"].exists)

        app.buttons["clearSearchButton"].tap()
        XCTAssertTrue(app.buttons["feedRow.Fireball"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testAnImportedPackOverridesTheSRDAndTheReaderCanSwitchPacks() throws {
        let app = launch(["-resetDemoData", "-openPack", try writeHomebrewPack().path])
        let added = app.alerts["Added “Table Homebrew”"]
        XCTAssertTrue(added.waitForExistence(timeout: 5))
        added.buttons["OK"].tap()

        search("fireball", in: app)
        app.buttons["searchResult.Fireball"].tap()
        let houseRule = app.staticTexts["House rule: fireball damage dice are maximized."]
        XCTAssertTrue(houseRule.waitForExistence(timeout: 5))

        app.segmentedControls["packSwitcher"].buttons["SRD 5.1"].tap()
        XCTAssertTrue(app.staticTexts["Casting time"].waitForExistence(timeout: 5))
        XCTAssertFalse(houseRule.exists)

        search("toll", in: app)
        app.buttons["searchResult.Toll the Dead"].tap()
        XCTAssertTrue(app.staticTexts["The sound of a dolorous bell fills the air."].waitForExistence(timeout: 5))
    }

    @MainActor
    func testTurningAPackOffHidesItsTermsAndReimportingAsksFirst() throws {
        let file = try writeHomebrewPack()
        let app = launch(["-resetDemoData", "-openPack", file.path])
        XCTAssertTrue(app.alerts["Added “Table Homebrew”"].waitForExistence(timeout: 5))
        app.alerts.buttons["OK"].tap()

        app.buttons["settingsButton"].tap()
        app.buttons["contentPacksLink"].tap()
        let toggle = app.switches["packToggle.test.table-homebrew"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.switches.firstMatch.tap()
        XCTAssertEqual(toggle.value as? String, "0")
        app.navigationBars.buttons["Settings"].tap()
        app.buttons["Done"].tap()

        search("toll", in: app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'No Results'")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["searchResult.Toll the Dead"].exists)

        app.terminate()
        app.launchArguments = ["-demo", "-openPack", file.path]
        app.launch()
        let replace = app.alerts["Replace “Table Homebrew”?"]
        XCTAssertTrue(replace.waitForExistence(timeout: 5))
        replace.buttons["Replace"].tap()
        let updated = app.alerts["Updated “Table Homebrew”"]
        XCTAssertTrue(updated.waitForExistence(timeout: 5))
        updated.buttons["OK"].tap()
        XCTAssertFalse(updated.waitForExistence(timeout: 1))
    }
}
```

- [ ] **Step 2: Run all UI tests in the iPad simulator**

Run: `xcodebuild -project App/RulesLawyer.xcodeproj -scheme RulesLawyer -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -derivedDataPath /tmp/rules-lawyer-dd test 2>&1 | grep -E "error:|warning:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)"`
Expected: 8 test cases pass (2 in `LiveStripUITests`, 3 in `MainScreenUITests`, 3 in `PacksUITests`), then "TEST SUCCEEDED". The only allowed warning is "Metadata extraction skipped, no AppIntents.framework dependency found." Run it a second time; it must pass again.

- [ ] **Step 3: Look at an import**

```bash
cp schema/example-pack.json /tmp/rules-lawyer-example-pack.json
xcrun simctl boot "iPad Pro 13-inch (M5)" 2>/dev/null; xcrun simctl bootstatus "iPad Pro 13-inch (M5)" -b
xcrun simctl install booted /tmp/rules-lawyer-dd/Build/Products/Debug-iphonesimulator/RulesLawyer.app
xcrun simctl launch booted com.matthewdick.ruleslawyer -demo -resetDemoData -openPack /tmp/rules-lawyer-example-pack.json
sleep 3 && xcrun simctl io booted screenshot /tmp/rules-lawyer-import.png
```

Expected: an alert titled "Added “Example Homebrew”" that says "2 entries are now detected and searchable.", with an OK button. Include the screenshot path in your report.

- [ ] **Step 4: Commit**

```bash
git add App/RulesLawyerUITests
git commit -m "Add pack and search UI tests"
```

### Task 9: Check on the iPad (owner, by hand)

An agent can't do this task. Agents executing this plan stop after Task 8 and report.

Build and run the `RulesLawyer` scheme on the iPad from Xcode, over the step 3 build that's already installed. Don't delete the app first.

- [ ] **Pins carried over:** anything you pinned or muted in the step 3 build is still pinned or muted.
- [ ] **First launch:** the app opens as quickly as before. Installing the SRD into the database happens only on this launch.
- [ ] **AirDrop:** AirDrop `schema/example-pack.json` from the Mac and choose Rules Lawyer. "Added “Example Homebrew”" appears. Searching "ember" finds Ember Leap.
- [ ] **Files:** in the Files app, open the same file with Share → Rules Lawyer. The app asks "Replace “Example Homebrew”?" Choose Replace, and "Updated" appears.
- [ ] **The import button:** Settings → Content packs → Import, then pick the file. The same replace question appears; this time, Cancel changes nothing.
- [ ] **An invalid pack:** delete one entry's `body` in a copy of the file and import it. A sheet lists "Entry "…": body is required", and the pack list is unchanged.
- [ ] **Turning packs off:** turn SRD 5.1 off. Its terms leave the feed and search finds only Example Homebrew. Turn it back on: search works again, and SRD pins reappear in their order.
- [ ] **Priority:** save the pack below as `table-homebrew.json`, AirDrop it, and search "fireball". The reader shows the house rule first, with a switcher to SRD 5.1. Drag SRD 5.1 above Table Homebrew in Content packs, and the reader shows the SRD's Fireball first.

```json
{
  "format": "rules-lawyer-pack", "schemaVersion": 1, "id": "test.table-homebrew", "name": "Table Homebrew",
  "version": 1, "ruleset": "5e-2014",
  "entries": [
    {"id": "fireball", "name": "Fireball", "category": "spell", "body": "House rule: fireball damage dice are maximized."}
  ]
}
```
- [ ] **Delete:** swipe to delete Example Homebrew. SRD 5.1 has no delete action.
- [ ] **Relaunch:** force-quit and reopen. The packs, their order, and their on and off states are the same.
- [ ] **Search at the table:** with the on-screen keyboard and with a hardware keyboard, search "conc", "fire", and "grapp". A muted term shows "Muted", and opening it still works.

## Deferred to later steps

| Item | Step |
|---|---|
| Corrections and Settings → Corrections | 5 |
| Attributions & licenses screen, muted-terms manager, Listening settings in the database | 6 |
| My Entries, export, and the everyday-word list for display sizes | 7 |
| "Add manually" and "Fill with AI" on a search miss or a "Couldn't find" item | 7 and 8 |
| App icon, privacy manifest | 9 |
