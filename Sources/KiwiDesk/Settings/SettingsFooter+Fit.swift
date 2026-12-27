import AppKit
import SwiftUI

/// How the save pill gives way in a narrow column (#4152 ▸ lane 8e,
/// `ui-designer`): one line, then the count over the buttons, then the
/// profile's name cut in its middle. The buttons never give way.
@MainActor
enum SavePillFit {
    /// Air between the pill and its column's edges.
    static let air: CGFloat = 12
    static let leading: CGFloat = 18
    static let trailing: CGFloat = 10
    static let chevron: CGFloat = 9
    static let chevronGap: CGFloat = 5
    /// The pill as drawn on two lines, which every page ends with room
    /// for (`SavePillFitTests` ▸ `twoLines`).
    static let twoLineHeight: CGFloat = 73

    /// What the pill's own lines may take in a column `column` wide.
    static func room(column: CGFloat) -> CGFloat {
        column - 2 * air - leading - trailing
    }

    /// The count line's own font, `.callout`.
    static var font: NSFont { .preferredFont(forTextStyle: .callout) }

    /// The width `name` may take in the sentence `line` builds round
    /// it, in a column `column` wide.
    static func nameRoom(
        column: CGFloat,
        line: (String) -> String
    ) -> CGFloat {
        room(column: column) - chevronGap - chevronRoom - width(line(""))
    }

    /// `name` whole where its sentence fits the pill's own line, else
    /// cut in its middle, before the sentence takes it: a cut at the
    /// sentence's end loses the count in some languages.
    static func name(
        _ name: String,
        column: CGFloat?,
        line: (String) -> String
    ) -> String {
        guard let column else { return name }
        let room = nameRoom(column: column, line: line)
        return MenuTitleFit.middle(
            name,
            width: max(room, SettingsHeaderBar.nameFloor),
            font: font
        )
    }

    /// The chevron as drawn, a little wider than its point size.
    private static let chevronRoom: CGFloat = 12

    private static func width(_ text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width
    }
}

/// Lays the pill's three parts out: the count, the bar and the buttons
/// on one line where they fit, else the count over the buttons without
/// the bar. One set of views at every width, never `ViewThatFits`: a
/// rung rebuilt under a resize would close the count's open popover.
struct SavePillLayout: Layout {
    static let spacing: CGFloat = 12
    static let lineGap: CGFloat = 8
    /// The bar as drawn between the count and the buttons.
    static let bar = CGSize(width: 1, height: 12)

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let (count, buttons) = ideals(subviews)
        if stands(count, buttons, in: proposal.width) {
            return CGSize(
                width: max(count.width, buttons.width),
                height: count.height + Self.lineGap + buttons.height
            )
        }
        return CGSize(
            width: Self.line(count.width, buttons.width),
            height: max(count.height, buttons.height)
        )
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let (count, buttons) = ideals(subviews)
        // The bounds are the size answered above, whatever is proposed
        // here: two lines are always narrower than the one.
        let stood = stands(count, buttons, in: bounds.width + 0.5)
        subviews[0].place(
            at: CGPoint(x: bounds.minX, y: stood ? bounds.minY : bounds.midY),
            anchor: stood ? .topLeading : .leading,
            proposal: .unspecified
        )
        subviews[1].place(
            at: CGPoint(
                x: bounds.minX + count.width + Self.spacing,
                y: bounds.midY
            ),
            anchor: .leading,
            proposal: stood ? .zero : ProposedViewSize(Self.bar)
        )
        subviews[2].place(
            at: CGPoint(
                x: bounds.maxX,
                y: stood ? bounds.maxY : bounds.midY
            ),
            anchor: stood ? .bottomTrailing : .trailing,
            proposal: .unspecified
        )
    }

    /// The one line's width.
    static func line(_ count: CGFloat, _ buttons: CGFloat) -> CGFloat {
        count + buttons + bar.width + 2 * spacing
    }

    private func stands(
        _ count: CGSize,
        _ buttons: CGSize,
        in width: CGFloat?
    ) -> Bool {
        guard let width else { return false }
        return Self.line(count.width, buttons.width) > width
    }

    private func ideals(_ subviews: Subviews) -> (CGSize, CGSize) {
        (
            subviews[0].sizeThatFits(.unspecified),
            subviews[2].sizeThatFits(.unspecified)
        )
    }
}
