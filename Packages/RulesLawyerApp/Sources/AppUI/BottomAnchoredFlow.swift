import SwiftUI

/// Wraps its subviews into rows like text and pins the last row to the bottom.
/// It is always `maxLines` rows tall; earlier rows sit above the top edge, where the strip clips them.
struct BottomAnchoredFlow: Layout {
    var maxLines: Int
    var lineHeight: CGFloat
    var spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 600, height: CGFloat(maxLines) * lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = Self.rows(for: subviews.map { $0.sizeThatFits(.unspecified).width }, width: bounds.width, spacing: spacing)
        for (rowFromBottom, row) in rows.reversed().enumerated() {
            let y = bounds.maxY - CGFloat(rowFromBottom + 1) * lineHeight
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
