import KiwiDeskCore
import SwiftUI

/// The Show & hide card: what the panels, the Settings window, the
/// bars and KiwiVision put on screen, one card named by its job,
/// each product a sub-group drawing its own heading as
/// `KiwiDeskKeyRows` does. Open Settings sits under its own
/// KiwiDesk sub-heading after KiwiHub, being a built-in (#3184).
/// KiwiVision is last because it grows a row per lens
/// (`docs/design-decisions.md` ▸ Shortcuts).
struct ShowHideGroup: View {
    @ObservedObject var model: SettingsModel
    @Binding var bindings: [KeyBinding]
    let expander: ShortcutsFamilyRows
    @Environment(\.shortcutsFilter) private var filter

    var body: some View {
        SettingsSection(SettingsCatalog.shortcuts.showHideKeys) {
            if filter.shows(anyOf: ShortcutsRowOrder.kiwiHubAtRest) {
                KiwiHubKeyRows(
                    model: model,
                    bindings: $bindings,
                    expander: expander
                )
            }
            if filter.shows(anyOf: ShortcutsRowOrder.showHideKiwiDesk) {
                KiwiDeskKeyRows(
                    model: model,
                    bindings: $bindings,
                    expander: expander
                )
            }
            if filter.shows(anyOf: ShortcutsRowOrder.kiwishelfAtRest) {
                KiwiShelfKeyRows(
                    model: model,
                    bindings: $bindings,
                    expander: expander
                )
            }
            if filter.shows(anyOf: ShortcutsRowOrder.kiwiVisionAtRest) {
                KiwiVisionKeyRows(
                    model: model,
                    bindings: $bindings,
                    expander: expander
                )
            }
        }
    }
}
