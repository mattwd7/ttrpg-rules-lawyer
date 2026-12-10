import Foundation
import Testing
@testable import TermMatcher

@Suite struct SettledTextTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 0)
    func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    @Test func wordsSettleAfterOneSecond() {
        var text = SettledText()
        text.update("I cast fireball", at: at(0))
        #expect(text.settledCount(at: at(0.9)) == 0)
        #expect(text.settledCount(at: at(1)) == 3)
    }

    @Test func newWordsSettleOnTheirOwnClock() {
        var text = SettledText()
        text.update("I cast", at: at(0))
        text.update("I cast fireball at", at: at(0.6))
        #expect(text.settledCount(at: at(1)) == 2)
        #expect(text.settledCount(at: at(1.6)) == 4)
    }

    @Test func aChangedWordRestartsItAndEverythingAfterIt() {
        var text = SettledText()
        text.update("I cast fire ball at them", at: at(0))
        text.update("I cast fireball at them", at: at(0.5))
        #expect(text.settledCount(at: at(1.2)) == 2)
        #expect(text.settledCount(at: at(1.5)) == 5)
    }

    @Test func caseAndPunctuationChangesKeepTheWordsSettled() {
        var text = SettledText()
        text.update("rules lawyer what does dash", at: at(0))
        text.update("Rules lawyer, what does Dash do?", at: at(0.8))
        #expect(text.settledCount(at: at(1)) == 5)
    }

    @Test func aDifferentStartBeginsUnsettled() {
        var text = SettledText()
        text.update("fireball and stunned", at: at(0))
        text.update("stunned now", at: at(2))
        #expect(text.settledCount(at: at(2.5)) == 0)
        #expect(text.settledCount(at: at(3)) == 2)
    }

    @Test func clearForgetsTheText() {
        var text = SettledText()
        text.update("I cast fireball", at: at(0))
        text.clear()
        #expect(text.settledCount(at: at(5)) == 0)
    }

    @Test func theDelayIsAdjustable() {
        var text = SettledText(delay: 0.5)
        text.update("fireball", at: at(0))
        #expect(text.settledCount(at: at(0.5)) == 1)
    }
}
