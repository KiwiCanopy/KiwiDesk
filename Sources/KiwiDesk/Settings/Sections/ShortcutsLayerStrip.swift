import KiwiDeskCore
import SwiftUI

/// The page-wide layer pick (#3535 ▸ Ruling 3) over Shortcuts and
/// over Mouse & Trackpad: one selection on `nav`, so both pages edit
/// the picked layer. Drawn once a layer other than `default` exists;
/// until then Personal's Layers card holds the offer.
struct ShortcutsLayerStrip: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        if ShortcutsGates(config: model.config).layersExist {
            LayerStripEditor(model: model, selected: selection)
                .padding(.horizontal, SettingsMetrics.paneInset)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(
                    SettingsCatalog.shortcuts.layersCard.control.text
                )
        }
    }

    private var selection: Binding<String> {
        Binding(
            get: { model.nav.shortcutsLayerSelection },
            set: { model.nav.shortcutsLayer = $0 }
        )
    }
}

extension SettingsModel {
    /// Falls back to the default layer if the remembered selection
    /// no longer exists (e.g. after a reload). Nil rather than the
    /// name: `nav`'s own coalescing decides the landing (#1127).
    func dropMissingShortcutsLayer() {
        let selected = nav.shortcutsLayerSelection
        if !config.layers.contains(where: { $0.name == selected }) {
            nav.shortcutsLayer = nil
        }
    }
}
