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

/// Imports and manages packs and corrections, and keeps the session's content in step with them.
@MainActor
@Observable
public final class PackManager {
    /// Installed packs in priority order.
    public private(set) var packs: [InstalledPack] = []
    /// Saved corrections, by phrase, including inactive ones.
    public private(set) var corrections: [Correction] = []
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
        corrections = (try? database.corrections()) ?? []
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

    // MARK: Corrections

    /// Saves a correction made in the strip, rebuilds matching, and shows the term in the feed once it's saved.
    public func addCorrection(_ phrase: String, for term: TermKey, at date: Date = Date()) {
        guard change({ try database.add(Correction(phrase: phrase, term: term, createdAt: date)) }) else { return }
        session.showCorrected(term)
    }

    public func deleteCorrection(_ correction: Correction) {
        change { try database.delete(correction) }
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

    @discardableResult
    private func change(_ operation: () throws -> Void) -> Bool {
        var succeeded = true
        do {
            try operation()
        } catch PackStoreError.builtInPack {
            notice = .failed("The built-in pack can't be deleted. Turn it off instead.")
            succeeded = false
        } catch {
            notice = .failed(error.localizedDescription)
            succeeded = false
        }
        reload()
        return succeeded
    }

    private func reload() {
        do {
            packs = try database.installedPacks()
            corrections = try database.corrections()
            session.replaceLibrary(ContentLibrary(packs: try database.enabledPacks(), corrections: corrections))
        } catch {
            notice = .failed(error.localizedDescription)
        }
        revision += 1
    }
}
