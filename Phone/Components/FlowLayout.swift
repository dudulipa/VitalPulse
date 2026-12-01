import SwiftUI

/// Layout nativo em fluxo horizontal com quebra automática de linha para chips em pílula.
struct FlowLayout: Layout {
    var horizontalSpacing: CGFloat = Theme.Spacing.xs
    var verticalSpacing: CGFloat = Theme.Spacing.xs

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        let rows = computeRows(maxWidth: maxWidth, subviews: subviews)

        var totalHeight: CGFloat = 0
        var widestRow: CGFloat = 0

        for (index, row) in rows.enumerated() {
            if index > 0 {
                totalHeight += verticalSpacing
            }
            totalHeight += row.height
            widestRow = max(widestRow, row.width)
        }

        let resolvedWidth = proposal.width ?? widestRow
        return CGSize(width: resolvedWidth, height: totalHeight)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let rows = computeRows(maxWidth: bounds.width, subviews: subviews)
        var currentY = bounds.minY

        for row in rows {
            var currentX = bounds.minX
            for item in row.items {
                let subview = subviews[item.index]
                let yOffset = (row.height - item.size.height) / 2.0
                subview.place(
                    at: CGPoint(x: currentX, y: currentY + yOffset),
                    proposal: ProposedViewSize(item.size)
                )
                currentX += item.size.width + horizontalSpacing
            }
            currentY += row.height + verticalSpacing
        }
    }

    // MARK: - Row Computation

    private struct RowItem {
        let index: Int
        let size: CGSize
    }

    private struct Row {
        var items: [RowItem] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func computeRows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var currentRow = Row()
        let availableWidth = max(1, maxWidth)

        for (index, subview) in subviews.enumerated() {
            let naturalSize = subview.sizeThatFits(.unspecified)
            let constrainedSize: CGSize
            if naturalSize.width > availableWidth {
                constrainedSize = subview.sizeThatFits(
                    ProposedViewSize(width: availableWidth, height: nil)
                )
            } else {
                constrainedSize = naturalSize
            }

            let spacingNeeded = currentRow.items.isEmpty ? 0 : horizontalSpacing
            if !currentRow.items.isEmpty && (currentRow.width + spacingNeeded + constrainedSize.width > availableWidth) {
                rows.append(currentRow)
                currentRow = Row()
            }

            let stepSpacing = currentRow.items.isEmpty ? 0 : horizontalSpacing
            currentRow.items.append(RowItem(index: index, size: constrainedSize))
            currentRow.width += stepSpacing + constrainedSize.width
            currentRow.height = max(currentRow.height, constrainedSize.height)
        }

        if !currentRow.items.isEmpty {
            rows.append(currentRow)
        }

        return rows
    }
}
