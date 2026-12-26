import AppKit
import KiwiDeskCore
import SwiftUI

/// How the Spaces card's rows share a narrow page (#4152 ▸ lane 8):
/// the chips go under the name, then the layout menu shrinks to its
/// widest layout, then the name field to `nameFloor`. One decision
/// per card, so its rows never mix.
struct SpaceRowFit: Equatable {
    /// The widest row's chips, each with the gap before it.
    var chips: CGFloat
    /// The narrowest pop-up that draws every layout's name whole.
    var menu: CGFloat

    static let gap: CGFloat = 8
    /// The row's plate inset.
    static let inset: CGFloat = 8
    static let nameIdeal: CGFloat = 180
    static let nameFloor: CGFloat = 90
    static let menuIdeal: CGFloat = 150
    /// The icon picker (`SpaceRowFitTests` ▸ `partsAsCounted`).
    static let icon: CGFloat = 58
    /// Where the name starts, and the chips under it.
    static let nameInset = ReorderHandle<SpaceID>.width + icon + 2 * gap
    /// Customize, the rule and the trash, with the gaps before each
    /// and before the menu.
    static let trailing: CGFloat = 100

    /// The columns where a row plate is `width` wide; the widest ones
    /// until that is known.
    func columns(in width: CGFloat?) -> SpaceRowColumns {
        let widest = max(Self.menuIdeal, menu)
        guard let width else { return SpaceRowColumns(menu: widest) }
        let room = width - 2 * Self.inset - Self.nameInset - Self.trailing
        let below = Self.nameIdeal + widest + chips > room
        let fitted = min(widest, max(menu, room - Self.nameIdeal))
        return SpaceRowColumns(
            chipsBelow: below,
            name: min(Self.nameIdeal, max(Self.nameFloor, room - fitted)),
            menu: fitted
        )
    }
}

/// The Spaces card's shared row columns.
struct SpaceRowColumns: Equatable {
    var chipsBelow = false
    var name = SpaceRowFit.nameIdeal
    var menu = SpaceRowFit.menuIdeal
}

@MainActor
extension SpaceRowFit {
    /// What the pop-up draws beside a layout's name: its symbol,
    /// insets and arrows.
    static let menuChrome: CGFloat = 60
    /// A `BadgeChip`'s two insets.
    static let chipChrome: CGFloat = 12

    /// The fit for rows wearing `chips`, one list of labels a row,
    /// each drawn at most `cap` wide.
    init(chips: [[String]], cap: CGFloat = .infinity) {
        let font = NSFont.preferredFont(forTextStyle: .caption2)
        self.chips =
            chips.map { labels in
                labels.reduce(0) {
                    $0 + min(cap, GestureRowFit.width($1, font: font))
                        + Self.chipChrome + Self.gap
                }
            }
            .max() ?? 0
        menu =
            (LayoutMode.allCases.map { GestureRowFit.width($0.displayName) }
                .max() ?? 0) + Self.menuChrome
    }
}
