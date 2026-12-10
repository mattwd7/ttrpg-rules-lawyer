import SwiftUI

/// Wraps its subviews into rows like text, top to bottom, each row `lineHeight` tall.
/// The strip puts it in a scroll view, so every kept line can be scrolled back to.
struct TranscriptFlow: Layout {
    var lineHeight: CGFloat
    var spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 600
        let rows = Self.rows(for: subviews.map { $0.sizeThatFits(.unspecified).width }, width: width, spacing: spacing)
        return CGSize(width: width, height: CGFloat(rows.count) * lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = Self.rows(for: subviews.map { $0.sizeThatFits(.unspecified).width }, width: bounds.width, spacing: spacing)
        for (rowIndex, row) in rows.enumerated() {
            let y = bounds.minY + CGFloat(rowIndex) * lineHeight
            var x = bounds.minX
            for index in row {
                let width = min(subviews[index].sizeThatFits(.unspecified).width, bounds.width)
                subviews[index].place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(width: width, height: lineHeight))
                x += width + spacing
            }
        }
    }

    /// Greedy line breaking: each row holds as many items as fit. An item wider than a row gets a row to itself.
    static func rows(for widths: [CGFloat], width: CGFloat, spacing: CGFloat) -> [[Int]] {
        var rows: [[Int]] = []
        var current: [Int] = []
        var used: CGFloat = 0
        for (index, itemWidth) in widths.enumerated() {
            let needed = current.isEmpty ? itemWidth : used + spacing + itemWidth
            if !current.isEmpty, needed > width {
                rows.append(current)
                current = [index]
                used = itemWidth
            } else {
                current.append(index)
                used = needed
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }
}
