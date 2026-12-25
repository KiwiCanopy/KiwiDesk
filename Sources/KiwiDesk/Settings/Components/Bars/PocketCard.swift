import KiwiDeskCore
import SwiftUI

/// The Pocket's own card (#4152 ▸ lane 6): what holds on every
/// screen. Its edge can differ per screen, so Each bar and Pocket
/// sets that and the slider's caption links there.
struct PocketCard: View {
    @ObservedObject var model: SettingsModel

    private var shelf: Binding<KiwiShelf> {
        $model.config.settings.kiwishelf
    }

    var body: some View {
        SettingsSection(
            SettingsCatalog.bars.barsPocketCard,
            caption: L(
                "bars.pocket.caption",
                "Keeps windows you set aside. These settings apply "
                    + "on every screen."
            )
        ) {
            ForEach(BarsRowOrder.pocket, id: \.id) { row(for: $0) }
            Divider()
            VStack(alignment: .leading, spacing: 4) {
                colorReference
                keysReference
            }
        }
    }

    @ViewBuilder private func row(for key: SettingKey) -> some View {
        switch key {
        case .kiwishelf(.pocketVisibility):
            ShelfShowRow(model: model, key: key)
        case .kiwishelf(.pocketDragReveal):
            ToggleRow(
                label: SettingsCatalog.bars.pocketDragReveal.text,
                isOn: shelf.pocketDragReveal,
                help: L(
                    "kiwishelf.show.pocket_drag.help",
                    "Off, a drag leaves the Pocket hidden. Its keys "
                        + "and list still reach it."
                )
            )
            .searchAnchored(SettingsCatalog.bars.pocketDragReveal)
        case .kiwishelf(.pocketPosition):
            VStack(alignment: .leading, spacing: 4) {
                positionRow
                edgeReference
                if noteShown {
                    BarNote(text: Self.positionNote)
                }
            }
        default:
            let _ = assertionFailure("unrendered Pocket key: \(key.id)")
            EmptyView()
        }
    }

    /// The rule a bar's edge sets: shown under the row while the
    /// Pocket shares one, and in the `?` otherwise (#3376).
    static var positionNote: String {
        L(
            "kiwishelf.pocket_position.help",
            "On a bar's edge, the Pocket takes the bar's nearer end."
        )
    }

    private var noteShown: Bool {
        model.config.settings.pocketSharesABarEdge
    }

    private var positionRow: some View {
        let label = L(
            "kiwishelf.pocket_position.label",
            "Position along the edge"
        )
        let edge = shelf.wrappedValue.pocketEdge
        let readout = SettingsValueReadout.percent(
            Double(shelf.wrappedValue.pocketPosition) / 100
        )
        return SettingsRowShape {
            SettingsRowLabel(
                label: label,
                help: noteShown ? nil : Self.positionNote
            )
        } control: {
            HStack(spacing: 6) {
                SettingsSlider(
                    value: Binding(
                        get: { Double(shelf.wrappedValue.pocketPosition) },
                        set: {
                            shelf.wrappedValue.pocketPosition =
                                KiwiShelf.clampPocketPosition(CGFloat($0))
                        }
                    ),
                    range: 0...100,
                    step: 1,
                    label: label,
                    spokenValue: PocketGroup.spokenPosition(
                        readout,
                        edge: edge
                    ),
                    ends: PocketGroup.ends(edge)
                )
                // A fixed column, or the track moves under the knob.
                Text(readout)
                    .settingsReadout()
                    .frame(
                        width: SettingsMetrics.readoutColumn,
                        alignment: .trailing
                    )
                    .foregroundStyle(.secondary)
                    .font(.body.monospacedDigit())
            }
        }
        .searchAnchored(SettingsCatalog.bars.kiwishelfPocketPosition)
    }

    /// Which edge the slider runs along, and where that is set.
    private var edgeReference: some View {
        CrossReferenceRow(
            prose: Self.edgeProse(edgeWords),
            linkTitle: SettingsCatalog.bars.kiwishelfEach.text,
            destination: .bars,
            row: SettingsCatalog.bars.kiwishelfPocketEdge
        )
        .font(.caption)
    }

    var edgeWords: String {
        let edges = model.config.settings.kiwishelf.pocketEdges
        return model.listsOwnEdge(edges)
            ? L(
                "kiwishelf.pocket_position.edge_differs",
                "differs by screen"
            )
            : AppBarOptions.edgeName(edges.edge)
    }

    static func edgeProse(_ edge: String) -> String {
        L(
            "kiwishelf.pocket_position.edge",
            "Edge: %1$@, set in %2$@.",
            edge,
            CrossReferenceRow.linkSlot
        )
    }

    private var colorReference: some View {
        CrossReferenceRow(
            prose: Self.colorProse,
            linkTitle: L(
                "bars.pocket.color_xref_link",
                "%1$@ ▸ %2$@",
                SettingsDestination.looks.title,
                L("colors.colors_and_glass.title", "Colors & glass")
            ),
            destination: .looks,
            row: SettingsCatalog.colors.colorsDrawer.children
                .tintPocketMark
        )
        .font(.caption)
    }

    static var colorProse: String {
        L(
            "bars.pocket.color_xref",
            "Its mark's color is in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    private var keysReference: some View {
        CrossReferenceRow(
            prose: Self.keysProse,
            linkTitle: L(
                "bars.pocket.keys_xref_link",
                "%1$@ ▸ %2$@ ▸ %3$@",
                SettingsDestination.shortcuts.title,
                ShortcutsSegment.builtIn.title,
                SettingsCatalog.shortcuts.pocketCard.text
            ),
            destination: .shortcuts,
            row: SettingsCatalog.shortcuts.pocketCard
        )
        .font(.caption)
    }

    static var keysProse: String {
        L(
            "bars.pocket.keys_xref",
            "Its keys are in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }
}
