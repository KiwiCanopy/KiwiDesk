import SwiftUI

/// A profile row's name, rename button and badges, in that child
/// order (#4088). The badges never shorten, so where one line is
/// too narrow they drop under the name instead of taking its room.
/// One layout, not a `ViewThatFits`: a swap of candidates would
/// close an open rename and lose its text.
struct ProfileTitleLayout: Layout {
    nonisolated static let spacing: CGFloat = 6
    nonisolated static let lineSpacing: CGFloat = 3
    /// Placing arranges again at the width measuring returned, which
    /// may come back rounded; both must break the same lines.
    nonisolated static let tolerance: CGFloat = 0.5

    /// One line's children in order, each at the size it is drawn.
    struct Line: Equatable {
        var sizes: [CGSize]

        var width: CGFloat {
            sizes.map(\.width).reduce(0, +)
                + spacing * CGFloat(max(0, sizes.count - 1))
        }
        var height: CGFloat { sizes.map(\.height).max() ?? 0 }
    }

    /// The lines the children's ideal `sizes` break into.
    nonisolated static func lines(
        _ sizes: [CGSize],
        in available: CGFloat
    ) -> [Line] {
        let limit = available + tolerance
        let whole = Line(sizes: sizes)
        guard !sizes.isEmpty, whole.width > limit else { return [whole] }
        var title = Line(sizes: Array(sizes.prefix(2)))
        if title.width > limit {
            let over = title.width - available
            title.sizes[0].width = max(0, title.sizes[0].width - over)
        }
        var lines = [title]
        for size in sizes.dropFirst(2) {
            var joined = lines[lines.count - 1]
            joined.sizes.append(size)
            if lines.count > 1, joined.width <= limit {
                lines[lines.count - 1] = joined
            } else {
                lines.append(Line(sizes: [size]))
            }
        }
        return lines
    }

    /// Each child's top left corner, centred on its line's height.
    nonisolated static func origins(_ lines: [Line]) -> [CGPoint] {
        var origins: [CGPoint] = []
        var y: CGFloat = 0
        for line in lines {
            var x: CGFloat = 0
            for size in line.sizes {
                origins.append(
                    CGPoint(x: x, y: y + (line.height - size.height) / 2)
                )
                x += size.width + spacing
            }
            y += line.height + lineSpacing
        }
        return origins
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Void
    ) -> CGSize {
        let lines = Self.lines(
            ideal(subviews),
            in: proposal.width ?? .infinity
        )
        return CGSize(
            width: lines.map(\.width).max() ?? 0,
            height: lines.map(\.height).reduce(0, +)
                + Self.lineSpacing * CGFloat(lines.count - 1)
        )
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout Void
    ) {
        let lines = Self.lines(ideal(subviews), in: bounds.width)
        let sizes = lines.flatMap(\.sizes)
        for (index, origin) in Self.origins(lines).enumerated() {
            subviews[index].place(
                at: CGPoint(
                    x: bounds.minX + origin.x,
                    y: bounds.minY + origin.y
                ),
                proposal: ProposedViewSize(sizes[index])
            )
        }
    }

    private func ideal(_ subviews: Subviews) -> [CGSize] {
        subviews.map { $0.sizeThatFits(.unspecified) }
    }
}
