import Foundation
import RulesContent
import TermMatcher

public struct RemovedTerm: Equatable, Sendable {
    public let term: TermKey
    let changes: [Change]

    struct Change: Equatable, Sendable {
        let original: FeedItem
        /// The id the item was narrowed to, or nil if the item was removed outright.
        let narrowedID: FeedItemKey?
        /// True if the removal rewrote `selection` (to `narrowedID`, or nil on removal).
        let changedSelection: Bool
    }
}

public struct FeedModel: Sendable {
    public var resumeAfter: TimeInterval
    public private(set) var pinned: [FeedItem] = []
    public private(set) var heard: [FeedItem] = []
    public private(set) var isFrozen = false
    public private(set) var selection: FeedItemKey?
    private var queued: [QueuedDetection] = []
    private var lastTouchAt: Date?

    private struct QueuedDetection: Sendable {
        let detection: Detection
        let at: Date
    }

    public init(resumeAfter: TimeInterval = 20) {
        self.resumeAfter = resumeAfter
    }

    public var newCount: Int {
        Set(queued.compactMap { Self.key(for: $0.detection) }).count
    }

    public mutating func apply(_ detection: Detection, at now: Date) {
        if case .heard = detection, isFrozen {
            queued.append(QueuedDetection(detection: detection, at: now))
        } else {
            surface(detection, at: now)
        }
    }

    /// Puts heard terms at the top of the feed and opens them, even while the feed is held.
    /// Used right after the user saves a correction, so they see it work.
    public mutating func reveal(_ keys: Set<TermKey>, displaySize: DisplaySize, at now: Date) {
        guard !keys.isEmpty else { return }
        surface(.heard(keys: keys, displaySize: displaySize), at: now)
        selection = .terms(keys)
    }

    public mutating func touch(at now: Date) {
        isFrozen = true
        lastTouchAt = now
    }

    public mutating func select(_ key: FeedItemKey, at now: Date) {
        touch(at: now)
        selection = key
    }

    /// How much of the hold is left, from 1 (just touched) down to 0 (about to resume).
    /// Nil when the feed isn't held.
    public func holdRemainingFraction(at now: Date) -> Double? {
        guard isFrozen, let lastTouchAt else { return nil }
        guard resumeAfter > 0 else { return 0 }
        let remaining = 1 - now.timeIntervalSince(lastTouchAt) / resumeAfter
        return min(1, max(0, remaining))
    }

    public mutating func tick(now: Date) {
        guard isFrozen, let lastTouchAt, now.timeIntervalSince(lastTouchAt) >= resumeAfter else { return }
        resume()
    }

    public mutating func showNew() {
        resume()
    }

    public mutating func pin(_ key: FeedItemKey, displaySize: DisplaySize, at now: Date) {
        guard !pinned.contains(where: { $0.id == key }) else { return }
        if let index = heard.firstIndex(where: { $0.id == key }) {
            pinned.append(heard.remove(at: index))
        } else {
            pinned.append(FeedItem(id: key, displaySize: displaySize, origin: .heard, lastSurfacedAt: now, heardCount: 0))
        }
    }

    public mutating func unpin(_ key: FeedItemKey) {
        guard let index = pinned.firstIndex(where: { $0.id == key }) else { return }
        let item = pinned.remove(at: index)
        guard item.heardCount > 0 else { return }
        insertByRecency(item)
    }

    public mutating func removeTerm(_ term: TermKey) -> RemovedTerm? {
        queued = queued.compactMap { queuedItem in
            guard case .heard(let keys, let size) = queuedItem.detection else { return queuedItem }
            let remaining = keys.subtracting([term])
            return remaining.isEmpty ? nil : QueuedDetection(detection: .heard(keys: remaining, displaySize: size), at: queuedItem.at)
        }

        var changes: [RemovedTerm.Change] = []
        var index = 0
        while index < heard.count {
            let original = heard[index]
            guard case .terms(let keys) = original.id, keys.contains(term) else {
                index += 1
                continue
            }
            let remaining = keys.subtracting([term])
            let narrowed = FeedItemKey.terms(remaining)
            let changedSelection = selection == original.id
            // Collision rule: if another item (heard or pinned) already has exactly the
            // narrowed terms, the narrowed item is removed rather than duplicated.
            if !remaining.isEmpty, !containsItem(narrowed) {
                heard[index].id = narrowed
                changes.append(RemovedTerm.Change(original: original, narrowedID: narrowed, changedSelection: changedSelection))
                if changedSelection { selection = narrowed }
                index += 1
            } else {
                heard.remove(at: index)
                changes.append(RemovedTerm.Change(original: original, narrowedID: nil, changedSelection: changedSelection))
                if changedSelection { selection = nil }
            }
        }
        return changes.isEmpty ? nil : RemovedTerm(term: term, changes: changes)
    }

