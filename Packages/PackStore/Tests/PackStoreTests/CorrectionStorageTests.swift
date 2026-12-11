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
