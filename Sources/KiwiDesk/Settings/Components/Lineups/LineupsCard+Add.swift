import KiwiDeskCore
import SwiftUI

/// The Lineups card's Add Lineup: a pull-down of the two things a
/// new lineup can start from, each naming the Spaces it would take
/// (#4152 ▸ lane 8).
extension LineupsCard {
    @ViewBuilder func addRow(
        _ reason: LineupsGates.InertReason?
    ) -> some View {
        NativePullDown(
            header: Self.addHeader,
            items: { LineupStart.allCases.map(addItem) }
        ) {
            Text(L("lineups.add", "Add Lineup"))
        }
        .disabled(reason != nil)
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

    private func addItem(_ start: LineupStart) -> PullDownItem {
        let made = model.lineupAddition(start)
        guard let made else {
            let taken = start == .newSpaces && model.newSpacesLosePins
            return PullDownItem(
                title: Self.title(start),
                subtitle: taken ? Self.otherProfile : "",
                enabled: false
            )
        }
        return PullDownItem(
            title: Self.title(start),
            subtitle: Self.detail(start, made.spaces)
        ) {
            revealed = model.addLineup(made)
        }
    }

    static var otherProfile: String {
        L(
            "lineups.add.new.other_profile",
            "These screens belong to another profile"
        )
    }

    static var addHeader: String {
        L("lineups.add.header", "Start a new lineup")
    }

    static func title(_ start: LineupStart) -> String {
        switch start {
        case .currentSpaces:
            L("lineups.add.current", "From Current Spaces")
        case .newSpaces:
            L("lineups.add.new", "With New Spaces")
        }
    }

    /// The Spaces the choice takes, in screen order.
    static func detail(_ start: LineupStart, _ spaces: [SpaceID]) -> String {
        let names = LocalizedList.join(spaces.map(\.raw))
        return switch start {
        case .currentSpaces:
            L("lineups.add.current.detail", "Spaces shown now: %1$@", names)
        case .newSpaces:
            L("lineups.add.new.detail", "Adds Spaces: %1$@", names)
        }
    }

    static var empty: String {
        L(
            "lineups.empty.choices",
            "No lineups yet. Add one from the Spaces your screens show "
                + "now, or with new Spaces."
        )
    }
}
