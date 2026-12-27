import KiwiDeskCore
import SwiftUI

/// One lineup: its icon and name as a Space's row draws them beside
/// the focus, then a line of one pop-up per area (#3821 rulings 3,
/// 4, 8, 23; owner, 2026-12-10).
struct LineupRow: View {
    @ObservedObject var model: SettingsModel
    let lineup: Lineup
    let places: LineupPlaces
    let gates: LineupsGates
    @ObservedObject var reorder: ListReorder<String>
    @FocusState.Binding var returning: LineupsCard.Landing?
    let onDelete: () -> Void

    @State private var notice: SpaceNameNotice?

    private var editsCells: Bool {
        gates.editsCells(count: lineup.count, connected: places.count)
    }

    /// The narrowest a cell gets (`EveryPageFitsTests` ▸
    /// `lineupCellWordsFit`).
    static let cellMinimum: CGFloat = 170

    /// The row's scroll anchor.
    static func anchor(_ name: String) -> String { "lineups.row.\(name)" }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if let notice { SpaceNameNoticeCaption(notice: notice) }
            LazyVGrid(
                columns: [
                    GridItem(
                        .adaptive(minimum: Self.cellMinimum),
                        alignment: .topLeading
                    )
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
        .reorderLift(lineup.name, in: reorder)
        .rowAnchored(Self.anchor(lineup.name))
    }

    /// The focus drops under the name where one line is too narrow.
    private var header: some View {
        HStack(alignment: .top) {
            ReorderHandle(
                reorder: reorder,
                id: lineup.name,
                order: { model.lineupPeers(of: lineup.name) },
                write: model.reorderLineups,
                movable: canMove(-1) || canMove(1)
            )
            // Centred on the name field, whatever wraps below it.
            .padding(.top, 2)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) {
                    identity
                    focus
                }
                VStack(alignment: .leading, spacing: 8) {
                    identity
                    focus
                }
            }
            Spacer()
            Button(action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .iconButtonAffordance(L("lineups.delete.help", "Delete Lineup"))
            .disabled(!gates.editsList)
            .padding(.top, 4)
        }
    }

    private var focus: some View {
        LineupFocusPicker(model: model, lineup: lineup, editable: editsCells)
    }

    private var identity: some View {
        HStack {
            IconPicker(icon: icon, preview: .chip, symbolsOnly: true)
            SpaceNameField(
                name: lineup.name,
                row: .lineup,
                isAvailable: { model.config.lineups.named($0) == nil },
                onRename: { model.renameLineup(from: lineup.name, to: $0) },
                onNotice: { notice = $0 }
            )
            .focused($returning, equals: .row(lineup.name))
        }
        .disabled(!gates.editsList)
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
