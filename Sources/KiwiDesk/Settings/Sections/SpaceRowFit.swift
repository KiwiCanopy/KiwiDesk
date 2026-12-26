import AppKit
import KiwiDeskCore
import SwiftUI

/// How the Spaces card's rows share a narrow page (#4152 ▸ lane 8):
/// the chips go under the name, then the layout menu shrinks to its
/// widest layout, then the icon picker turns compact, then the name
/// field shrinks to `nameFloor`. One decision per card, so its rows
/// never mix.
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
    static let icon: CGFloat = 63
    static let compactSaves = icon - IconPicker.compactSide
    /// Customize, the rule and the trash, with the gaps before each
    /// and before the menu.
    static let trailing: CGFloat = 100

    /// The columns where a row plate is `width` wide; the widest ones
    /// until that is known.
    func columns(in width: CGFloat?) -> SpaceRowColumns {
        let widest = max(Self.menuIdeal, menu)
        guard let width else { return SpaceRowColumns(menu: widest) }
        let room =
            width - 2 * Self.inset - SpaceRowColumns().nameInset
            - Self.trailing
        let below = Self.nameIdeal + widest + chips > room
        let fitted = min(widest, max(menu, room - Self.nameIdeal))
        let compact = room < Self.nameIdeal + menu
        let left = room - fitted + (compact ? Self.compactSaves : 0)
        return SpaceRowColumns(
            chipsBelow: below,
            compactIcon: compact,
            name: min(Self.nameIdeal, max(Self.nameFloor, left)),
            menu: fitted
        )
    }
}

/// The Spaces card's shared row columns.
struct SpaceRowColumns: Equatable {
    var chipsBelow = false
    var compactIcon = false
    var name = SpaceRowFit.nameIdeal
    var menu = SpaceRowFit.menuIdeal

    /// Where the name starts, and the chips under it.
    var nameInset: CGFloat {
        ReorderHandle<SpaceID>.width + SpaceRowFit.icon
            - (compactIcon ? SpaceRowFit.compactSaves : 0)
            + 2 * SpaceRowFit.gap
    }
}

@MainActor
extension SpaceRowFit {
    /// What the pop-up draws beside a layout's name: its symbol,
    /// insets and arrows.
    static let menuChrome: CGFloat = 78
    /// A `BadgeChip`'s two insets.
    static let chipChrome: CGFloat = 12

    /// The fit for rows wearing `chips`, one list of labels a row.
    init(chips: [[String]]) {
        let font = NSFont.preferredFont(forTextStyle: .caption2)
        self.chips =
            chips.map { labels in
                labels.reduce(0) {
                    $0 + GestureRowFit.width($1, font: font)
                        + Self.chipChrome + Self.gap
                }
            }
            .max() ?? 0
        menu =
            (LayoutMode.allCases.map { GestureRowFit.width($0.displayName) }
                .max() ?? 0) + Self.menuChrome
    }
}
