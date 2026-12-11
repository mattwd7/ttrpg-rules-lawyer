import Feed
import Foundation
import RulesContent
import TermMatcher
import Testing
@testable import LiveSession

@Suite struct StripWordsTests {
    func line(_ text: String, at: Date = Fixtures.start) -> TranscriptBuffer.Line {
        var engine = DetectionEngine(index: Fixtures.library.index)
        var buffer = TranscriptBuffer()
        buffer.append(engine.process(text, at: at), at: at)
        return buffer.lines[0]
    }

    @Test func highlightsSplitOffPunctuation() {
        let words = StripWords.build(lines: [line("Then I cast fireball, an Eldridge blast.")], volatile: nil)
        #expect(words.map(\.text) == ["Then", "I", "cast", "fireball,", "an", "Eldridge", "blast."])
        #expect(words[0].runs == [StripRun("Then")])
        #expect(words[3].runs == [StripRun("fireball", .card(.spell), keys: [Fixtures.fireball]), StripRun(",")])
        #expect(words[5].runs == [StripRun("Eldridge", .card(.spell), keys: [Fixtures.eldritchBlast])])
        #expect(words[6].runs == [StripRun("blast", .card(.spell), keys: [Fixtures.eldritchBlast]), StripRun(".")])
    }

    @Test func wakePhraseAndAskedTermHaveTheirOwnStyles() {
        let words = StripWords.build(lines: [line("Rules, lawyer, look up the light spell.")], volatile: nil)
        #expect(words.map(\.runs) == [
            [StripRun("Rules,", .wake)],
            [StripRun("lawyer", .wake), StripRun(",")],
            [StripRun("look")],
            [StripRun("up")],
            [StripRun("the")],
            [StripRun("light", .asked, keys: [Fixtures.lightSpell])],
            [StripRun("spell.")],
        ])
    }

    @Test func chipMatchesUseTheChipStyle() {
        let words = StripWords.build(lines: [line("I need some light here")], volatile: nil)
        #expect(words[3].runs == [StripRun("light", .chip, keys: [Fixtures.lightSpell])])
    }

    @Test func unmatchedTextIsPlain() {
        let words = StripWords.build(lines: [line("I cast vein on the rug.")], volatile: nil)
        #expect(words.allSatisfy { $0.runs.count == 1 && $0.runs[0].style == .plain })
    }

    func inProgress(_ text: String, settled: Int = 0) -> ProcessedSegment {
        DetectionEngine(index: Fixtures.library.index).preview(text, settledTokens: settled)
    }

    @Test func volatileTextComesLastAndIsDimmed() {
        let words = StripWords.build(lines: [line("Fireball!")], volatile: inProgress("and then  the"))
        #expect(words.map(\.text) == ["Fireball!", "and", "then", "the"])
        #expect(words.dropFirst().allSatisfy { $0.runs == [StripRun($0.text, .volatile)] })
        #expect(words.dropFirst().map(\.id) == ["volatile/0", "volatile/1", "volatile/2"])
        #expect(words.map(\.isInProgress) == [false, true, true, true])
        #expect(words.map(\.source) == [StripWord.Source(lineID: 0, index: 0), nil, nil, nil])
    }

    @Test func matchedInProgressWordsAreHighlighted() {
        let words = StripWords.build(lines: [], volatile: inProgress("I cast fireball, and", settled: 4))
        #expect(words.map(\.runs) == [
            [StripRun("I", .volatile)],
            [StripRun("cast", .volatile)],
            [StripRun("fireball", .card(.spell), keys: [Fixtures.fireball]), StripRun(",", .volatile)],
            [StripRun("and", .volatile)],
        ])
    }

    @Test func idsAreUniqueEvenForLinesWithTheSameTime() {
        let words = StripWords.build(lines: [line("one two"), line("one two"), line("three", at: Fixtures.start + 1)], volatile: inProgress("four"))
        #expect(Set(words.map(\.id)).count == words.count)
    }
}
