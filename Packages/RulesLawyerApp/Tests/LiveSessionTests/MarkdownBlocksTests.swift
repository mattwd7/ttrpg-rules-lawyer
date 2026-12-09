import Foundation
import Testing
@testable import LiveSession

struct MarkdownBlocksTests {
    @Test func paragraphsAreSeparatedByBlankLines() {
        let blocks = MarkdownBlocks.parse("First line\nstill first.\n\n**Bold heading**\n\nSecond.")
        #expect(blocks == [.paragraph("First line still first."), .paragraph("**Bold heading**"), .paragraph("Second.")])
    }

    @Test func bulletsWithEitherMarker() {
        let blocks = MarkdownBlocks.parse("Intro.\n- one\n- *two*\n\n* three")
        #expect(blocks == [.paragraph("Intro."), .bullets(["one", "*two*"]), .bullets(["three"])])
    }

    @Test func boldTextIsNotABullet() {
        #expect(MarkdownBlocks.parse("**Bold** start") == [.paragraph("**Bold** start")])
    }

    @Test func numberedLists() {
        #expect(MarkdownBlocks.parse("1. first\n2.  second") == [.numbered(["first", "second"])])
    }

    @Test func tablesDropTheSeparatorRow() {
        let body = "| Size | HP |\n|---|:--:|\n| Tiny | 20 |\n| Small | 25 |"
        #expect(MarkdownBlocks.parse(body) == [.table(header: ["Size", "HP"], rows: [["Tiny", "20"], ["Small", "25"]])])
    }

    @Test func emptyCellsAreKept() {
        #expect(MarkdownBlocks.parse("| a | | c |") == [.table(header: ["a", "", "c"], rows: [])])
    }
}

struct RelativeTimeTests {
    @Test func labels() {
        let start = Fixtures.start
        #expect(RelativeTime.text(since: start, now: start) == "just now")
        #expect(RelativeTime.text(since: start, now: start + 59) == "just now")
        #expect(RelativeTime.text(since: start, now: start + 60) == "1 min ago")
        #expect(RelativeTime.text(since: start, now: start + 3599) == "59 min ago")
        #expect(RelativeTime.text(since: start, now: start + 7200) == "2 hr ago")
        #expect(RelativeTime.text(since: start + 5, now: start) == "just now")
    }
}
