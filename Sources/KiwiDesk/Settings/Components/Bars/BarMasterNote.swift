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
        case .eachBar:
            link(to: SettingsCatalog.bars.kiwishelfEach)
        case .pocket:
            link(to: SettingsCatalog.bars.barsPocketCard)
        case .otherSetup:
            BarNote(text: BarsGateHelp.otherSetupDiffers)
        }
    }

    private func link(to card: SettingsControl) -> some View {
        CrossReferenceRow(
            prose: Self.differProse,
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
}
