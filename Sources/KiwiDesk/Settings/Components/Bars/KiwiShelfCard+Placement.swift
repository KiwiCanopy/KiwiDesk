import KiwiDeskCore
import SwiftUI

/// The KiwiShelf card's head, and the rows that place the bars along
/// the edge once both show: order and share.
extension KiwiShelfCard {
    /// The card's head (#761, #2978): the Show and Position masters
    /// for every bar and the Pocket. A master selects nothing while
    /// they differ, says why through its `?`, and links to the card
    /// that sets each one.
    var showGroup: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(BarsRowOrder.kiwishelfShow, id: \.id) {
                row(for: $0)
            }
        }
    }

    var visibilityMasterHelp: String {
        switch model.showMasterSplit {
        case .perScreen: BarsGateHelp.visibilityDiffersPerScreen
        case .bars, .pocket: BarsGateHelp.visibilityDiffers
        case .otherSetup: BarsGateHelp.otherSetupDiffers
        case nil:
            L(
                "kiwishelf.show.visibility.help",
                "Sets the bars and the Pocket together. Always "
                    + "keeps them on screen. Auto hides each to its "
                    + "handle until the pointer rests on it. "
                    + "Hidden shows a bar only through its "
                    + "shortcut, over your windows, and the Pocket "
                    + "only while a window goes in or out, while "
                    + "you drag one, or when its list's shortcut "
                    + "opens it. Only %1$@ and %2$@ can carry an "
                    + "App Bar. With \u{201C}%3$@\u{201D} left at its "
                    + "default, the menu bar shows the Space each "
                    + "screen is on wherever the Space Bar is hidden.",
                L("layout.monocle.name", "Monocle"),
                L("layout.scrolling.name", "Scrolling"),
                L("kiwishelf.menu_bar_icon", "Menu bar icon")
            )
        }
    }

    var visibilityRows: some View {
        VStack(alignment: .leading, spacing: BarNote.gap) {
            ChoiceStripRow(
                label: L("kiwishelf.show.label", "Show"),
                selection: model.barVisibilityMaster,
                options: AppBarOptions.visibility.map { ($0.1, $0.0) },
                help: visibilityMasterHelp,
                stacks: AppBarOptions.stripsStack
            )
            BarMasterNote(split: model.showMasterSplit)
        }
    }

    /// A menu: some catalogs' words outgrow a whole row as segments
    /// (#4152 ▸ lane 8e, `ui-designer`).
    var orderRow: some View {
        DropdownRow(
            label: L("kiwishelf.order.label", "Order"),
            spokenValue: AppBarOptions.orderTitle(
                shelf.order.wrappedValue
            ),
            help: L(
                "kiwishelf.order.label.help",
                "While both bars show, they join into one run in "
                    + "this order."
            )
        ) {
            Picker(
                L("kiwishelf.order.label", "Order"),
                selection: shelf.order
            ) {
                ForEach(AppBarOptions.order, id: \.0) { option in
                    Text(option.1).tag(option.0)
                }
            }
        }
        .modifier(
            GreyOut(
                active: gates.bothBarsReason != nil,
                help: gates.bothBarsReason.map(BarsGateHelp.sentence)
                    ?? ""
            )
        )
        .searchAnchored(
            SettingsCatalog.bars.kiwishelfStyle.children
                .kiwishelfStyleOrder
        )
    }

    /// The Space Bar's floor once the shelf is full (#1517): a
    /// minimum, not a split, so a slider and no quick picks. Its
    /// caption speaks for Order above it too.
    @ViewBuilder var minimumRow: some View {
        PtSlider(
            label: L("kiwishelf.minimum", "Space Bar minimum"),
            value: shelf.minimum,
            range: BarSliderBands.minimum,
            unit: "%",
            help: L(
                "kiwishelf.minimum.help",
                "Only matters once both bars together are longer "
                    + "than the edge: the Space Bar shrinks, but "
                    + "keeps at least this much of the edge, and "
                    + "the App Bar scrolls instead."
            )
        )
        .modifier(
            GreyOut(
                active: gates.bothBarsReason != nil,
                help: gates.bothBarsReason.map(BarsGateHelp.sentence)
                    ?? ""
            )
        )
        .searchAnchored(
            SettingsCatalog.bars.kiwishelfStyle.children
                .kiwishelfStyleMinimum
        )
        NeedsCaption(
            text: gates.bothBarsReason.flatMap(BarsGateHelp.needs)
        )
    }
}
