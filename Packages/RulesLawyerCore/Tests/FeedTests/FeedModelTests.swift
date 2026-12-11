import Foundation
import Testing
import RulesContent
import TermMatcher
@testable import Feed

let fireball = TermKey(category: .spell, name: "Fireball")
let stunned = TermKey(category: .condition, name: "Stunned")
let help = TermKey(category: .action, name: "Help")
let concentration = TermKey(category: .rule, name: "Concentration")
let lightSpell = TermKey(category: .spell, name: "Light")
let lightProperty = TermKey(category: .weaponProperty, name: "Light")

let t0 = Date(timeIntervalSinceReferenceDate: 0)
func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }
func heard(_ keys: TermKey..., size: DisplaySize = .card) -> Detection { .heard(keys: Set(keys), displaySize: size) }
func item(_ keys: TermKey...) -> FeedItemKey { .terms(Set(keys)) }

@Suite struct FeedModelTests {
    @Test func cardSurfacesAtTopAndTakesReader() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))

        #expect(feed.heard.map(\.id) == [item(fireball), item(stunned)])
        #expect(feed.selection == item(fireball))
    }

    @Test func chipSurfacesWithoutTakingReader() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(help, size: .chip), at: at(1))

        #expect(feed.heard.map(\.id) == [item(help), item(fireball)])
        #expect(feed.selection == item(fireball))
    }

    @Test func repeatMentionMovesToTopImmediatelyAndCounts() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.apply(heard(stunned), at: at(2))

        #expect(feed.heard.map(\.id) == [item(stunned), item(fireball)])
        #expect(feed.heard[0].heardCount == 2)
        #expect(feed.heard[0].lastSurfacedAt == at(2))
    }

    @Test func touchFreezesAndQueuesHeardTerms() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.touch(at: at(10))
        feed.apply(heard(stunned), at: at(11))
        feed.apply(heard(help, size: .chip), at: at(12))
        feed.apply(heard(stunned), at: at(13))

        #expect(feed.isFrozen)
        #expect(feed.heard.map(\.id) == [item(fireball), item(stunned)])
        #expect(feed.newCount == 2)
    }

    @Test func resumesAfterIdleAndAppliesQueueInOrder() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.touch(at: at(10))
        feed.apply(heard(stunned), at: at(11))

        feed.tick(now: at(29))
        #expect(feed.isFrozen)

        feed.tick(now: at(30))
        #expect(!feed.isFrozen)
        #expect(feed.heard.map(\.id) == [item(stunned), item(fireball)])
        #expect(feed.newCount == 0)
        #expect(feed.selection == item(stunned))
    }

    @Test func holdRemainingFractionDrainsAndResetsOnTouch() {
        var feed = FeedModel(resumeAfter: 20)
        #expect(feed.holdRemainingFraction(at: at(0)) == nil)

        feed.touch(at: at(0))
        #expect(feed.holdRemainingFraction(at: at(0)) == 1)
        #expect(feed.holdRemainingFraction(at: at(5)) == 0.75)
        #expect(feed.holdRemainingFraction(at: at(40)) == 0)

        feed.touch(at: at(10))
        #expect(feed.holdRemainingFraction(at: at(10)) == 1)

        feed.showNew()
        #expect(feed.holdRemainingFraction(at: at(11)) == nil)
    }

    @Test func touchingAgainExtendsTheFreeze() {
        var feed = FeedModel(resumeAfter: 20)
        feed.touch(at: at(0))
        feed.touch(at: at(15))
        feed.tick(now: at(25))
        #expect(feed.isFrozen)
        feed.tick(now: at(35))
        #expect(!feed.isFrozen)
    }

    @Test func showNewAppliesQueueImmediately() {
        var feed = FeedModel()
        feed.touch(at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.showNew()

        #expect(!feed.isFrozen)
        #expect(feed.heard.map(\.id) == [item(fireball)])
    }

    @Test func commandResultsBreakThroughFreeze() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.touch(at: at(1))
        feed.apply(.asked(keys: [lightSpell]), at: at(2))
        feed.apply(.notFound(query: "toll the dead"), at: at(3))

        #expect(feed.isFrozen)
        #expect(feed.heard.map(\.id) == [.notFound("toll the dead"), item(lightSpell), item(fireball)])
        #expect(feed.heard[1].origin == .asked)
        #expect(feed.heard[1].displaySize == .card)
        #expect(feed.selection == .notFound("toll the dead"))
    }

    @Test func askedOriginSurvivesLaterAmbientMention() {
        var feed = FeedModel()
        feed.apply(.asked(keys: [stunned]), at: at(0))
        feed.apply(heard(stunned), at: at(5))

        #expect(feed.heard[0].origin == .asked)
        #expect(feed.heard[0].heardCount == 2)
    }

    @Test func selectFreezesAndSetsReader() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.select(item(stunned), at: at(2))

        #expect(feed.isFrozen)
        #expect(feed.selection == item(stunned))
    }

    @Test func pinnedItemsStayPinnedWhenHeardAgain() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(stunned), at: at(1))
        feed.pin(item(fireball), displaySize: .card, at: at(2))
        feed.apply(heard(fireball), at: at(3))

        #expect(feed.pinned.map(\.id) == [item(fireball)])
        #expect(feed.pinned[0].heardCount == 2)
        #expect(feed.heard.map(\.id) == [item(stunned)])
    }

    @Test func pinCanRestoreAnUnheardTermAndUnpinDropsIt() {
        var feed = FeedModel()
        feed.pin(item(concentration), displaySize: .card, at: at(0))
        #expect(feed.pinned.map(\.id) == [item(concentration)])
        #expect(feed.pinned[0].heardCount == 0)

        feed.unpin(item(concentration))
        #expect(feed.pinned.isEmpty)
        #expect(feed.heard.isEmpty)
    }

    @Test func unpinReturnsItemByRecency() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(stunned), at: at(5))
        feed.apply(heard(help, size: .chip), at: at(10))
        feed.pin(item(stunned), displaySize: .card, at: at(11))
        feed.unpin(item(stunned))

        #expect(feed.heard.map(\.id) == [item(help), item(stunned), item(fireball)])
    }

    @Test func removeTermDropsItemAndUndoRestoresPosition() throws {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(help, size: .chip), at: at(1))
        feed.apply(heard(stunned), at: at(2))

        let result = feed.removeTerm(help)
        let removed = try #require(result)
        #expect(removed.term == help)
        #expect(feed.heard.map(\.id) == [item(stunned), item(fireball)])

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(stunned), item(help), item(fireball)])
    }

    @Test func removeTermNarrowsSharedItemAndUndoWidensIt() throws {
        var feed = FeedModel()
        feed.apply(heard(lightSpell, lightProperty, size: .chip), at: at(0))

        let result = feed.removeTerm(lightSpell)
        let removed = try #require(result)
        #expect(feed.heard.map(\.id) == [item(lightProperty)])

        feed.undoRemove(removed)
        #expect(feed.heard.map(\.id) == [item(lightSpell, lightProperty)])
    }

    @Test func removeTermAlsoDropsQueuedMentions() {
        var feed = FeedModel()
        feed.touch(at: at(0))
        feed.apply(heard(help, size: .chip), at: at(1))
        _ = feed.removeTerm(help)
        #expect(feed.newCount == 0)
        feed.showNew()
        #expect(feed.heard.isEmpty)
    }

    @Test func removeTermIgnoresPinnedItems() {
        var feed = FeedModel()
        feed.apply(heard(help, size: .chip), at: at(0))
        feed.pin(item(help), displaySize: .chip, at: at(1))
        let result = feed.removeTerm(help)
        #expect(result == nil)
        #expect(feed.pinned.map(\.id) == [item(help)])
    }

    @Test func clearKeepsPins() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.apply(heard(stunned), at: at(1))
        feed.pin(item(fireball), displaySize: .card, at: at(2))
        feed.clear()

        #expect(feed.heard.isEmpty)
        #expect(feed.pinned.map(\.id) == [item(fireball)])
        #expect(feed.selection == nil)
    }

    @Test func revealShowsAndOpensATermEvenWhileHeld() {
        var feed = FeedModel()
        feed.apply(heard(fireball), at: at(0))
        feed.touch(at: at(1))
        feed.reveal([help], displaySize: .chip, at: at(2))

        #expect(feed.heard.map(\.id) == [item(help), item(fireball)])
        #expect(feed.heard.first?.origin == .heard)
        #expect(feed.selection == item(help))
        #expect(feed.isFrozen)
        #expect(feed.newCount == 0)
    }

    @Test func revealOfAnItemAlreadyInTheFeedMovesItUp() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.reveal([stunned], displaySize: .card, at: at(2))
        #expect(feed.heard.map(\.id) == [item(stunned), item(fireball)])
        #expect(feed.heard.first?.heardCount == 2)
    }
}
