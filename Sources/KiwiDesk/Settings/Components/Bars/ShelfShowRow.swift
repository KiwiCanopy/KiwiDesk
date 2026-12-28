import KiwiDeskCore
import SwiftUI

/// A bar's or the Pocket's Show strip with its notes (#761, #2978,
/// #3612). A bar's edits the screen or area Each bar and Pocket has
/// picked, a layout's App Bar offering Inherit first there (#3618);
/// the Pocket's holds on every screen.
struct ShelfShowRow: View {
    @ObservedObject var model: SettingsModel
    let key: SettingKey

    var body: some View {
        VStack(alignment: .leading, spacing: BarNote.gap) { rows }
    }

    @ViewBuilder private var rows: some View {
        switch key {
        case .spaceBar(.spaceBarVisibility):
            barRow(.spaceBar, Self.showLabel)
                .searchAnchored(SettingsCatalog.bars.spaceBarShow)
            effectNote
        case .layoutAppBar(.monocleAppBarVisibility):
            let maximizes = model.config.settings.maximizesWindows(
                in: .monocle
            )
            layoutRow(.monocle)
                .modifier(GreyOut(active: maximizes))
                .searchAnchored(SettingsCatalog.bars.monocleShowIn)
            if maximizes {
                monocleMaximizesNote
            } else {
                effectNote
            }
        case .layoutAppBar(.scrollingAppBarVisibility):
            layoutRow(.scrolling)
                .searchAnchored(SettingsCatalog.bars.scrollingShowIn)
            effectNote
        case .kiwishelf(.pocketVisibility):
            ChoiceStripRow(
                label: Self.showLabel,
                spokenLabel: ShelfBlock.pocket.spoken(Self.showLabel),
                selection: $model.config.settings.kiwishelf
                    .pocketVisibility,
                options: AppBarOptions.pocketVisibility.map {
                    ($0.1, $0.0)
                },
                stacks: AppBarOptions.stripsStack
            )
            .searchAnchored(SettingsCatalog.bars.pocketShow)
            effectNote
        default:
            let _ = assertionFailure("unrendered Show key: \(key.id)")
            EmptyView()
        }
    }

    static var showLabel: String { L("kiwishelf.show.label", "Show") }

    /// An App Bar Show row's label under its bar's name (#3612).
    static func showIn(_ mode: LayoutMode) -> String {
        L("kiwishelf.show.app_bar_in", "Show in %1$@", mode.displayName)
    }

    private func layoutRow(_ mode: LayoutMode) -> some View {
        barRow(.appBar(mode), Self.showIn(mode))
    }

    @ViewBuilder private func barRow(
        _ row: BarShowRow,
        _ label: String
    ) -> some View {
        let spoken = row.value.block.spoken(label)
        let status = model.followStatus(row.value, row: spoken)
        if let scope = model.activeBarsScope {
            ChoiceStripRow(
                label: label,
                spokenLabel: spoken,
                selection: model.screenShowBinding(row, on: scope),
                options: SettingsModel.screenShowOptions(row)
                    .map { ($0.1, $0.0) },
                help: row.isAppBar ? Self.inheritHelp(label) : nil,
                stacks: AppBarOptions.stripsStack,
                status: status
            )
        } else {
            ChoiceStripRow(
                label: label,
                spokenLabel: spoken,
                selection: model.barShowBinding(row),
                options: AppBarOptions.visibility.map { ($0.1, $0.0) },
                help: model.screenShowsHelp(row),
                stacks: AppBarOptions.stripsStack,
                status: status
            )
        }
    }

    /// What a layout's Inherit follows, on its row's `?`.
    static func inheritHelp(_ label: String) -> String {
        L(
            "kiwishelf.show.screen.app_bar.inherit.help",
            "\u{201C}%1$@\u{201D} follows \u{201C}%2$@\u{201D} under "
                + "\u{201C}%3$@\u{201D}.",
            SettingsModel.inheritShow,
            label,
            SettingsModel.allScreens
        )
    }

    /// Under the App Bar in Monocle while Monocle maximizes its
    /// windows: the row has no effect at rest there, so it greys
    /// and links to the switch (#2976 ▸ 6).
    private var monocleMaximizesNote: some View {
        Self.monocleMaximizesLink.font(.caption)
    }

    static var monocleMaximizesLink: CrossReferenceRow {
        CrossReferenceRow(
            prose: Self.monocleMaximizesProse,
            linkTitle: SettingsDestination.layoutDefaults.title,
            destination: .layoutDefaults,
            row: SettingsCatalog.layoutMode(.monocle)
        )
    }

    /// The link line's sentence, its link at the slot.
    static var monocleMaximizesProse: String {
        L(
            "kiwishelf.show.monocle.maximizes_link",
            "Hidden at rest while \u{201C}%1$@\u{201D} is on for %2$@ "
                + "in %3$@.",
            LayoutHelp.monocleMaximizeWindowsLabel,
            L("layout.monocle.name", "Monocle"),
            CrossReferenceRow.linkSlot
        )
    }

    /// Under a Show row whose stored value plays as another: Core's
    /// one verdict (`SettingEffectCoverage`, #3066), judged on any
    /// screen in any layout (#761, #2978); the sentence is ours. A
    /// picked screen's own Show has no verdict, so none shows there.
    @ViewBuilder private var effectNote: some View {
        if key == .kiwishelf(.pocketVisibility)
            || model.activeBarsScope == nil,
            let effect = SettingEffectCoverage.effect(
                of: key,
                in: model.config.settings
            ),
            let text = Self.showNote(effect.reason, key)
        {
            BarNote(text: text)
        }
    }

    /// The Show rows' sentence for `reason`, by the row it sits
    /// under; nil for a reveal reason, which no Show row reads.
    static func showNote(
        _ reason: SettingEffect.Reason,
        _ key: SettingKey
    ) -> String? {
        switch reason {
        case .besideAlwaysBar where key == .spaceBar(.spaceBarVisibility):
            return L(
                "kiwishelf.show.space_bar.beside_always",
                "Stays shown while an App Bar set to %1$@ "
                    + "shares its edge.",
                L("bar.visibility.always", "Always")
            )
        case .besideAlwaysBar:
            return L(
                "kiwishelf.show.app_bar.beside_always",
                "Stays shown: the Space Bar on its edge is "
                    + "set to %1$@.",
                L("bar.visibility.always", "Always")
            )
        case .barOnPocketEdge:
            return L(
                "kiwishelf.show.pocket.beside_always",
                "On %1$@, the Pocket stays shown while a bar on its "
                    + "edge is set to %2$@.",
                L("kiwishelf.show.pocket.auto", "Auto"),
                L("bar.visibility.always", "Always")
            )
        case .noPlate, .noBarHides:
            return nil
        }
    }
}
