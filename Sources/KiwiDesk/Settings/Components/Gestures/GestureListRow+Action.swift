import KiwiDeskCore
import SwiftUI

/// A gesture row's action picker (#3199 ▸ Ruling): the one
/// `SequenceActionMenu`, handed the pins the gesture binds — a
/// swipe's or a scroll's families and "Per direction", a drag's
/// grabs — and the whole catalogue only where the gesture runs one
/// action.
extension GestureListRow {
    var actionMenu: some View {
        SequenceActionMenu(
            face: faces.row(entry.id),
            catalog: catalog,
            spokenLabel: L(
                "shortcuts.gestures.action_name",
                "Action for %1$@",
                GestureListWords.input(key.input)
            ),
            pins: pins,
            showsCatalogue: offersCatalogue,
            plainInk: SettingsTheme.ink,
            onPick: { bind(GestureListEdits.action(picking: $0)) },
            onApp: appDoor,
            onShortcut: shortcutDoor,
            onLua: luaDoor,
            onEditLua: editLuaDoor,
            request: $picking
        )
    }

    /// App… and Lua…, offered only where the row runs one action.
    private var appDoor: (() -> Void)? {
        guard offersCatalogue else { return nil }
        return { choosingApp = true }
    }

    private var shortcutDoor: (() -> Void)? {
        guard offersCatalogue else { return nil }
        return { choosingShortcut = true }
    }

    private var luaDoor: (() -> Void)? {
        guard offersCatalogue else { return nil }
        return { startLua() }
    }

    private var editLuaDoor: (() -> Void)? {
        guard offersCatalogue else { return nil }
        return { editingLua = LuaEditRequest(id: entry.id) }
    }

    /// A gesture with directions or a grab picks from its pins
    /// alone; any other runs one action from the catalogue.
    var offersCatalogue: Bool {
        key.input.directions.isEmpty && !key.input.isDrag
    }

    var faces: GestureActionFaces {
        GestureActionFaces(key: key, action: action, catalog: catalog)
    }

    var pins: [SequencePickPin] {
        if key.input.isDrag {
            return ModifierDragAction.allCases.map { grab in
                SequencePickPin(
                    id: grab.rawValue,
                    title: GestureListWords.grab(grab),
                    symbol: ShortcutsReferenceBuilder.grabIcon(grab),
                    picked: action == .grab(grab)
                ) { bind(.grab(grab)) }
            }
        }
        // The directions open through the disclosure alone, never a
        // pinned entry (#3199 ▸ Ruling amendment: directions without
        // a split button).
        return key.input.families.map { family in
            SequencePickPin(
                id: family.rawValue,
                title: GestureListWords.family(family),
                symbol: ShortcutsReferenceBuilder.familyIcon(for: family),
                picked: action == .family(family)
            ) { bind(.family(family)) }
        }
    }

    /// Binds `action` on the row's key; a family folds the arms
    /// back into one. The directions stay as open as they were.
    func bind(_ action: GestureAction) {
        clash = nil
        GestureListEdits.set(
            action,
            at: key,
            in: &model.gestureLayerMap,
            scope: model.gestureScope
        )
    }
}

/// A row's gesture icon (#3199 ▸ Ruling, #3281): the gesture's
/// symbol or custom glyph.
struct GestureIcon: View {
    let input: GestureInput
    nonisolated static let width: CGFloat = 26

    var body: some View {
        // A tap's and a swipe's dots count its fingers (#3281).
        GlyphImage(GestureListWords.symbol(input))
            .imageScale(.medium)
            .foregroundStyle(SettingsTheme.ink2)
            .frame(width: 20, height: 20)
            .frame(width: Self.width)
            .accessibilityHidden(true)
    }
}

extension GestureListRow {
    /// The row's "Applies to" column (#3225): drawn for a bound row
    /// on a page with profiles to reach.
    @ViewBuilder var reachColumn: some View {
        if let reading = reachReading, let action {
            RuleReachControl(
                model: model,
                family: .gesture,
                app: model.gestureReachKey(key),
                subject: GestureListWords.rowName(key),
                reading: reading,
                value: GestureListWords.value(action, on: key.input),
                compact: true
            )
        }
    }

    var reachReading: RuleReachReading? {
        guard model.offersReachColumn, action != nil else { return nil }
        return model.gestureReach(model.gestureReachKey(key))
    }

    /// The trash asks how far a removal reaches only where another
    /// profile holds the row too.
    var sharedReach: RuleReachReading? {
        guard let reading = reachReading, reading.users.count > 1
        else { return nil }
        return reading
    }
}

extension GestureListRow {
    /// Spoken while the row opens a KiwiHub side that is off (#4166).
    var sideOffHint: String? {
        guard case .run(let run)? = action,
            model.core.opensOffKiwiHubSide(run.lua)
        else { return nil }
        return ShortcutGap.sideOff.hint
    }
}
