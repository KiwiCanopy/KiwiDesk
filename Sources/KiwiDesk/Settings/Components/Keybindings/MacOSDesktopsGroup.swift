import KiwiDeskCore
import SwiftUI

/// The macOS Desktops section (#2655): every Desktop verb in one
/// place, after Move windows. The switch cue leads; Go to Desktop,
/// seeded on every install, sits at rest; the moves that have a key
/// stand in the section's drawer, open on arrival (#4233).
///
/// The section is removed, never greyed, where the families
/// expand to nothing — no way to switch, no reachable Desktop —
/// and the cue and the moves where only the bridge would serve
/// them (#3931). Search asks the same of its names
/// (`SettingsSearchIndex.offers`).
struct MacOSDesktopsGroup: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let expander: ShortcutsFamilyRows
    @State private var movesExpanded = false
    @Environment(\.shortcutsFilter) private var filter

    /// Whether the section draws at all: a card over no rows is
    /// worse than none. The jump bar asks the same question.
    static func hasRows(_ expander: ShortcutsFamilyRows) -> Bool {
        hasRows(
            ShortcutsRowOrder.macosDesktopsAtRest
                + ShortcutsRowOrder.macosDesktopsMore,
            expander
        )
    }

    /// Whether the drawer draws: a door opening on nothing is
    /// worse than no door.
    static func movesHaveRows(_ expander: ShortcutsFamilyRows) -> Bool {
        hasRows(ShortcutsRowOrder.macosDesktopsMore, expander)
    }

    /// Whether the switch cue's row draws, here and to the filter.
    static func drawsCue(
        _ model: SettingsModel,
        _ expander: ShortcutsFamilyRows
    ) -> Bool {
        model.canDriveDesktops && hasRows(expander)
    }

    private static func hasRows(
        _ keys: [SettingKey],
        _ expander: ShortcutsFamilyRows
    ) -> Bool {
        keys.contains { !expander.renderedRows(for: $0).isEmpty }
    }

    @ViewBuilder var body: some View {
        if Self.hasRows(expander) {
            SettingsSection(
                SettingsCatalog.shortcuts.desktopsSection,
                help: helpText
            ) {
                // `ShortcutsRowOrder.macosDesktopsList`, drawn by
                // its own view.
                if Self.drawsCue(model, expander),
                    filter.shows(.shortcuts(.desktopCue))
                {
                    DesktopCueRow(model: model)
                }
                ForEach(ShortcutsRowOrder.macosDesktopsAtRest, id: \.id) {
                    family($0)
                }
                if Self.movesHaveRows(expander),
                    filter.shows(anyOf: ShortcutsRowOrder.macosDesktopsMore)
                {
                    moves
                }
            }
        }
    }

    private var moves: some View {
        SettingsDisclosure(
            SettingsCatalog.shortcuts.desktopMoves,
            isExpanded: $movesExpanded,
            scrollHoisted: true
        ) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(ShortcutsRowOrder.macosDesktopsMore, id: \.id) {
                    family($0)
                }
            }
            .padding(.top, 8)
        }
        // Open on arrival — never forced shut, so a collapse the
        // user chose survives the visit.
        .filteredDrawer(
            SettingsCatalog.shortcuts.desktopMoves.control.id,
            isExpanded: $movesExpanded,
            atRest: true
        )
    }

    /// The one explanation of a Desktop against a Space (#1114,
    /// #818), on the section header.
    var helpText: String {
        L(
            "shortcuts.desktops.help",
            "Desktops are macOS's own Spaces, not KiwiDesk's. KiwiDesk "
                + "arranges windows inside its own Spaces, so most people "
                + "never need these: switching a Desktop moves your whole "
                + "environment, not a window, and each Desktop keeps its own "
                + "Spaces. If you do work across Desktops, bind a profile per "
                + "Desktop in **%1$@**.",
            L("desktops.title", "Profiles per macOS Desktop")
        )
    }

    private func family(_ key: SettingKey) -> some View {
        KeybindingFamilyRows(
            model: model,
            bindings: $bindings,
            key: key,
            expander: expander,
            // The section's and the drawer's titles name these
            // rows, so a family heading would only echo them.
            showsHeading: false
        )
    }
}
