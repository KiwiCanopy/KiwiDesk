import KiwiDeskCore
import SwiftUI

/// One lineup: its icon and name as a Space's row draws them, then a
/// pop-up per area and the focus's (#3821 rulings 3, 4, 8, 23).
struct LineupRow: View {
    @ObservedObject var model: SettingsModel
    let lineup: Lineup
    let places: LineupPlaces
    let gates: LineupsGates
    @FocusState.Binding var returning: LineupsCard.Landing?
    let onDelete: () -> Void

    @State private var notice: SpaceNameNotice?

    private var editsCells: Bool {
        gates.editsCells(count: lineup.count, connected: places.count)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header.disabled(!gates.editsList)
            if let notice { SpaceNameNoticeCaption(notice: notice) }
            LazyVGrid(
                columns: [
                    GridItem(.adaptive(minimum: 170), alignment: .topLeading)
                ],
                alignment: .leading,
                spacing: 8
            ) {
                ForEach(cells, id: \.slot) { cell in
                    LineupCellPicker(
                        model: model,
                        lineup: lineup,
                        cell: cell,
                        places: places,
                        editable: editsCells
                    )
                }
                LineupFocusPicker(
                    model: model,
                    lineup: lineup,
                    editable: editsCells
                )
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 6).fill(SettingsTheme.sunken)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(SettingsTheme.hairline)
        )
        .rowActions { actions }
    }

    private var header: some View {
        HStack {
            IconPicker(icon: icon, preview: .chip, symbolsOnly: true)
            SpaceNameField(
                space: SpaceID(lineup.name),
                row: .lineup,
                isAvailable: { model.config.lineups.named($0.raw) == nil },
                onRename: { new in
                    model.renameLineup(from: lineup.name, to: new.raw)
                },
                onNotice: { notice = $0 }
            )
            .focused($returning, equals: .row(lineup.name))
            Spacer()
            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .iconButtonAffordance(L("lineups.delete.help", "Delete Lineup"))
        }
    }

    private var icon: Binding<String> {
        Binding(
            get: { lineup.icon ?? "" },
            set: { icon in
                model.editLineup(lineup.name) {
                    $0.icon = icon.isEmpty ? nil : icon
                }
            }
        )
    }

    /// Every connected area, then a cell of one that is gone; only
    /// the cells where the lineup is another count's.
    private var cells: [LineupCell] {
        LineupCell.drawn(for: lineup, in: places)
    }

    @ViewBuilder private var actions: some View {
        Button(L("spaces.context.move_up", "Move Up")) {
            model.moveLineup(lineup.name, by: -1)
        }
        .disabled(!canMove(-1))
        Button(L("spaces.context.move_down", "Move Down")) {
            model.moveLineup(lineup.name, by: 1)
        }
        .disabled(!canMove(1))
        Divider()
        Button(
            L("spaces.context.delete", "Delete"),
            role: .destructive,
            action: onDelete
        )
        .disabled(!gates.editsList)
    }

    private func canMove(_ delta: Int) -> Bool {
        gates.editsList && model.canMoveLineup(lineup.name, by: delta)
    }
}
