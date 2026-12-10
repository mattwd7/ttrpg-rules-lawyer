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
