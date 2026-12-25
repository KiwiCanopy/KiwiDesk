import KiwiDeskCore
import SwiftUI

/// Each bar and Pocket (#3612, #4152 ▸ lane 6): a Screen or area
/// picker under a picture of the screens, then one block per bar
/// editing what it picks — under All screens each bar's own values,
/// else that screen's or area's, each row saying whether it follows
/// All screens.
struct EachBarCard: View {
    @ObservedObject var model: SettingsModel

    /// The picked screen or area, nil for All screens.
    var scope: String? { model.activeBarsScope }

    var body: some View {
        SettingsSection(
            SettingsCatalog.bars.kiwishelfEach,
            caption: L(
                "kiwishelf.each_bar.caption",
                "When each bar shows and which edge everything sits "
                    + "on, for all screens or one."
            )
        ) {
            scopeHead
            block(.spaceBar) {
                row(for: .spaceBar(.spaceBarVisibility))
                row(for: .kiwishelf(.spaceBarEdge))
            }
            block(.appBar) {
                row(for: .layoutAppBar(.monocleAppBarVisibility))
                row(for: .layoutAppBar(.scrollingAppBarVisibility))
                row(for: .kiwishelf(.appBarEdge))
            }
            block(.pocket) {
                row(for: .kiwishelf(.pocketEdge))
            }
        }
    }

    @ViewBuilder private func row(for key: SettingKey) -> some View {
        switch key {
        case .spaceBar(.spaceBarVisibility), .layoutAppBar:
            ShelfShowRow(model: model, key: key)
        case .kiwishelf(.spaceBarEdge):
            edgeRow(
                \.spaceBarStyle,
                .spaceBarEdge,
                .spaceBar,
                differ: BarsGateHelp.screensDiffer
            )
            .searchAnchored(SettingsCatalog.bars.kiwishelfSpaceBarEdge)
        case .kiwishelf(.appBarEdge):
            edgeRow(
                \.appBarStyle,
                .appBarEdge,
                .appBar,
                differ: BarsGateHelp.screensDiffer
            )
            .searchAnchored(SettingsCatalog.bars.kiwishelfAppBarEdge)
        case .kiwishelf(.pocketEdge):
            edgeRow(
                \.kiwishelf.pocketEdges,
                .pocketEdge,
                .pocket,
                differ: BarsGateHelp.pocketScreensDiffer
            )
            .searchAnchored(SettingsCatalog.bars.kiwishelfPocketEdge)
        default:
            let _ = assertionFailure("unrendered Each bar key: \(key.id)")
            EmptyView()
        }
    }

    /// `edged`'s Position: the bar's own under All screens, whose `?`
    /// says when its screens differ (#1948, #3401), else the picked
    /// screen's or area's.
    private func edgeRow<Bar: ScreenEdged>(
        _ edged: WritableKeyPath<TilingSettings, Bar>,
        _ value: ScopedBarValue,
        _ bar: ShelfBlock,
        differ: String
    ) -> some View {
        let label = L("kiwishelf.edge.label", "Position")
        let differs = model.config.settings[keyPath: edged].screensDiffer
        return ChoiceStripRow(
            label: label,
            spokenLabel: bar.spoken(label),
            selection: scope.map { Binding(model.screenEdge(edged, on: $0)) }
                ?? model.barEdge(edged),
            options: AppBarOptions.edge.map { ($0.1, $0.0) },
            help: scope == nil && differs ? differ : nil,
            status: model.followStatus(value, row: bar.spoken(label))
        )
    }

    /// One bar's block: its name as a heading, then its rows.
    private func block<Rows: View>(
        _ bar: ShelfBlock,
        @ViewBuilder _ rows: () -> Rows
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(bar.name)
                .font(.body.weight(.semibold))
                .foregroundStyle(SettingsTheme.ink)
                .accessibilityAddTraits(.isHeader)
            rows()
        }
        .padding(.top, 8)
    }
}
