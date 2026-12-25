import KiwiDeskCore
import SwiftUI

/// Position (#1731): the master writes both bars' edges and the
/// Pocket's (#3376). A master selects nothing while what it
/// sets differs and says why through its `?`
/// (`GapsBordersGates.followersDiffer`).
extension KiwiShelfCard {
    var edgesSplit: Bool {
        GapsBordersGates(settings: model.config.settings)
            .followersDiffer(for: .kiwishelf(.edge))
    }

    var edgeMasterHelp: String {
        model.edgeMasterSplit == .otherSetup
            ? BarsGateHelp.otherSetupDiffers
            : model.config.settings.screenEdgesDiffer
                ? BarsGateHelp.edgesDifferPerScreen
                : edgesSplit
                    ? BarsGateHelp.edgesDiffer
                    : L(
                        "kiwishelf.edge.label.help",
                        "Which screen edge the bars and the Pocket sit on. "
                            + "Put each on its own edge under "
                            + "\u{201C}%1$@\u{201D}.",
                        L("kiwishelf.show.each_bar", "Each bar and Pocket")
                    )
    }

    @ViewBuilder var edgeRows: some View {
        ChoiceStripRow(
            label: L("kiwishelf.edge.label", "Position"),
            selection: model.barEdgeMaster,
            options: AppBarOptions.edge.map { ($0.1, $0.0) },
            help: edgeMasterHelp
        )
        BarMasterNote(split: model.edgeMasterSplit)
    }
}
