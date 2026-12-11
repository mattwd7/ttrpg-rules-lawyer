import Foundation
import GRDB
@testable import PackStore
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
        session = SessionModel(library: ContentLibrary(packs: try database.enabledPacks(), corrections: []), engine: DrivenEngine(), sleep: { _ in })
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

    @Test func aCorrectionThatFailsToSaveShowsNoTerm() throws {
        try database.queue.write { db in
            try db.execute(sql: "CREATE TRIGGER refuse BEFORE INSERT ON correction BEGIN SELECT RAISE(ABORT, 'disk full'); END")
        }
        manager.addCorrection("vein on", for: Fixtures.stunned)
        guard case .failed(let message) = manager.notice else {
            Issue.record("Expected a failed notice, got \(String(describing: manager.notice))")
            return
        }
        #expect(message.contains("disk full"))
        #expect(session.feed.heard.isEmpty)
        #expect(session.feed.selection == nil)
        #expect(manager.corrections.isEmpty)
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
