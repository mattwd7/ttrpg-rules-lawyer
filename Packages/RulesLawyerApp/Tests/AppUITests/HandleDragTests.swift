@testable import AppUI
import CoreGraphics
import LiveSession
import Testing

struct HandleDragTests {
    /// Three rows of two words, 20 points tall. Only the bottom two rows are scrolled into view.
    let frames: [StripWord.Source: CGRect] = [
        .init(lineID: 0, index: 0): CGRect(x: 0, y: 0, width: 40, height: 20),
        .init(lineID: 0, index: 1): CGRect(x: 50, y: 0, width: 40, height: 20),
        .init(lineID: 1, index: 0): CGRect(x: 0, y: 20, width: 40, height: 20),
        .init(lineID: 1, index: 1): CGRect(x: 50, y: 20, width: 40, height: 20),
        .init(lineID: 2, index: 0): CGRect(x: 0, y: 40, width: 40, height: 20),
        .init(lineID: 2, index: 1): CGRect(x: 50, y: 40, width: 40, height: 20),
    ]
    let visible = CGRect(x: 0, y: 20, width: 100, height: 40)

    @Test func prefersAWordOnThePointsRow() {
        #expect(HandleDrag.target(for: CGPoint(x: 95, y: 30), frames: frames, visible: visible) == .init(lineID: 1, index: 1))
    }

    @Test func aDragPastTheTopStopsAtTheTopVisibleRow() {
        #expect(HandleDrag.target(for: CGPoint(x: 10, y: 10), frames: frames, visible: visible) == .init(lineID: 1, index: 0))
        #expect(HandleDrag.target(for: CGPoint(x: 60, y: -200), frames: frames, visible: visible) == .init(lineID: 1, index: 1))
    }

    @Test func aDragPastTheBottomStopsAtTheBottomRow() {
        #expect(HandleDrag.target(for: CGPoint(x: 60, y: 300), frames: frames, visible: visible) == .init(lineID: 2, index: 1))
    }

    @Test func withoutAVisibleAreaEveryWordCounts() {
        #expect(HandleDrag.target(for: CGPoint(x: 10, y: 10), frames: frames, visible: .zero) == .init(lineID: 0, index: 0))
    }
}
