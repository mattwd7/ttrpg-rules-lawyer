import Foundation
import Testing
import RulesContent
@testable import Feed

@Suite struct FeedRowsTests {
    func feedItem(_ key: TermKey, _ size: DisplaySize, _ seconds: TimeInterval, origin: FeedItem.Origin = .heard) -> FeedItem {
        FeedItem(id: .terms([key]), displaySize: size, origin: origin, lastSurfacedAt: at(seconds), heardCount: 1)
    }

    @Test func groupsConsecutiveChipsWithinAMinute() {
        let items = [
            feedItem(help, .chip, 100),
            feedItem(lightSpell, .chip, 90),
            feedItem(fireball, .card, 80),
            feedItem(stunned, .chip, 70),
        ]

        #expect(FeedRows.build(items) == [
            .chipGroup([items[0], items[1]]),
            .item(items[2]),
            .chipGroup([items[3]]),
        ])
    }

    @Test func startsNewGroupAfterTheWindow() {
        let items = [
            feedItem(help, .chip, 200),
            feedItem(lightSpell, .chip, 150),
            feedItem(lightProperty, .chip, 130),
        ]

        #expect(FeedRows.build(items) == [
            .chipGroup([items[0], items[1]]),
            .chipGroup([items[2]]),
        ])
    }

    @Test func askedItemsAreNeverGrouped() {
        let items = [
            feedItem(help, .chip, 100),
            feedItem(lightSpell, .chip, 95, origin: .asked),
        ]

        #expect(FeedRows.build(items) == [.chipGroup([items[0]]), .item(items[1])])
    }

    @Test func rowIDsComeFromFirstItem() {
        let items = [feedItem(help, .chip, 10), feedItem(lightSpell, .chip, 5)]
        #expect(FeedRows.build(items).map(\.id) == [.terms([help])])
    }
}
