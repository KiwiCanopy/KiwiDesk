import KiwiDeskCore
import SwiftUI

/// The Space Bar card's row builders, split from
/// `SpaceBarCard.swift` for the file ceiling. One builder per
/// census row; the Auto/value pairs render at the Auto key as
/// one `AutoGatedGroup` (the value key is that group's slider,
/// so it builds nothing of its own).
extension SpaceBarCard {
    @ViewBuilder func spaceBarRow(_ key: SpaceBarKey) -> some View {
        switch key {
        case .spaceBarShowFrontApp:
            VStack(alignment: .leading, spacing: 3) {
                ToggleRow(
                    label: L(
                        "space_bar.show_front_app",
                        "Show front app"
                    ),
                    isOn: style.showFrontApp,
                    help: L(
                        "space_bar.show_front_app.help",
                        "Adds a trailing segment with the focused "
                            + "window of the Space each screen "
                            + "currently shows. Icon-only on "
                            + "vertical bars."
                    )
                )
                Text(
                    L(
                        "space_bar.show_front_app.caption",
                        "Hidden while an App Bar is shown or set to "
                            + "%1$@.",
                        L("bar.visibility.auto", "Auto")
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .dimsWhenDisabled()
                .padding(.leading, 20)
            }
        case .spaceBarShowLineup:
            showLineupRow
        case .spaceBarGroupAdjacent:
            ToggleRow(
                label: L(
                    "space_bar.group_adjacent",
                    "Group adjacent same-app windows"
                ),
                isOn: style.groupAdjacentWindows,
                help: L(
                    "space_bar.group_adjacent.help",
                    "Merges neighbouring windows of the same app "
                        + "in a Space into one glyph with a count "
                        + "badge, instead of one glyph each."
                )
            )
        case .spaceBarHideEmpty:
            ToggleRow(
                label: L(
                    "space_bar.hide_empty",
                    "Hide empty Spaces"
                ),
                isOn: style.hideEmpty,
                help: L(
                    "space_bar.hide_empty.help",
                    "Spaces with no windows are hidden from the "
                        + "bar, except the Space you're currently "
                        + "on. Use a shortcut to jump to a hidden "
                        + "Space."
                )
            )
        case .spaceBarActiveIndicator:
            ChoiceStripRow(
                label: L(
                    "space_bar.active_indicator.label",
                    "Active indicator"
                ),
                selection: style.activeIndicator,
                options: AppBarOptions.activeIndicator
                    .map { ($0.1, $0.0) },
                stacks: AppBarOptions.stripsStack
            )
        case .spaceBarInactiveContent:
            ChoiceStripRow(
                label: L(
                    "space_bar.inactive_content",
                    "Windows in other Spaces"
                ),
                selection: style.inactiveContent,
                options: AppBarOptions.inactiveContent
                    .map { ($0.1, $0.0) },
                help: inactiveContentHelp,
                stacks: AppBarOptions.stripsStack
            )
        case .spaceBarItemLabel:
            ChoiceStripRow(
                label: L("space_bar.item_label", "Space label"),
                selection: style.itemLabel,
                options: AppBarOptions.itemLabel
                    .map { ($0.1, $0.0) },
                help: itemLabelHelp,
                stacks: AppBarOptions.stripsStack
            )
        case .spaceBarGlyphSpan:
            glyphSpanRow
                .searchAnchored(
                    SettingsCatalog.bars.spaceBarTuning.children
                        .glyphSpan
                )
        case .spaceBarGlyphGap:
            PtSlider(
                label: L("space_bar.glyph_gap", "Glyph gap"),
                value: style.glyphGap,
                range: BarSliderBands.glyphGap,
                help: L(
                    "space_bar.glyph_gap.help",
                    "Room between the app glyphs inside a Space; 0 "
                        + "sets them side by side."
                )
            )
            .searchAnchored(
                SettingsCatalog.bars.spaceBarTuning.children
                    .glyphGap
            )
        case .spaceBarFrontAppTitleCap:
            titleCapRow
        case .spaceBarSpringDelay:
            SecondsRow(
                label: L("space_bar.spring_delay", "Spring delay"),
                ms: style.springDelay,
                range: BarSliderBands.springDelaySeconds,
                help: L(
                    "space_bar.spring_delay.help",
                    "Drag a window onto a Space and hold this "
                        + "long for the view to spring to that "
                        + "Space, so you can drop the window into "
                        + "its layout. A quicker drop moves the "
                        + "window there without switching."
                )
            )
            .searchAnchored(
                SettingsCatalog.bars.spaceBarTuning.children
                    .springDelay
            )
        case .spaceBarReserve, .spaceBarVisibility,
            .spaceBarActiveDimFactor,
            .spaceBarStickyBadge, .spaceBarFocusedItemColor,
            .spaceBarFocusedHighlightColor:
            let _ = assertionFailure(
                "unrendered Space Bar census key: \(key.rawValue)"
            )
            EmptyView()
        }
    }
}
