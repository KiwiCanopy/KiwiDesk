import KiwiDeskCore
import SwiftUI

/// Settings ▸ Spaces ▸ Lineups (#3821 ruling 8): the profile's
/// lineups by screen count, the connected count first, and Add
/// Lineup, which starts from what the screens show now.
struct LineupsCard: View {
    @ObservedObject var model: SettingsModel
    /// The page's scroll view, for a new lineup's row.
    let proxy: ScrollViewProxy
    /// The lineups' drag, one screen count at a time.
    @StateObject private var reorder = ListReorder<String>(
        listSpace: "lineupsList"
    )
    /// The lineup Add Lineup just made, until its row is shown.
    @State var revealed: String?
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.kiwiDeskReduceMotion) private var reduceMotion
    /// Where the keyboard lands after a row goes: its neighbour, or
    /// the Add button once none is left (#816).
    @FocusState var returning: Landing?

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
                ForEach(displayed(group.lineups), id: \.name) { lineup in
                    LineupRow(
                        model: model,
                        lineup: lineup,
                        places: places,
                        gates: gates,
                        reorder: reorder,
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
        .reorderList(reorder)
        .onChange(of: activeState) { _, now in
            // As the Space rows' drag ends (#299).
            if now != .key {
                reorder.abandon(
                    reorder.dragged.map(model.lineupPeers(of:)) ?? [],
                    write: model.reorderLineups
                )
            }
        }
        .task(id: revealed) {
            guard let revealed else { return }
            await reveal(revealed)
        }
    }

    /// `group` as drawn while one of its rows is dragged.
    private func displayed(_ group: [Lineup]) -> [Lineup] {
        reorder.displayed(group.map(\.name)).compactMap(group.named)
    }

    /// Scrolls to a new lineup, again once layout settles (a yield
    /// does not promise it, `SettingsView.reveal`), then puts the
    /// cursor in its name field and lights the row, as an App Rules
    /// add does (#3490).
    private func reveal(_ name: String) async {
        let anchor = LineupRow.anchor(name)
        proxy.scrollTo(anchor, anchor: .center)
        try? await Task.sleep(
            nanoseconds: SettingsReveal.nanoseconds(SettingsReveal.settle)
        )
        guard !Task.isCancelled else { return }
        proxy.scrollTo(anchor, anchor: .center)
        returning = .row(name)
        await model.flashReveal(anchor, reduceMotion: reduceMotion)
        // A later add cancelled this task and now owns `revealed`.
        guard !Task.isCancelled else { return }
        revealed = nil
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

    static var shortcutsProse: String {
        L(
            "lineups.shortcuts_xref",
            "Shortcuts for your lineups are on %1$@.",
            CrossReferenceRow.linkSlot
        )
    }
}
