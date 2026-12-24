import KiwiDeskCore
import SwiftUI

/// Mouse & Trackpad (#4152 ▸ Rulings 15 and lane 5a): the two
/// gesture lists, the two pointer switches, then what the mouse and
/// trackpad do on the windows and on the KiwiShelf. An entry lands
/// with its feature, never before. The lists edit the picked layer's
/// gestures (#3535), so the layer strip stands above them; no
/// recorder here may read `keybindingLayerName`, since a gesture's
/// keys are no layer's chord.
struct MouseTrackpadSection: View {
    @ObservedObject var model: SettingsModel
    @StateObject private var coordinator = RecorderCoordinator()

    private var settings: TilingSettings { model.config.settings }
    private var selected: String { model.nav.shortcutsLayerSelection }

    var body: some View {
        VStack(spacing: 0) {
            ShortcutsLayerStrip(model: model).arrivalStep(0)
            ScrollView {
                SettingsPageColumn { cards }
            }
        }
        .platePaint(settings)
        .recorderKeys(model)
        .environmentObject(coordinator)
        // A container, so the pane's title names it (#812).
        .accessibilityElement(children: .contain)
        .onAppear {
            model.dropMissingShortcutsLayer()
            // Another tool may have changed the Hyper remap; heal
            // before any recorder here starts (#3550).
            model.core.recheckHyperKey()
            coordinator.holdHotkeys(of: model)
        }
        .onChange(of: model.config.layers.map(\.name)) { _, _ in
            model.dropMissingShortcutsLayer()
        }
        .onChange(of: model.target) { _, _ in
            model.dropMissingShortcutsLayer()
            coordinator.invalidate()
        }
        .onChange(of: selected) { _, _ in
            coordinator.invalidate()
        }
    }

    private var catalog: SequenceActionCatalog {
        SequenceActionCatalog(expander: .ofDraft(model, layer: selected))
    }

    @ViewBuilder private var cards: some View {
        let catalog = self.catalog
        let controls = SettingsCatalog.mouseTrackpad
        // No fall-through: a layer binding nothing turns every
        // gesture off while active (#3535 ▸ Ruling 1).
        if let empty = emptyLayer {
            Text(LayerScopeWords.noGestures(empty))
                .font(.callout)
                .foregroundStyle(SettingsTheme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
        GestureListCard(
            model: model,
            device: .mouse,
            control: controls.naturalMouse,
            catalog: catalog
        )
        GestureListCard(
            model: model,
            device: .trackpad,
            control: controls.naturalTrackpad,
            catalog: catalog
        )
        HoverFocusCard(model: model)
        PointerFollowsFocusCard(model: model)
        SettingsSection(SettingsCatalog.mouseTrackpad.gesturesOnWindows) {
            GestureEntry(
                .swap,
                settings: settings,
                gestures: model.config.scrollGesture
            )
            .gestureAnchored(.swap)
        }
        SettingsSection(SettingsCatalog.mouseTrackpad.gesturesOnShelf) {
            GesturesShelfEntries(model: model)
        }
    }

    private var emptyLayer: String? {
        Self.emptyLayer(model.gestureLayerMap, scope: model.gestureScope)
    }

    /// `scope`'s layer, where it is not `default` and `map` binds
    /// nothing.
    static func emptyLayer(
        _ map: GestureMap,
        scope: GestureSeedScope
    ) -> String? {
        guard !scope.isDefault,
            !map.entries.values.contains(where: { $0.action != nil })
        else { return nil }
        return scope.layer
    }
}
