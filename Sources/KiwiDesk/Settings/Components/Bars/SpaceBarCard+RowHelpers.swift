import KiwiDeskCore
import SwiftUI

/// The Space Bar card's multi-line row builders, split from
/// `SpaceBarCard+Rows.swift` for the file ceiling. Internal
/// (not private) only because the `row(for:)` switch lives in
/// the sibling extension file.
extension SpaceBarCard {
    /// Front-app segment title length (#171, #818, #901, #937,
    /// renamed by #1517). Greys on the toggle alone: vertical
    /// bars announce the name via AX even when not drawn.
    @ViewBuilder var titleCapRow: some View {
        let off = !style.wrappedValue.showFrontApp
        StepperRow(
            label: L(
                "space_bar.front_app_title_cap",
                "Front app title length"
            ),
            value: style.frontAppTitleCap,
            in: AppBarStyle.titleCapRange,
            help: L(
                "space_bar.front_app_title_cap.help",
                "How many characters of the focused window's "
                    + "title the front-app segment shows before it "
                    + "is shortened."
            )
        )
        .modifier(
            GreyOut(
                active: off,
                help: L(
                    "space_bar.title_cap.front_app_only",
                    "Only \u{201C}%1$@\u{201D} draws a title.",
                    L(
                        "space_bar.show_front_app",
                        "Show front app"
                    )
                )
            )
        )
        .searchAnchored(
            SettingsCatalog.bars.spaceBarTuning.children
                .frontAppTitleCap
        )
        if off {
            NeedsCaption(
                text: NeedsCaption.on(
                    L("space_bar.show_front_app", "Show front app")
                )
            )
        }
    }

    /// The lineup cell's switch (#4230), greyed while there is no
    /// lineup to show: neither this draft's nor a live one, which
    /// `init.lua` or New Lineup may have made.
    @ViewBuilder var showLineupRow: some View {
        let none =
            model.config.lineups.isEmpty
            && model.core.lineups.effective.isEmpty
        ToggleRow(
            label: L("space_bar.show_lineup", "Show current lineup"),
            isOn: style.showLineup,
            help: L(
                "space_bar.show_lineup.help",
                "Adds a cell beside the Spaces with the lineup your "
                    + "screens show. Click it to switch to another "
                    + "lineup."
            )
        )
        .modifier(GreyOut(active: none))
        if none {
            CrossReferenceRow(
                prose: Self.lineupProse,
                linkTitle: SettingsDestination.spaces.title,
                destination: .spaces,
                row: SettingsCatalog.spaces.lineupsCard
            )
            .font(.caption)
        }
    }

    /// The lineup row's wait, its link at the slot.
    static var lineupProse: String {
        L(
            "space_bar.show_lineup.needs",
            "Needs a lineup from %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    /// The Windows in other Spaces `?` (#1683): each segment's own label
    /// interpolated, so the prose cannot drift from it (#818).
    var inactiveContentHelp: String {
        L(
            "space_bar.inactive_content.help",
            "What the Spaces not on screen show. %1$@ — their app "
                + "glyphs. %2$@ — just each Space's number, name or "
                + "icon, with how many windows it holds on its "
                + "corner. Either way an empty Space draws dimmer, "
                + "except a color emoji icon, which cannot dim.",
            L("space_bar.inactive_content.apps", "Apps"),
            L("space_bar.inactive_content.count", "Window count")
        )
    }

    /// The Space label `?` (#1535), its segments interpolated
    /// like the Windows in other Spaces one above.
    var itemLabelHelp: String {
        L(
            "space_bar.item_label.help",
            "What names each Space on the bar. %1$@ — its icon, "
                + "else its name, shortened to fit. %2$@ — the "
                + "symbol of the layout it uses now.",
            L("space_bar.item_label.identifier", "Name or icon"),
            L("space_bar.item_label.layout", "Layout")
        )
    }

    /// Glyphs per Space stepper (#94).
    @ViewBuilder var glyphSpanRow: some View {
        StepperRow(
            label: L("space_bar.glyph_span", "Glyphs per Space"),
            value: style.glyphSpan,
            in: SpaceBarStyle.glyphSpanRange,
            help: L(
                "space_bar.glyph_span.help",
                "How many app glyphs a Space shows around its "
                    + "focused app; the rest sit behind a +n on "
                    + "either side, and at either end of the row "
                    + "one more glyph fits. With grouping on, "
                    + "adjacent windows of the same app count as "
                    + "one glyph."
            )
        )
    }
}
