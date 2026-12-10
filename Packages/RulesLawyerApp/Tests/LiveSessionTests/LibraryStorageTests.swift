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
