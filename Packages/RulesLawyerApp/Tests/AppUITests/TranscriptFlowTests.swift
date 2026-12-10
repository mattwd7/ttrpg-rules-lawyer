@testable import AppUI
import Testing

struct TranscriptFlowTests {
    @Test func fillsEachRowBeforeWrapping() {
        let rows = TranscriptFlow.rows(for: [40, 40, 40, 40], width: 100, spacing: 5)
        #expect(rows == [[0, 1], [2, 3]])
    }

    @Test func spacingCountsTowardTheRowWidth() {
        #expect(TranscriptFlow.rows(for: [50, 50], width: 100, spacing: 5) == [[0], [1]])
        #expect(TranscriptFlow.rows(for: [50, 50], width: 105, spacing: 5) == [[0, 1]])
    }

    @Test func anItemWiderThanTheRowGetsARowToItself() {
        let rows = TranscriptFlow.rows(for: [30, 300, 30], width: 100, spacing: 5)
        #expect(rows == [[0], [1], [2]])
    }

    @Test func noItemsMeansNoRows() {
        #expect(TranscriptFlow.rows(for: [], width: 100, spacing: 5).isEmpty)
    }
}
