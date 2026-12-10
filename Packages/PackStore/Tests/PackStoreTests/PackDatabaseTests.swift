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
