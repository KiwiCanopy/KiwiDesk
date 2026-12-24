import KiwiDeskCore
import SwiftUI

/// Colors & glass swatch rows for the shelf and the Space Bar.
extension ColorsAndGlassRow {
    @ViewBuilder func kiwishelfRow(_ key: KiwiShelfKey) -> some View {
        let shelf = settings.kiwishelf
        switch key {
        case .fillColor:
            HexColorField(
                label: L("colors.fill_color", "Fill color"),
                // At rest among full-width rows, so on their axis.
                labelWidth: SettingsMetrics.labelColumn,
                clearable: true,
                hex: shelf.fillColor
            )
            .help(
                L(
                    "kiwishelf.color.fill.help",
                    "The KiwiShelf color: both bars, the overflow "
                        + "marks and their lists and the hover peek, "
                        + "and %1$@ and the switch plates while "
                        + "\u{201C}%2$@\u{201D} is on. How far it fades "
                        + "is \u{201C}%3$@\u{201D}. \u{201C}%4$@\u{201D} "
                        + "leaves them uncolored.",
                    JumpScope.panelName,
                    GlassCard.tintLabel,
                    L("kiwishelf.fill_fade", "Fill fade"),
                    L("color_field.no_color", "No Color")
                )
            )
        case .itemColor:
            HexColorField(
                label: L("kiwishelf.color.item", "Item"),
                hex: shelf.itemColor
            )
            .help(
                L(
                    "kiwishelf.color.item.help",
                    "Text and glyphs on both bars. A Space you are "
                        + "not on draws it dimmed."
                )
            )
        case .activeItemColor:
            HexColorField(
                label: L("kiwishelf.color.active_item", "Active item"),
                hex: shelf.activeItemColor
            )
        case .highlightColor:
            HexColorField(
                label: L("kiwishelf.color.highlight", "Highlight"),
                hex: shelf.highlightColor
            )
        case .hoverFillColor:
            HexColorField(
                label: L("kiwishelf.color.hover_fill", "Hover fill"),
                hex: shelf.hoverFillColor
            )
        case .hoverItemColor:
            HexColorField(
                label: L("kiwishelf.color.hover_item", "Hover item"),
                hex: shelf.hoverItemColor
            )
        case .groupBadgeColor:
            HexColorField(
                label: L("kiwishelf.color.group_badge", "Group badge"),
                hex: shelf.groupBadgeColor
            )
        case .groupBadgeTextColor:
            HexColorField(
                label: L("kiwishelf.color.badge_text", "Badge text"),
                hex: shelf.groupBadgeTextColor
            )
        case .handleColor:
            HexColorField(
                label: L("kiwishelf.color.handle", "Handle"),
                a11yLabel: L(
                    "kiwishelf.color.handle.a11y",
                    "Bar handle color"
                ),
                automatic: true,
                hex: shelf.handleColor
            )
            .help(
                L(
                    "kiwishelf.color.handle.help",
                    "The handle rests in this color and fills with it "
                        + "as the bar opens."
                )
            )
        case .borderColor:
            HexColorField(
                label: L("kiwishelf.color.border", "Border"),
                a11yLabel: L(
                    "kiwishelf.color.border.a11y",
                    "KiwiShelf border color"
                ),
                hex: shelf.borderColor
            )
        default:
            let _ = assertionFailure(
                "non-colour KiwiShelf key in Colors & glass: "
                    + key.rawValue
            )
            EmptyView()
        }
    }

    @ViewBuilder func spaceBarRow(_ key: SpaceBarKey) -> some View {
        let style = settings.spaceBarStyle
        switch key {
        case .spaceBarFocusedItemColor:
            HexColorField(
                label: L(
                    "space_bar.color.focused_item",
                    "Focused window"
                ),
                hex: style.focusedItemColor
            )
        case .spaceBarFocusedHighlightColor:
            HexColorField(
                label: L(
                    "space_bar.color.focused_highlight",
                    "Front app indicator"
                ),
                automatic: true,
                follows: ColorFollow(
                    hex: style.wrappedValue.focusedItemColor,
                    label: L(
                        "space_bar.color.focused_item",
                        "Focused window"
                    )
                ),
                hex: style.focusedHighlightColor
            )
            .help(focusedHighlightHelp)
        default:
            let _ = assertionFailure(
                "non-colour Space Bar key in Colors & glass: "
                    + key.rawValue
            )
            EmptyView()
        }
    }

    /// Automatic is the front app's own focused-window colour, by
    /// that row's own key (#818, #1856).
    private var focusedHighlightHelp: String {
        L(
            "space_bar.color.focused_highlight.help",
            "The outline or edge mark around the front-app segment. "
                + "Automatic uses \u{201C}%1$@\u{201D}.",
            L("space_bar.color.focused_item", "Focused window")
        )
    }
}
