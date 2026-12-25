import KiwiDeskCore
import SwiftUI

/// The edited layer's key sequences (#1871 ▸ Settings), an open
/// card on Personal, which draws its offers open
/// (`docs/design-decisions.md` ▸ One page, three parts): each
/// sequence one row, its keys opening under it, one row at a time
/// (#4152 ▸ lane 5c).
struct KeySequencesCard: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let expander: ShortcutsFamilyRows
    /// Asks the page to keep a row's line in place as it opens.
    let onScroll: (ShortcutRowScroll) -> Void
    @State private var fresh: UUID?
    @State private var wideCount = true
    @FocusState private var focus: SequenceFocus?
    @Environment(\.shortcutsFilter) private var filter

    private var sequences: [KeyBinding] { bindings.filter(\.isSequence) }

    static var addLabel: String {
        L("shortcuts.sequence.add", "Add Sequence")
    }

    var body: some View {
        let catalog = SequenceActionCatalog(expander: expander)
        return SettingsSection(
            SettingsCatalog.shortcuts.keySequencesCard,
            help: Self.help
        ) {
            VStack(alignment: .leading, spacing: 12) {
                rows(catalog)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Once for the card, so every row drops the word together.
            .onGeometryChange(for: Bool.self) {
                $0.size.width >= SettingsMetrics.wideRowMinWidth
            } action: {
                wideCount = $0
            }
        }
    }

    @ViewBuilder private func rows(
        _ catalog: SequenceActionCatalog
    ) -> some View {
        if sequences.isEmpty {
            Text(Self.empty)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            sequenceRows(catalog)
        }
        if filter.shows(ShortcutsFilterEntry.addSequence) {
            Button(action: add) {
                Label(Self.addLabel, systemImage: "plus")
            }
            .settingsActionButton()
        }
    }

    /// A rule between two sequences, none above Add Sequence
    /// (#3425).
    private func sequenceRows(
        _ catalog: SequenceActionCatalog
    ) -> some View {
        let shown = sequences.filter { filter.shows($0.id.uuidString) }
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(shown.enumerated()), id: \.element.id) {
                index,
                sequence in
                if index > 0 {
                    SettingsTheme.hairlineSubtle
                        .frame(height: 1)
                        .padding(.vertical, 10)
                        .accessibilityHidden(true)
                }
                SequenceNodeRow(
                    model: model,
                    editing: SequenceEditing(
                        bindings: $bindings,
                        rootID: sequence.id
                    ),
                    node: sequence,
                    path: [sequence.combo],
                    tree: SequenceTreeContext(
                        catalog: catalog,
                        fresh: $fresh,
                        focus: $focus,
                        wideCount: wideCount,
                        onScroll: onScroll
                    )
                )
            }
        }
    }

    static var empty: String {
        L(
            "shortcuts.sequence.card_empty",
            "No key sequence has been set up yet. Add one and its "
                + "first chord opens a panel of the keys that come next."
        )
    }

    /// The concept, in the title's `?` (#3162 ▸ second amendment).
    static var help: String {
        L(
            "shortcuts.sequence.caption",
            "Also known as a leader key. Press the first chord (the "
                + "leader) and a panel lists the next keys. A key can "
                + "open more keys; the last key runs its action. esc "
                + "cancels, ⌫ goes back one step."
        )
    }

    private func add() {
        let leader = KeyBinding.sequence(combo: "")
        bindings.append(leader)
        fresh = leader.id
        let closes = model.nav.openRow != nil
        model.openSequence(leader.id)
        // A tall row closing above may take the new one out of sight.
        if closes {
            onScroll(
                ShortcutRowScroll(
                    line: ShortcutRowLine.target(leader.id),
                    anchor: .center
                )
            )
        }
    }
}
