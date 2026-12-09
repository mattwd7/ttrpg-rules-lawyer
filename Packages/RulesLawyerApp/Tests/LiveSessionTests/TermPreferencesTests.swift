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
