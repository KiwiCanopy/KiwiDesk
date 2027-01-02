import KiwiDeskCore
import SwiftUI

/// The Track families in the Move windows group: behind their
/// own offer, opened on arrival once the layout is in play
/// (#1440) — the #1125 door shape, one mount.
///
/// The rows mean nothing outside the Track layout, and the seed
/// binds none of them; the door keeps them reachable (grey
/// don't hide) while a user without tracks meets one title
/// rather than four rows.
struct TrackShortcutsOffer: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let keys: [SettingKey]
    let drawer: SettingsDrawer<SettingsNoChildren>
    let expander: ShortcutsFamilyRows
    @State private var expanded = false

    /// Whether the layout is in play, asked of the resolver
    /// rather than re-derived (`ShortcutsGates`). It seeds the
    /// drawer OPEN and never swaps the container (#1125): a
    /// recorder focused inside it must survive the first recorded
    /// combo.
    var bound: Bool {
        ShortcutsGates(config: model.config).trackInUse
    }

    /// No `hasRows` arm, unlike the macOS Desktops section: these
    /// rows are static, so there is always something to draw.
    var body: some View {
        SettingsDisclosure(
            drawer,
            isExpanded: $expanded,
            scrollHoisted: true
        ) {
            families
        } accessory: {
            HelpButton(
                explanation: helpText,
                subject: drawer.control.text
            )
        }
        // Open on arrival once in play — never forced shut.
        .filteredDrawer(
            drawer.control.id,
            isExpanded: $expanded,
            atRest: bound
        )
    }

    /// What previous and next mean in a track — the one fact the
    /// rows cannot carry (`docs/design-decisions.md` ▸ Two
    /// vocabularies, one split). Interpolates the Layout
    /// Defaults label rather than quoting it (#818).
    var helpText: String {
        L(
            "shortcuts.columns.help",
            "In a %1$@ Space, windows can share a column, or "
                + "a row where the layout scrolls up and down. "
                + "Previous is the one to the left or above, next "
                + "the one to the right or below. Moving a window out "
                + "of a shared column or row gives it its own; move "
                + "it again to join the next. Swapping trades whole "
                + "columns or rows. Tune the layout in **%2$@**.",
            L("layout.scrolling.name", "Scrolling"),
            SettingsDestination.layoutDefaults.title
        )
    }

    @ViewBuilder private var families: some View {
        ForEach(keys, id: \.id) { key in
            KeybindingFamilyRows(
                model: model,
                bindings: $bindings,
                key: key,
                expander: expander,
                // The drawer's own title separates these from
                // their siblings; a family heading would echo it.
                showsHeading: false
            )
        }
    }
}
