import KiwiDeskCore
import SwiftUI

/// Looks & Animations ▸ Colors & glass (#2389, #2593): the scene,
/// the Fill and the glass always open, then the palettes and every
/// other colour in a drawer each, shut on every visit (#4152 ▸ lane
/// 4). The one area a colour renders in
/// (`SettingsColorSurfaceTests`).
struct ColorsAndGlassSection: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        SettingsSection(SettingsCatalog.colors.colorsAndGlass) {
            VStack(alignment: .leading, spacing: 14) {
                GlassCard(model: model)
                PaletteShelf(model: model)
                SettingsDisclosure(
                    SettingsCatalog.colors.colorsDrawer,
                    summary: summary
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        RoleColorCards(model: model)
                        Divider()
                        KiwiShelfColorCard(model: model)
                        Divider()
                        WindowMarksColorCard(model: model)
                    }
                    .padding(.top, 8)
                }
            }
        }
    }

    /// The control a landing on the section reveals: the card, so
    /// its scene shows with the rows.
    nonisolated static var head: SettingsControl {
        SettingsCatalog.colors.colorsAndGlass
    }

    /// Where the section is, for a sentence on another page that
    /// sends the user to a colour (#818).
    static var place: String {
        L(
            "colors.colors_and_glass.place",
            "%1$@ ▸ %2$@",
            SettingsDestination.looks.title,
            SettingsCatalog.colors.colorsAndGlass.text
        )
    }

    /// The drawer's groups by their titles (#818), KiwiShelf's
    /// shortened to the product name (#2593).
    private var summary: String {
        let groups = SettingsCatalog.colors.colorsDrawer.children
        return L(
            "colors.colors_drawer.summary",
            "%1$@ · %2$@ · %3$@ · %4$@",
            groups.accentGroup.text,
            groups.secondAccentGroup.text,
            L("bars.switch.kiwishelf", "KiwiShelf"),
            groups.windowMarksGroup.text
        )
    }
}
