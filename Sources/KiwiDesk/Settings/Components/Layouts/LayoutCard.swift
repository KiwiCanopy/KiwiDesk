import KiwiDeskCore
import SwiftUI

/// Layout parameters settings card (#678 Phase 3).
struct LayoutCard: View {
    @ObservedObject var model: SettingsModel
    let mode: LayoutMode

    var gates: LayoutDefaultsGates {
        LayoutDefaultsGates(settings: model.config.settings)
    }

    var body: some View {
        SettingsSection(
            SettingsCatalog.layoutMode(mode),
            caption: LayoutCardText.blurb(mode),
            landsOnItem: true
        ) {
            LayoutPreviewPanel(model: model, mode: mode)
            rows(LayoutDefaultsRowOrder.rows(for: mode))
            appBarCrossReference
            ownValuesCrossReference
        }
    }

    /// Cross-reference link to Bars settings for hosting layouts
    /// (`SidebarCrossReferenceTests`).
    @ViewBuilder private var appBarCrossReference: some View {
        if let host = model.config.settings.appBarHost(for: mode) {
            Self.appBarLink(
                mode,
                on: host.appBar.visibility.showsUnprompted
            )
        }
    }

    /// The layout's App Bar state, linking to that layout's own Show
    /// row: the KiwiShelf card's Show is every bar's (#4388).
    static func appBarLink(
        _ mode: LayoutMode,
        on: Bool
    ) -> CrossReferenceRow? {
        guard let appBarProse = LayoutCardText.appBarState(mode, on: on)
        else { return nil }
        return CrossReferenceRow(
            prose: appBarProse,
            // Both segments are their own labels (#818).
            linkTitle: L(
                "scroll_grid.app_bar_xref_link",
                "%1$@ ▸ %2$@",
                SettingsDestination.bars.title,
                SettingsCatalog.bars.kiwishelfEach.text
            ),
            destination: .bars,
            row: LayoutCardText.appBarShowRow(mode)
        )
    }

    /// Points at the Spaces a change here does not reach.
    @ViewBuilder private var ownValuesCrossReference: some View {
        let own = LayoutUsage.overriding(mode, in: model.config).count
        if own > 0 {
            CrossReferenceRow(
                prose: LayoutCardText.ownValues(own),
                linkTitle: SettingsDestination.spaces.title,
                destination: .spaces
            )
            .font(.caption)
        }
    }

    private func rows(_ keys: [SettingKey]) -> some View {
        ForEach(SettingWells.groups(keys), id: \.head.id) { group in
            row(for: group.head)
                .modifier(
                    GreyOut(
                        active: gates.inertReason(for: group.head) != nil,
                        help: help(for: group.head)
                    )
                )
            if let first = group.well.first {
                // Greyed by the dependent row's own gate: a Space
                // with values of its own keeps it live.
                DependentWell(
                    greyed: gates.inertReason(for: first) != nil,
                    help: help(for: first)
                ) {
                    ForEach(group.well, id: \.id) { row(for: $0) }
                }
            }
        }
    }

    private func help(for key: SettingKey) -> String {
        gates.inertReason(for: key)
            .map(LayoutDefaultsGateHelp.sentence) ?? ""
    }

    @ViewBuilder func row(for key: SettingKey) -> some View {
        switch key {
        case .layout(let k):
            layoutRow(k)
        case .colours(.animationsOnScrolling):
            animateFocusShiftsRow
        default:
            let _ = assertionFailure(
                "unrendered Layout Defaults key: \(key.id)"
            )
            EmptyView()
        }
    }
}

/// Header blurb and cross-reference text per layout mode.
@MainActor
enum LayoutCardText {
    static func blurb(_ mode: LayoutMode) -> String? {
        switch mode {
        case .bsp:
            return L(
                "layout.bsp.blurb",
                "Every new window splits the one it lands on, so "
                    + "the screen fills without ever overlapping."
            )
        case .stack:
            return L(
                "layout.stack.blurb",
                "One or more master windows beside a stack of "
                    + "the rest, which scrolls once it fills."
            )
        case .scrolling:
            return L(
                "layout.scrolling.blurb",
                "Columns or rows of one size in an endless strip, "
                    + "each with one window or several; the screen "
                    + "pans to the focused one."
            )
        case .grid:
            return L(
                "layout.grid.blurb",
                "Equal cells. A dynamic grid rebalances as "
                    + "windows come and go; a rigid one keeps its "
                    + "shape."
            )
        case .monocle:
            return L(
                "layout.monocle.blurb",
                "Every window fills the screen, one at a time, "
                    + "and focus cycles through them."
            )
        case .track:
            return L(
                "layout.track.blurb",
                "A more advanced layout: several windows can "
                    + "share one track, with a track limit and "
                    + "per-track resize."
            )
        case .floating:
            return nil
        }
    }

    /// How many Spaces on this layout hold values of their own, and
    /// where they are (`CrossReferenceRowSlotTests`).
    static func ownValues(_ count: Int) -> String {
        count == 1
            ? L(
                "layout_defaults.own_values.one",
                "1 Space has its own values for this layout. Change "
                    + "them in %1$@.",
                CrossReferenceRow.linkSlot
            )
            : L(
                "layout_defaults.own_values.many",
                "%1$d Spaces have their own values for this layout. "
                    + "Change them in %2$@.",
                count,
                CrossReferenceRow.linkSlot
            )
    }

    /// The Show row of `mode`'s App Bar, nil where it hosts none.
    static func appBarShowRow(_ mode: LayoutMode) -> SettingsControl? {
        switch mode {
        case .monocle: SettingsCatalog.bars.monocleShowIn
        case .scrolling: SettingsCatalog.bars.scrollingShowIn
        case .bsp, .stack, .grid, .track, .floating: nil
        }
    }

    /// App Bar cross-reference prose (`CrossReferenceRowSlotTests`).
    /// One key per resulting sentence: the state word must agree
    /// with "App Bar", which a shared `common.on` cannot (#1287,
    /// `AppBarXrefSentenceTests`).
    static func appBarState(
        _ mode: LayoutMode,
        on: Bool
    ) -> String? {
        switch (mode, on) {
        case (.monocle, true):
            return L(
                "monocle.app_bar_xref_on",
                "The monocle App Bar (currently on) is "
                    + "configured in %1$@.",
                CrossReferenceRow.linkSlot
            )
        case (.monocle, false):
            return L(
                "monocle.app_bar_xref_hidden",
                "The monocle App Bar is hidden, so nothing lists "
                    + "the windows behind the focused one until its "
                    + "shortcut shows it. Change it in %1$@.",
                CrossReferenceRow.linkSlot
            )
        case (.scrolling, true):
            return L(
                "scroll_grid.app_bar_xref_on",
                "The scrolling App Bar (currently on) is "
                    + "configured in %1$@.",
                CrossReferenceRow.linkSlot
            )
        case (.scrolling, false):
            return L(
                "scroll_grid.app_bar_xref_hidden",
                "The scrolling App Bar (currently hidden) is "
                    + "configured in %1$@.",
                CrossReferenceRow.linkSlot
            )
        case (.bsp, _), (.stack, _), (.grid, _), (.track, _),
            (.floating, _):
            // Non-hosting layouts return nil (`CrossReferenceRowSlotTests`).
            return nil
        }
    }
}
