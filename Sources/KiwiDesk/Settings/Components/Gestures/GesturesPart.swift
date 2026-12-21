import KiwiDeskCore
import SwiftUI

/// Shortcuts ▸ Mouse & Trackpad (#1726, #3184): the Mouse and
/// Trackpad binding cards first (#3298), then what the mouse and
/// trackpad do, in open groups ordered by where the hand is — on
/// your windows, on the KiwiShelf. An entry
/// lands with its feature, never before, and one whose surface is
/// off greys with a pointer to where it turns on. It mounts
/// inside the section's `keybindingLayerName` scope, so a gesture
/// recorder (#1656, #1519) must never read that value: a gesture's
/// keys are no layer's chord. The bindings are the picked layer's,
/// read through `SettingsModel.gestureLayerMap` (#3535).
struct GesturesPart: View {
    @ObservedObject var model: SettingsModel
    /// The page's rows, for the gesture cards' action catalogue.
    let expander: ShortcutsFamilyRows

    private var settings: TilingSettings { model.config.settings }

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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // No fall-through: a layer binding nothing turns every
            // gesture off while active (#3535 ▸ Ruling 1).
            if let empty = emptyLayer {
                Text(LayerScopeWords.noGestures(empty))
                    .font(.callout)
                    .foregroundStyle(SettingsTheme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            gestureCards
            SettingsSection(SettingsCatalog.shortcuts.gesturesOnWindows) {
                focusEntries
                GestureRule()
                windowEntries
            }
            SettingsSection(SettingsCatalog.shortcuts.gesturesOnShelf) {
                GesturesShelfEntries(model: model)
            }
        }
        .platePaint(settings)
        .searchAnchored(SettingsCatalog.shortcuts.gestures.control)
    }

    /// Hover focus, then its inverse: the hand acts, then the
    /// pointer follows (#1869).
    @ViewBuilder private var focusEntries: some View {
        GestureEntry(
            .hoverFocus,
            settings: settings,
            gestures: model.config.scrollGesture,
            help: Self.hoverFocusHelp,
            helpSubject: Self.hoverFocusLabel
        ) {
            VStack(alignment: .leading, spacing: 6) {
                Toggle(
                    Self.hoverFocusLabel,
                    isOn: $model.config.settings.mouse.hoverFocus
                )
                .searchAnchored(
                    SettingsCatalog.shortcuts.gestures.children
                        .hoverFocus
                )
                hoverDelayRow
            }
        }
        .gestureAnchored(.hoverFocus)
        GestureRule()
        GestureEntry(
            .followFocus,
            settings: settings,
            gestures: model.config.scrollGesture
        ) {
            Toggle(
                L(
                    "behavior.mouse.follows_focus",
                    "Pointer follows focus"
                ),
                isOn: $model.config.settings.mouse.followsFocus
            )
            .searchAnchored(
                SettingsCatalog.shortcuts.gestures.children
                    .followsFocus
            )
        }
        .gestureAnchored(.followFocus)
    }

    @ViewBuilder private var windowEntries: some View {
        GestureEntry(
            .swap,
            settings: settings,
            gestures: model.config.scrollGesture
        )
        .gestureAnchored(.swap)
    }
}

extension GesturesPart {
    /// The Mouse and Trackpad binding lists (#3183, #3199 ▸ Ruling),
    /// over one catalogue; each card washes its own rows, the Mouse
    /// card's carrying the anchor (#3301).
    var gestureCards: some View {
        let catalog = SequenceActionCatalog(expander: expander)
        let children = SettingsCatalog.shortcuts.gestures.children
        return VStack(alignment: .leading, spacing: 16) {
            GestureListCard(
                model: model,
                device: .mouse,
                control: children.naturalMouse,
                catalog: catalog
            )
            GestureListCard(
                model: model,
                device: .trackpad,
                control: children.naturalTrackpad,
                catalog: catalog
            )
        }
    }

    /// How long the pointer rests first (#2379): in a well under the
    /// switch it depends on, greyed — never hidden — while it is off
    /// (#4152 ▸ Ruling 11).
    var hoverDelayRow: some View {
        DependentWell(greyed: !model.config.settings.mouse.hoverFocus) {
            StepperRow(
                label: L("behavior.mouse.hover_focus_delay", "Hover delay"),
                value: $model.config.settings.mouse.hoverFocusDelayMS,
                in: Self.hoverDelayRange,
                step: 50,
                suffix: L("behavior.mouse.milliseconds", "ms")
            )
            .fixedSize()
        }
        .searchAnchored(
            SettingsCatalog.shortcuts.gestures.children.hoverFocusDelay
        )
    }

    /// Core's floor; the ceiling is the GUI's curated edge, Lua
    /// free to go past it.
    static var hoverDelayRange: ClosedRange<Int> {
        MouseSettings.hoverFocusDelayFloorMS...2000
    }

    static var hoverFocusLabel: String {
        L(
            "behavior.mouse.hover_focus",
            "Focus follows the pointer"
        )
    }

    /// The `?` the hover focus entry carries: the one place it
    /// stands down that a user would not expect (#1869).
    static var hoverFocusHelp: String {
        L(
            "behavior.mouse.hover_focus.help",
            "In a scrolling layout, a window only partly on screen "
                + "isn't focused by resting on it, so the row never "
                + "moves under the pointer — click it, or its item in "
                + "the App Bar or Space Bar, to bring it in."
        )
    }
}
