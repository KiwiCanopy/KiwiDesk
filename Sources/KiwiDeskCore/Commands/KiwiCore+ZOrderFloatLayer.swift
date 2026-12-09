import ApplicationServices
import CoreGraphics
import Foundation

extension KiwiCore {
    /// The plane the float layer is lifted over on `space`: its
    /// tiled members that are not EFFECTIVE floats (#1286). A
    /// floating-mode space places nothing, so it has no plane and
    /// the switch-time raise lifts nothing over its members — the
    /// per-focus arm (`raiseFloatsAbove`) stands down the same way.
    /// The sequence still runs over the flag and sticky targets,
    /// and with no floor its one remaining assertion is #418's id
    /// order among them (`raiseFloor`'s "floats keep their order
    /// among themselves"): a lower-id float put in front of a
    /// higher-id one is re-stacked on a switch, as on every space.
    func floatRaiseFloor(
        of space: Space,
        excluding focused: WindowID?
    ) -> [WindowID] {
        Self.raiseFloor(
            tiled: state.effectiveTiledMembers(of: space).filter {
                !EffectiveFloat.applies(
                    isFloating: state.windows[$0]?.isFloating == true,
                    mode: state.placementMode(of: space)
                )
            },
            excluding: focused
        )
    }

    /// The ids of the windows that belong ABOVE the tiled plane:
    /// the active space's floating windows plus every floating
    /// sticky window (visible on all spaces, never stashed). The
    /// gate is `isFloating`, never `isSticky` alone — a tiled-sticky
    /// window is a real layout participant (#414 v2) and stays on
    /// the tiled plane. Sorted by id so overlapping floats keep a
    /// stable order across passes, a maximized float first (#3036).
    ///
    /// **Known residue, mixed CGWindow layers (#684).** A float
    /// may sit at layer 0 (a normal window the user floated) or
    /// above it (`FloatDetection` floats a panel *because* its
    /// layer is non-zero). The compositor keeps a raised-layer
    /// window above every layer-0 one no matter what is raised, so
    /// whenever this array order asks for a layer-0 float in FRONT
    /// of a raised-layer one, that pairing cannot be reached: the
    /// sequence issues one raise that cannot verify and spends
    /// `ZOrderDrain.landingLimit` finding out. Bounded, once per
    /// float raise, and only in that mixed configuration — and the
    /// stacking is still correct, because the raised-layer float
    /// is above where the user needs it either way.
    ///
    /// Fixing it properly means ordering the desired sequence by
    /// layer, which needs the layer at this call site: it is NOT
    /// `isTransientOverlay` (that flag also covers layer-0
    /// dialogs, #300/#671), so it costs either a per-window
    /// WindowServer query here or a layer-carrying stacking read
    /// threaded into the drain. Deferred rather than guessed.
    func floatLayerTargets() -> [WindowID] {
        var targets: [WindowID] = []
        if let space = activeSpace {
            targets = space.windows.filter {
                state.windows[$0]?.isFloating == true
            }
        }
        for window in state.windows.all
            .sorted(by: { $0.id.raw < $1.id.raw })
        where window.isSticky && window.isFloating
            && !targets.contains(window.id)
        {
            targets.append(window.id)
        }
        return maximizedFloatLowest(targets)
    }

    /// `targets` with `space`'s maximized float (the active
    /// Space's by default) raised first, so it sits under every
    /// other float while focus is on one of them and cannot bury a
    /// dialog (#3036); the hand-back raises it again while it holds
    /// focus.
    private func maximizedFloatLowest(
        _ targets: [WindowID],
        of space: Space? = nil
    ) -> [WindowID] {
        guard let space = space ?? activeSpace,
            let maximized = state.maximizedFloat(of: space),
            let index = targets.firstIndex(of: maximized)
        else { return targets }
        var ordered = targets
        ordered.remove(at: index)
        return [maximized] + ordered
    }

    /// The targets the float raise lifts, and the floats that hold
    /// off the empty-switch yield (#2850): `floatLayerTargets` less
    /// a window the WindowServer draws at no visible size (#2840).
    /// `floatLayerTargets` stays a pure state filter and owns no
    /// visibility; this reads it live, per raise, through the
    /// watch's one bounds seam, never a fact kept at adoption.
    func drawnFloatTargets() -> [WindowID] {
        floatLayerTargets().filter(floatIsDrawn)
    }

    /// The Spaces shown beside the active one — in another area or
    /// on another screen — by id, each on a screen showing a user
    /// Desktop: a raise on a full-screen Space's screen would switch
    /// its Desktop (#1345).
    func shownFloatSpaces() -> [Space] {
        let active = state.workspaces.activeSpace
        return state.workspaces.visibleSpaces
            .filter { $0 != active }
            .filter { id in
                state.workspaces.display(of: id)
                    .map(screenShowsUserSpace(on:)) ?? false
            }
            .sorted { $0.raw < $1.raw }
            .compactMap { state.workspaces[$0] }
    }

    /// One lane per shown Space whose drawn floats have a plane:
    /// they are raised over that Space's own tiles alone, so a
    /// Space's stash restore, which cannot re-order, never leaves
    /// one buried (#3826). Sticky floats ride the main targets. The
    /// floor leaves out `focused` and the key window through
    /// `raiseFloor`, the one exemption rule.
    func shownFloatLanes(excluding focused: WindowID?) -> [RaiseLane] {
        let key = state.workspaces.lastFocused
        return shownFloatSpaces().compactMap { space in
            let floats = space.windows.filter {
                guard let window = state.windows[$0] else { return false }
                return window.isFloating && !window.isSticky
            }
            let pairs = maximizedFloatLowest(floats, of: space)
                .filter(floatIsDrawn)
                .compactMap { id in
                    eventLoop.element(for: id).map { (id, $0) }
                }
            let floor = Self.raiseFloor(
                tiled: floatRaiseFloor(of: space, excluding: focused),
                excluding: key
            )
            guard !pairs.isEmpty, !floor.isEmpty else { return nil }
            return RaiseLane(pairs: pairs, floor: floor)
        }
    }

    /// Whether a shown Space beside the active one holds a
    /// non-sticky float: a pure state read, so a focus report's gate
    /// pays no WindowServer read before the raise is coalesced.
    func shownSpacesHoldFloat() -> Bool {
        let active = state.workspaces.activeSpace
        return state.workspaces.visibleSpaces.contains { id in
            id != active
                && (state.workspaces[id]?.windows ?? []).contains {
                    guard let window = state.windows[$0] else {
                        return false
                    }
                    return window.isFloating && !window.isSticky
                }
        }
    }

    /// Whether the WindowServer draws `id` at a visible size.
    func floatIsDrawn(_ id: WindowID) -> Bool {
        FloatDetection.drawsVisibly(
            bounds: windowServer.readWindowBounds(id)
        )
    }
}

/// One lane of raise targets and the plane they clear, the
/// main-actor twin of `ZOrderDrain.Lane` carrying elements (#3826).
struct RaiseLane {
    let pairs: [(WindowID, AXUIElement)]
    let floor: [WindowID]
}
