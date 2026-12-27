import KiwiDeskCore
import SwiftUI

/// Position (#1731): the master writes both bars' edges and the
/// Pocket's (#3376). A master selects nothing while what it sets
/// differs and says why through its `?` (`BarMasterSplit`).
extension KiwiShelfCard {
    var edgeMasterHelp: String {
        switch model.edgeMasterSplit {
        case .perScreen: BarsGateHelp.edgesDifferPerScreen
        case .bars, .pocket: BarsGateHelp.edgesDiffer
        case .otherSetup: BarsGateHelp.otherSetupDiffers
        case nil:
            L(
                "kiwishelf.edge.label.help",
                "Which screen edge the bars and the Pocket sit on. "
                    + "Put each on its own edge under "
                    + "\u{201C}%1$@\u{201D}.",
                L("kiwishelf.show.each_bar", "Each bar and Pocket")
            )
        }
    }

    var edgeRows: some View {
        VStack(alignment: .leading, spacing: BarNote.gap) {
            ChoiceStripRow(
                label: L("kiwishelf.edge.label", "Position"),
                selection: model.barEdgeMaster,
                options: AppBarOptions.edge.map { ($0.1, $0.0) },
                help: edgeMasterHelp,
                stacks: AppBarOptions.stripsStack
            )
            BarMasterNote(split: model.edgeMasterSplit)
        }
    }
}
