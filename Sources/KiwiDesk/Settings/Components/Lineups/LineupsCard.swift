import KiwiDeskCore
import SwiftUI

/// Settings ▸ Spaces ▸ Lineups (#3821 ruling 8): the profile's
/// lineups by screen count, the connected count first, and Add
/// Lineup, which starts from what the screens show now.
struct LineupsCard: View {
    @ObservedObject var model: SettingsModel
    /// Where the keyboard lands after a row goes: its neighbour, or
    /// the Add button once none is left (#816).
    @FocusState private var returning: Landing?

    enum Landing: Hashable {
        case row(String)
        case add
    }

    var body: some View {
        // Read once: each cell asks it.
        let places = model.lineupPlaces
        let gates = LineupsGates(
            guiManaged: model.guiManaged,
            placementEditable: model.placementEditable,
            areaCount: places.slots.count,
            screenCount: places.count
        )
        let reason = gates.inertReason(for: .spaces(.lineups))
        SettingsSection(SettingsCatalog.spaces.lineupsCard) {
            Text(Self.caption)
                .font(.caption)
                .foregroundStyle(.secondary)
            // Greyed, its reason is the line to read.
            if model.listedLineups.isEmpty, reason == nil {
                Text(Self.empty)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(
                Self.groups(model.listedLineups, connected: places.count),
                id: \.count
            ) { group in
                groupHeader(group.count, in: places)
                ForEach(group.lineups, id: \.name) { lineup in
                    LineupRow(
                        model: model,
                        lineup: lineup,
                        places: places,
                        gates: gates,
                        returning: $returning,
                        onDelete: { delete(lineup, in: group.lineups) }
                    )
                }
            }
            addRow(reason)
            if !model.listedLineups.isEmpty {
                CrossReferenceRow(
                    prose: Self.shortcutsProse,
                    linkTitle: SettingsDestination.shortcuts.title,
                    destination: .shortcuts
                )
            }
        }
    }

    struct CountGroup: Equatable {
        let count: Int
        let lineups: [Lineup]
    }

    /// `lineups` by screen count, the connected one first, then
    /// rising; each group in definition order.
    static func groups(
        _ lineups: [Lineup],
        connected: Int
    ) -> [CountGroup] {
        Dictionary(grouping: lineups, by: \.count)
            .sorted {
                // The connected count sorts below every other.
                ($0.key == connected ? 0 : $0.key)
                    < ($1.key == connected ? 0 : $1.key)
            }
            .map { CountGroup(count: $0.key, lineups: $0.value) }
    }

    private func groupHeader(
        _ count: Int,
        in places: LineupPlaces
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(screensPhrase(count))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(SettingsTheme.ink)
                .accessibilityAddTraits(.isHeader)
            if let note = Self.groupNote(count, in: places) {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 4)
    }

    /// The line under a count's heading: no screen setup with that
    /// count yet (#3867), else not the connected count; else none.
    static func groupNote(_ count: Int, in places: LineupPlaces) -> String? {
        if !places.knows(count: count) {
            return L(
                "lineups.group.unknown_count",
                "This profile has no screen setup with this many screens "
                    + "yet."
            )
        }
        guard count != places.count else { return nil }
        return L(
            "lineups.group.not_connected",
            "Used only with this many screens connected."
        )
    }

    @ViewBuilder private func addRow(
        _ reason: LineupsGates.InertReason?
    ) -> some View {
        Button(L("lineups.add", "Add Lineup")) { model.addLineup() }
            .settingsActionButton()
            .disabled(reason != nil)
            .help(
                L(
                    "lineups.add.help",
                    "Starts from the Spaces your screens show now"
                )
            )
            .focused($returning, equals: .add)
        switch reason {
        case .oneArea?:
            CrossReferenceRow(
                prose: LineupsGateHelp.sentence(for: .oneArea),
                linkTitle: SettingsDestination.screens.title,
                destination: .screens
            )
        case let reason?:
            Text(LineupsGateHelp.sentence(for: reason))
                .font(.caption)
                .foregroundStyle(.secondary)
        case nil:
            EmptyView()
        }
    }

    private func delete(_ lineup: Lineup, in group: [Lineup]) {
        let neighbour = DeletionFocus.neighbour(
            after: lineup.name,
            in: group.map(\.name)
        )
        model.deleteLineup(lineup.name)
        returning = neighbour.map(Landing.row) ?? .add
    }

    static var caption: String {
        L(
            "lineups.caption",
            "A lineup is a set of Spaces, one for each of your screens or "
                + "areas. Switch to it with one shortcut, instead of "
                + "changing the Space on each screen one by one."
        )
    }

    static var empty: String {
        L(
            "lineups.empty",
            "No lineups yet. Show the Spaces you want together, then add "
                + "one."
        )
    }

    static var shortcutsProse: String {
        L(
            "lineups.shortcuts_xref",
            "Shortcuts for your lineups are on %1$@.",
            CrossReferenceRow.linkSlot
        )
    }
}
