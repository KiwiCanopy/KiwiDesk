import KiwiDeskCore
import SwiftUI

/// The head of Each bar and Pocket (#3612, #4152 ▸ lane 6): the
/// screens with the picked one marked, the Screen or area picker,
/// and under All screens which screens and areas it misses.
extension EachBarCard {
    var scopeHead: some View {
        let scopes = model.screenScopes
        let own = scopes.filter { model.hasOwnSettings($0.id) }
        return VStack(alignment: .leading, spacing: 8) {
            BarsScopePicture(
                layout: BarsScopeLocator.layout(
                    displays: model.displays,
                    mainID: model.mainDisplay?.id,
                    order: model.screenOrder,
                    shares: model.config.settings.displayAreas,
                    scopes: scopes.map(\.id),
                    picked: scope,
                    canvas: BarsScopePicture.canvas
                )
            )
            scopePicker(scopes)
            if scope == nil, !own.isEmpty {
                BarNote(
                    text: L(
                        "kiwishelf.scope.keep_own",
                        "Own settings: %1$@",
                        LocalizedList.join(own.map(\.name))
                    )
                )
            }
        }
        // A hit on any per-area setting lands on the picker.
        .searchAnchored(SettingsCatalog.bars.kiwishelfSpaceBarScreenEdges)
        .searchAnchored(SettingsCatalog.bars.kiwishelfSpaceBarScreenShows)
        .searchAnchored(SettingsCatalog.bars.kiwishelfAppBarScreenEdges)
        .searchAnchored(SettingsCatalog.bars.kiwishelfMonocleScreenShows)
        .searchAnchored(SettingsCatalog.bars.kiwishelfScrollingScreenShows)
        .searchAnchored(SettingsCatalog.bars.kiwishelfPocketScreenEdges)
        .searchAnchored(SettingsCatalog.bars.screenOrArea)
    }

    private func scopePicker(_ scopes: [ScreenEdgeRow]) -> some View {
        let offered = model.offersScreenScopes
        let label = SettingsCatalog.bars.screenOrArea.text
        let all = SettingsModel.allScreens
        let picked = scopes.first { $0.id == scope }
        return DropdownRow(
            label: label,
            spokenValue: picked.map {
                Self.scopeTitle($0, own: model.hasOwnSettings($0.id))
            } ?? all,
            help: offered ? Self.scopeHelp : Self.oneScreenHelp,
            stacks: true
        ) {
            Picker(label, selection: scopeBinding) {
                Text(all).tag(String?.none)
                Divider()
                ForEach(scopes) { row in
                    Text(
                        Self.scopeTitle(row, own: model.hasOwnSettings(row.id))
                    )
                    .tag(Optional(row.id))
                }
            }
            .modifier(GreyOut(active: !offered))
        }
    }

    /// The picker's selection: what the blocks edit, so a pick that
    /// has left the list reads as All screens.
    private var scopeBinding: Binding<String?> {
        Binding(
            get: { scope },
            // A greyed pop-up still takes a pick (gui.md).
            set: { pick in
                guard model.offersScreenScopes else { return }
                model.nav.barsScope = pick
            }
        )
    }

    /// An item's words: its name, its absence, and whether it holds
    /// values of its own.
    static func scopeTitle(_ row: ScreenEdgeRow, own: Bool) -> String {
        var title = row.name
        if !row.present {
            title = L(
                "kiwishelf.edge.screen.absent_name",
                "%1$@, %2$@",
                title,
                L("kiwishelf.edge.screen.absent", "not connected")
            )
        }
        guard own else { return title }
        return L("kiwishelf.scope.own", "%1$@ — own settings", title)
    }

    static var scopeHelp: String {
        L(
            "kiwishelf.scope.help",
            "\u{201C}%1$@\u{201D} sets each bar's \u{201C}%2$@\u{201D} "
                + "and \u{201C}%3$@\u{201D} on every screen. Pick a "
                + "screen or area to give it values of its own. To "
                + "follow \u{201C}%1$@\u{201D} again, press ↺, or "
                + "choose \u{201C}%4$@\u{201D} where a row offers it.",
            SettingsModel.allScreens,
            L("kiwishelf.show.label", "Show"),
            L("kiwishelf.edge.label", "Position"),
            SettingsModel.inheritShow
        )
    }

    static var oneScreenHelp: String {
        L(
            "kiwishelf.edge.per_screen.one_screen_or_split",
            "Needs a profile with two or more screens, or a screen "
                + "split into areas."
        )
    }
}
