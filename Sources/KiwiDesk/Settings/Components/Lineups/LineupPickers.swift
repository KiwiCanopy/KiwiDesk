import KiwiDeskCore
import SwiftUI

/// One area of a lineup's row: its cell, or none.
struct LineupCell: Equatable {
    enum State: Equatable {
        /// No Space of this area is in the lineup.
        case empty
        /// The Space lives here, or the count is not connected and
        /// none can be told.
        case live
        /// The Space lives in another area now, so the cell does
        /// nothing (#3821 ruling 3).
        case moved(to: ScreenSlotKey)
        /// The profile has no such Space.
        case gone
    }

    let slot: ScreenSlotKey
    let space: SpaceID?
    let state: State

    /// The cells `lineup`'s row draws: at the connected count every
    /// area, then a cell whose area is gone; else its own cells.
    static func drawn(
        for lineup: Lineup,
        in places: LineupPlaces
    ) -> [LineupCell] {
        let reading = places.reading(lineup)
        guard reading.offered else {
            return reading.cells.map {
                LineupCell(slot: $0.slot, space: $0.space, state: .live)
            }
        }
        let held = Dictionary(
            uniqueKeysWithValues: reading.cells.map { ($0.slot, $0) }
        )
        let stray = reading.cells.map(\.slot).filter {
            !places.slots.contains($0)
        }
        return (places.slots + stray).map { slot in
            guard let cell = held[slot] else {
                return LineupCell(slot: slot, space: nil, state: .empty)
            }
            let state: State =
                cell.live
                ? .live : cell.spaceSlot.map { .moved(to: $0) } ?? .gone
            return LineupCell(slot: slot, space: cell.space, state: state)
        }
    }
}

/// The Space an area shows in a lineup: the Spaces living there, or
/// none. A cell whose Space moved away is greyed and says where the
/// Space is now.
struct LineupCellPicker: View {
    @ObservedObject var model: SettingsModel
    let lineup: Lineup
    let cell: LineupCell
    let places: LineupPlaces
    let editable: Bool

    var body: some View {
        LineupFieldColumn(title: title) {
            Picker("", selection: selection) {
                Text(LineupWords.notIncluded).tag(SpaceID?.none)
                ForEach(offered, id: \.raw) { space in
                    Text(space.raw).tag(Optional(space))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .neutralMenuLabel()
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(dead == nil ? 1 : 0.5)
            .disabled(!editable)
            .accessibilityLabel(LineupWords.spoken(title, in: lineup))
            .accessibilityValue(
                cell.space?.raw ?? LineupWords.notIncluded
            )
            .accessibilityHint(dead ?? "")
            if let dead {
                Text(dead)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
        }
    }

    private var title: String {
        model.perScreenName(key: cell.slot.description)
    }

    /// The area's Spaces, with the cell's own where it lives
    /// elsewhere, so the pop-up never reads empty.
    private var offered: [SpaceID] {
        let here = places.spaces(in: cell.slot, of: model.config.spaces)
        guard let space = cell.space, !here.contains(space) else {
            return here
        }
        return [space] + here
    }

    private var dead: String? {
        switch cell.state {
        case .empty, .live: nil
        case .moved(let slot):
            L(
                "lineups.cell.moved",
                "Now on %1$@",
                model.perScreenName(key: slot.description)
            )
        case .gone:
            L("lineups.cell.gone", "Not in this profile")
        }
    }

    private var selection: Binding<SpaceID?> {
        Binding(
            get: { cell.space },
            set: { space in
                model.editLineup(lineup.name) {
                    $0.setCell(cell.slot, to: space)
                }
            }
        )
    }
}

/// Where the focus goes when the lineup shows: the area it is in, or
/// one of the lineup's own (#3821 ruling 23).
struct LineupFocusPicker: View {
    @ObservedObject var model: SettingsModel
    let lineup: Lineup
    let editable: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(LineupWords.focus)
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink2)
                .accessibilityHidden(true)
            Picker("", selection: selection) {
                Text(LineupWords.currentArea).tag(ScreenSlotKey?.none)
                ForEach(lineup.cells.keys.sorted(), id: \.self) { slot in
                    Text(name(slot)).tag(Optional(slot))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .neutralMenuLabel()
            .fixedSize()
            .disabled(!editable)
            .accessibilityLabel(
                LineupWords.spoken(LineupWords.focus, in: lineup)
            )
            .accessibilityValue(
                lineup.focus.map(name) ?? LineupWords.currentArea
            )
        }
    }

    private func name(_ slot: ScreenSlotKey) -> String {
        model.perScreenName(key: slot.description)
    }

    private var selection: Binding<ScreenSlotKey?> {
        Binding(
            get: { lineup.focus },
            set: { slot in
                model.editLineup(lineup.name) { $0.setFocus(slot) }
            }
        )
    }
}

/// A pop-up under its small title, the row's one column shape. The
/// pop-up names itself, so the title is drawn, not spoken.
private struct LineupFieldColumn<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink2)
                .lineLimit(1)
                .truncationMode(.middle)
                .help(title)
                .accessibilityHidden(true)
            content
        }
    }
}

@MainActor
enum LineupWords {
    static var notIncluded: String {
        L("lineups.cell.none", "Not included")
    }

    static var focus: String { L("lineups.focus", "Focus on switch") }

    static var currentArea: String {
        L("lineups.focus.current", "Current area")
    }

    /// Under a lineup whose count the profile has no screen setup
    /// for, so it cannot show yet (#3867). The count comes last.
    static func unknownCount(_ count: Int) -> String {
        L(
            "lineups.count.unknown",
            "No screen setup yet with this many screens: %1$d",
            count
        )
    }

    /// A pop-up's spoken name: what it sets, and whose.
    static func spoken(_ title: String, in lineup: Lineup) -> String {
        L("lineups.field.ax", "%1$@ in lineup %2$@", title, lineup.name)
    }
}
