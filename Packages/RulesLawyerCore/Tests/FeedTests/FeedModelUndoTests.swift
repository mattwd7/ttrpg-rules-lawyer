import Foundation
import Testing
import RulesContent
import TermMatcher
@testable import Feed

@Suite struct FeedModelUndoTests {
    private func allKeys(_ feed: FeedModel) -> [FeedItemKey] {
        (feed.pinned + feed.heard).map(\.id)
    }

    private func expectUnique(_ feed: FeedModel, sourceLocation: SourceLocation = #_sourceLocation) {
        let keys = allKeys(feed)
        #expect(Set(keys).count == keys.count, "duplicate FeedItemKey", sourceLocation: sourceLocation)
    }

    private func expectNewestFirst(_ feed: FeedModel, sourceLocation: SourceLocation = #_sourceLocation) {
        let times = feed.heard.map(\.lastSurfacedAt)
        #expect(times == times.sorted(by: >), "heard is not newest first", sourceLocation: sourceLocation)
    }

    // MARK: 1. Selection restore

    @Test func undoRestoresSelectionAfterNarrowing() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty), at: at(0))
        #expect(feed.selection == item(lightSpell, lightProperty))

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        #expect(feed.selection == item(lightProperty))

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(lightSpell, lightProperty)])
        #expect(feed.selection == item(lightSpell, lightProperty))
    }

    @Test func undoRestoresSelectionAfterFullRemoval() throws {
        var feed = FeedModel()
        feed.apply(heard(help), at: at(0))
        #expect(feed.selection == item(help))

        let result = feed.removeTerm(help)
        let removed = try #require(result)
        #expect(feed.selection == nil)

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(help)])
        #expect(feed.selection == item(help))
    }

    @Test func undoDoesNotOverrideSelectionChosenAfterRemoval() throws {
        var feed = FeedModel()
        feed.apply(heard(help), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.select(item(help), at: at(2))

        let result = feed.removeTerm(help)
        let removed = try #require(result)
        feed.select(item(fireball), at: at(3))

        feed.undoRemove(removed)
        #expect(feed.selection == item(fireball))
    }

    @Test func undoLeavesUnrelatedSelectionAlone() throws {
        var feed = FeedModel()
        feed.apply(heard(help, size: .chip), at: at(0))
        feed.apply(heard(fireball), at: at(1))

        let result = feed.removeTerm(help)
        let removed = try #require(result)
        feed.undoRemove(removed)
        #expect(feed.selection == item(fireball))
    }

    // MARK: 2. Pinned collision on narrowing

    @Test func narrowingIntoAPinnedItemRemovesInsteadOfDuplicating() throws {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.pin(item(stunned), displaySize: .card, at: at(1))
        feed.apply(heard(fireball, stunned), at: at(2))

        let result = feed.removeTerm(fireball)
        let removed = try #require(result)
        #expect(feed.heard.isEmpty)
        #expect(feed.pinned.map(\.id) == [item(stunned)])
        #expect(feed.pinned[0].heardCount == 1)
        expectUnique(feed)

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(fireball, stunned)])
        #expect(feed.pinned.map(\.id) == [item(stunned)])
        expectUnique(feed)
    }

    // MARK: 3a. Undo narrowing after intervening events

    @Test func undoNarrowingKeepsNewerCountAndRecency() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty, size: .chip), at: at(0))
        feed.apply(heard(fireball), at: at(1))

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        feed.apply(heard(lightProperty, size: .chip), at: at(5))
        #expect(feed.heard.map(\.id) == [item(lightProperty), item(fireball)])

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(lightSpell, lightProperty), item(fireball)])
        #expect(feed.heard[0].heardCount == 2)
        #expect(feed.heard[0].lastSurfacedAt == at(5))
        expectNewestFirst(feed)
    }

    @Test func undoNarrowingKeepsNewerCountWhenNarrowedItemWasMentionedMore() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty, size: .chip), at: at(0))

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        feed.apply(heard(lightProperty, size: .chip), at: at(1))
        feed.apply(heard(lightProperty, size: .chip), at: at(2))
        #expect(feed.heard[0].heardCount == 3)

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(lightSpell, lightProperty)])
        #expect(feed.heard[0].heardCount == 3)
        #expect(feed.heard[0].lastSurfacedAt == at(2))
    }

    @Test func undoNarrowingKeepsOriginalCountAndRecencyWhenTheyAreLarger() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty, size: .chip), at: at(0))
        feed.apply(heard(fireball), at: at(1))

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        #expect(removed.changes.count == 1)

        // The public API can't make the narrowed item's state smaller than the original's,
        // so hand-craft a change whose original is ahead of the narrowed item.
        var original = try #require(removed.changes.first).original
        original.heardCount = 5
        original.lastSurfacedAt = at(9)
        let ahead = RemovedTerm(
            term: removed.term,
            changes: [RemovedTerm.Change(original: original, narrowedID: item(lightProperty), changedSelection: false)]
        )

        feed.undoRemove(ahead)
        #expect(feed.heard.map(\.id) == [item(lightSpell, lightProperty), item(fireball)])
        #expect(feed.heard[0].heardCount == 5)
        #expect(feed.heard[0].lastSurfacedAt == at(9))
        expectNewestFirst(feed)
    }

    @Test func undoNarrowingMovesSelectionOffTheNarrowedKey() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty, size: .chip), at: at(0))
        #expect(feed.selection == nil)

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        feed.select(item(lightProperty), at: at(1))
        #expect(feed.selection == item(lightProperty))

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(lightSpell, lightProperty)])
        #expect(feed.selection == item(lightSpell, lightProperty))
    }

    @Test func undoNarrowingMovesSelectionWhenNarrowedCardWasSurfacedAfterwards() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty), at: at(0))

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        feed.apply(heard(fireball), at: at(1))
        feed.apply(heard(lightProperty), at: at(2))
        #expect(feed.selection == item(lightProperty))

        feed.undoRemove(removed)
        #expect(feed.selection == item(lightSpell, lightProperty))
        #expect(feed.heard.contains { $0.id == feed.selection })
    }

    // MARK: 3b. Undo removal after intervening events

    @Test func undoRemovalReinsertsByRecencyNotOldIndex() throws {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(help, size: .chip), at: at(1))
        feed.apply(heard(stunned), at: at(2))

        let result = feed.removeTerm(help)
        let removed = try #require(result)
        feed.apply(heard(fireball), at: at(5))
        #expect(feed.heard.map(\.id) == [item(fireball), item(stunned)])

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(fireball), item(stunned), item(help)])
        expectNewestFirst(feed)
    }

    // MARK: 3c. Undo colliding with newer items

    @Test func undoNarrowingSkipsWhenOriginalTermsReappeared() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty), at: at(0))

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        feed.apply(heard(lightSpell, lightProperty), at: at(5))
        #expect(feed.heard.map(\.id) == [item(lightSpell, lightProperty), item(lightProperty)])

        feed.undoRemove(removed)
        expectUnique(feed)
        expectNewestFirst(feed)
        #expect(Set(feed.heard.map(\.id)) == [item(lightSpell, lightProperty), item(lightProperty)])
    }

    @Test func undoRemovalSkipsWhenSameTermsHeardAgain() throws {
        var feed = FeedModel()
        feed.apply(heard(help, size: .chip), at: at(0))

        let result = feed.removeTerm(help)
        let removed = try #require(result)
        feed.apply(heard(help, size: .chip), at: at(5))

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(help)])
        #expect(feed.heard[0].lastSurfacedAt == at(5))
        #expect(feed.heard[0].heardCount == 1)
    }

    @Test func undoRemovalSkipsWhenSameTermsWerePinnedAfterwards() throws {
        var feed = FeedModel()
        feed.apply(heard(help, size: .chip), at: at(0))

        let result = feed.removeTerm(help)
        let removed = try #require(result)
        feed.pin(item(help), displaySize: .chip, at: at(1))

        feed.undoRemove(removed)
        #expect(feed.heard.isEmpty)
        #expect(feed.pinned.map(\.id) == [item(help)])
    }

    @Test func undoNarrowingSkipsWhenNarrowedItemWasPinnedAfterwards() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty), at: at(0))

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        feed.pin(item(lightProperty), displaySize: .card, at: at(1))

        feed.undoRemove(removed)
        #expect(feed.heard.isEmpty)
        #expect(feed.pinned.map(\.id) == [item(lightProperty)])
        #expect(feed.selection == item(lightProperty))
    }
}
