import KiwiDeskCore
import SwiftUI

/// Under a KiwiShelf master with no selection (#4152 ▸ lane 6): that
/// its values differ, and a link to the card that sets each one.
/// Another screen setup's values have no card here, so that note
/// carries no link.
struct BarMasterNote: View {
    let split: BarMasterSplit?

    var body: some View {
        switch split {
        case nil:
            EmptyView()
        case .perScreen, .bars:
            link(Self.differProse, to: SettingsCatalog.bars.kiwishelfEach)
        case .pocket:
            link(
                Self.pocketDiffersProse,
                to: SettingsCatalog.bars.barsPocketCard
            )
        case .otherSetup:
            BarNote(text: BarsGateHelp.otherSetupDiffers)
        }
    }

    private func link(
        _ prose: String,
        to card: SettingsControl
    ) -> some View {
        CrossReferenceRow(
            prose: prose,
            linkTitle: card.text,
            destination: .bars,
            row: card
        )
        .font(.caption)
    }

    static var differProse: String {
        L(
            "kiwishelf.master.differ",
            "They differ right now. Set each one in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }

    /// The link goes to the Pocket's card, which sets the Pocket
    /// alone.
    static var pocketDiffersProse: String {
        L(
            "kiwishelf.master.pocket_differs",
            "The Pocket differs right now. Set it in %1$@.",
            CrossReferenceRow.linkSlot
        )
    }
}
