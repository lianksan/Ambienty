import SwiftUI

struct WrappingHStack: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8
    var alignment: HorizontalAlignment = .center

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? UIScreen.main.bounds.width
        var width: CGFloat = 0
        var height: CGFloat = 0
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            if rowWidth + size.width > maxWidth && rowWidth > 0 {
                width = max(width, rowWidth - spacing)
                height += rowHeight + lineSpacing
                rowWidth = 0
                rowHeight = 0
            }

            rowWidth += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        if rowWidth > 0 {
            width = max(width, rowWidth - spacing)
            height += rowHeight
        }

        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        var rowSubviews: [LayoutSubview] = []
        var rowWidth: CGFloat = 0

        func placeRow(addSpacing: Bool) {
            let startX: CGFloat
            switch alignment {
            case .center:
                startX = bounds.minX + max((bounds.width - rowWidth + spacing) / 2, 0)
            case .trailing:
                startX = bounds.maxX - rowWidth
            default:
                startX = bounds.minX
            }

            var currentX = startX
            for subview in rowSubviews {
                let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subview.place(at: CGPoint(x: currentX, y: y), proposal: ProposedViewSize(size))
                currentX += size.width + spacing
            }
            y += rowHeight
            if addSpacing {
                y += lineSpacing
            }
            rowSubviews.removeAll()
            rowWidth = 0
            rowHeight = 0
            x = bounds.minX
        }

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x + size.width > bounds.maxX && !rowSubviews.isEmpty {
                rowWidth = max(rowWidth - spacing, 0)
                placeRow(addSpacing: true)
            }
            rowSubviews.append(subview)
            x += size.width + spacing
            rowWidth += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        if !rowSubviews.isEmpty {
            rowWidth = max(rowWidth - spacing, 0)
            placeRow(addSpacing: false)
        }
    }
}