    /// Undoes a `removeTerm`. Intervening events are never clobbered and the feed never
    /// ends up with duplicate keys, a dangling selection, or out-of-order `heard`:
    ///
    /// - Narrowed item still in `heard`: re-expand it to its original terms, keeping the
    ///   larger `heardCount`, the later `lastSurfacedAt` and a card size if either was a
    ///   card; origin and everything else stay as they are now. If the original terms are
    ///   already used by another heard/pinned item, the re-expansion is skipped.
    /// - Narrowed item pinned since: left alone (nothing to restore).
    /// - Removed (or narrowed item gone): re-insert the original by `lastSurfacedAt`
    ///   recency, unless a heard/pinned item already has those terms (skipped).
    /// - Selection: if it points at the narrowed id that a re-expansion just replaced, it
    ///   follows to the original id. Otherwise it is restored to the original id only if
    ///   the removal had changed it, the selection still holds the value the removal gave
    ///   it, and the original item exists.
    public mutating func undoRemove(_ removed: RemovedTerm) {
        for change in removed.changes.reversed() {
            let originalID = change.original.id
            var restored = false

            if let narrowedID = change.narrowedID, let index = heard.firstIndex(where: { $0.id == narrowedID }) {
                if !containsItem(originalID) {
                    var merged = heard[index]
                    merged.id = originalID
                    merged.heardCount = max(merged.heardCount, change.original.heardCount)
                    if change.original.displaySize == .card { merged.displaySize = .card }
                    if change.original.lastSurfacedAt > merged.lastSurfacedAt {
                        merged.lastSurfacedAt = change.original.lastSurfacedAt
                        heard.remove(at: index)
                        insertByRecency(merged)
                    } else {
                        heard[index] = merged
                    }
                    restored = true
                    // The narrowed key no longer exists: never leave selection on it.
                    if selection == narrowedID { selection = originalID }
                }
            } else if change.narrowedID != nil, pinned.contains(where: { $0.id == change.narrowedID }) {
                continue
            } else if !containsItem(originalID) {
                insertByRecency(change.original)
                restored = true
            }

            if restored, change.changedSelection, selection == change.narrowedID {
                selection = originalID
            }
        }
    }

    private func containsItem(_ key: FeedItemKey) -> Bool {
        heard.contains(where: { $0.id == key }) || pinned.contains(where: { $0.id == key })
    }

    private mutating func insertByRecency(_ item: FeedItem) {
        let position = heard.firstIndex(where: { $0.lastSurfacedAt < item.lastSurfacedAt }) ?? heard.endIndex
        heard.insert(item, at: position)
    }

    public mutating func clear() {
        heard = []
        queued = []
        if let selection, !pinned.contains(where: { $0.id == selection }) {
            self.selection = nil
        }
    }

    private mutating func resume() {
        isFrozen = false
        lastTouchAt = nil
        let pending = queued
        queued = []
        for queuedItem in pending {
            surface(queuedItem.detection, at: queuedItem.at, isReplay: true)
        }
    }

    /// `isReplay` marks a queued detection being replayed after a freeze: it is placed by
    /// recency and only takes the reader if it is newer than the current selection.
    private mutating func surface(_ detection: Detection, at now: Date, isReplay: Bool = false) {
        guard let key = Self.key(for: detection) else { return }
        let size: DisplaySize = switch detection {
        case .heard(_, let displaySize): displaySize
        case .asked, .notFound: .card
        }
        let origin: FeedItem.Origin = switch detection {
        case .heard: .heard
        case .asked: .asked
        case .notFound: .notFound
        }

        let selectedAt = selection.flatMap { selected in
            (heard + pinned).first(where: { $0.id == selected })?.lastSurfacedAt
        }

        if let index = pinned.firstIndex(where: { $0.id == key }) {
            pinned[index].heardCount += 1
            pinned[index].lastSurfacedAt = now
            if origin != .heard { pinned[index].origin = origin }
        } else {
            var item = FeedItem(id: key, displaySize: size, origin: origin, lastSurfacedAt: now, heardCount: 1)
            if let index = heard.firstIndex(where: { $0.id == key }) {
                let existing = heard.remove(at: index)
                item.heardCount = existing.heardCount + 1
                if origin == .heard { item.origin = existing.origin }
                if existing.displaySize == .card { item.displaySize = .card }
            }
            if isReplay {
                insertByRecency(item)
            } else {
                heard.insert(item, at: 0)
            }
        }

        if origin != .heard || size == .card, !isReplay || selectedAt.map({ now > $0 }) ?? true {
            selection = key
        }
    }

    static func key(for detection: Detection) -> FeedItemKey? {
        switch detection {
        case .heard(let keys, _), .asked(let keys):
            keys.isEmpty ? nil : .terms(keys)
        case .notFound(let query):
            .notFound(query)
        }
    }
}
