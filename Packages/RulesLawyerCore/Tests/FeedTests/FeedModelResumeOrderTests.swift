import Foundation
import Testing
import RulesContent
import TermMatcher
@testable import Feed

private let prone = TermKey(category: .condition, name: "Prone")

@Suite struct FeedModelResumeOrderTests {
    @Test func replayedOlderCardStaysBelowNewerCommandResult() {
        var feed = FeedModel()
        feed.touch(at: at(10))
        feed.apply(heard(prone), at: at(11))
        feed.apply(.asked(keys: [fireball]), at: at(12))
        feed.tick(now: at(30))

        #expect(feed.heard.map(\.id) == [item(fireball), item(prone)])
        #expect(feed.selection == item(fireball))
    }

    @Test func replayedCardNewerThanSelectionTakesIt() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.touch(at: at(10))
        feed.apply(heard(prone), at: at(11))
        feed.tick(now: at(30))

        #expect(feed.heard.map(\.id) == [item(prone), item(stunned)])
        #expect(feed.selection == item(prone))
    }

    @Test func replayedCardTakesSelectionWhenNothingSelected() {
        var feed = FeedModel()
        feed.touch(at: at(10))
        feed.apply(heard(prone), at: at(11))
        feed.tick(now: at(30))

        #expect(feed.selection == item(prone))
    }

    @Test func replayedRepeatMentionStillMovesToTopAndCounts() {
        var feed = FeedModel()
        feed.apply(heard(stunned), at: at(0))
        feed.apply(heard(fireball), at: at(1))
        feed.touch(at: at(10))
        feed.apply(heard(stunned), at: at(11))
        feed.tick(now: at(30))

        #expect(feed.heard.map(\.id) == [item(stunned), item(fireball)])
        #expect(feed.heard[0].heardCount == 2)
        #expect(feed.heard[0].lastSurfacedAt == at(11))
        #expect(feed.selection == item(stunned))
    }
}
