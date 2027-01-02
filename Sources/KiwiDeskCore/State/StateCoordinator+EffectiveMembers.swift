import CoreGraphics
import Foundation

// Sticky windows belong to one home space; presence on other spaces is derived
// (#414, #415).

extension StateCoordinator {
    /// Ordered tiled members a space owns (`space.windows` minus floating and
    /// native-fullscreen, #414 v2). Fullscreen keeps its slot but leaves
    /// tiling until return (#670, `FullscreenStateTests`).
    public func localTiledMembers(
        of space: Space
    ) -> [WindowID] {
        space.windows.filter { id in
            guard let window = windows[id] else { return false }
            return !window.isFloating && !window.isFullscreen
        }
    }

    /// The quit gather's members, floats included (#1864): every
    /// one the grid can place — not a fullscreen window, on its own
    /// macOS Space (#670), nor a transient overlay or a sizeless
    /// window.
    public func gatherMembers(of space: Space) -> [WindowID] {
        space.windows.filter { id in
            guard let window = windows[id] else { return false }
            return !window.isFullscreen && !window.isTransientOverlay
                && window.frame.size != .zero
        }
    }

    /// Ordered tiled members for layout, navigation, and z-order (#415).
    /// Injects tiled-sticky travelers on active space at home-derived indices
    /// (#414 v2, #445).
    public func effectiveTiledMembers(
        of space: Space
    ) -> [WindowID] {
        // Local sticky rendering elsewhere drops from local layout (#445).
        var members = localTiledMembers(of: space).filter { id in
            guard let window = windows[id], window.isSticky
            else { return true }
            return stickyRenderSpace(of: window) == space.id
        }
        // Offset by already-placed travelers to preserve ascending order.
        var next = 0
        for (placed, traveler)
            in tiledStickyTravelers(into: space).enumerated()
        {
            // Never between two windows that share a column (#4619).
            let slot = ColumnID.slot(
                min(traveler.homeIndex + placed, members.count),
                in: members,
                column: nil,
                labels: space.sharedColumns,
                side: .after
            )
            members.insert(traveler.id, at: max(slot, next))
            next = max(slot, next) + 1
        }
        return members
    }

    /// The single space a sticky window renders on currently (#445).
    /// Global follows the focused space; display follows the space
    /// its home space's own area shows (#3517).
    ///
    /// The focused space is DERIVED here rather than taken as an
    /// argument (#1225). Every caller wanted the one active space,
    /// and a caller that passed something else was not configuring
    /// this predicate — it was lying to it: #1214 handed each
    /// display's own shown space in, so every screen's bar was
    /// told a global sticky rendered on it.
    func stickyRenderSpace(of window: ManagedWindow) -> SpaceID? {
        switch window.stickyScope {
        case .none:
            return nil
        case .global:
            return workspaces.activeSpace
        case .display:
            guard let area = homeArea(of: window.id) else {
                return workspaces.activeSpace
            }
            return workspaces.activeSpace(on: area)
        }
    }

    /// The Space a window draws on: a sticky one's render Space,
    /// else its own — the one reading of "where the window is"
    /// that a frame, a floor or a float verdict asks (#1217, #2492).
    func renderSpace(of window: ManagedWindow) -> SpaceID? {
        stickyRenderSpace(of: window) ?? workspaces.space(of: window.id)
    }

    /// Display assigned to a window's home space (#445); the move
    /// guard's screen half. `homeArea(of:)` below is the area the
    /// render, the stash exemption and the guard share, so they
    /// cannot drift (#3517).
    func homeDisplay(of window: WindowID) -> DisplayID? {
        workspaces.space(of: window)
            .flatMap { workspaces.display(of: $0) }
    }

    /// The area a window's home space lays out in — a screen's one
    /// area where it is not split (#3517): what a screen-sticky
    /// window renders in, is exempt from the stash in and moves
    /// out of.
    func homeArea(of window: WindowID) -> PlacementID? {
        workspaces.space(of: window)
            .flatMap { workspaces.placement(of: $0) }
    }

    /// Whether the stash parks `window` while `space` is not shown —
    /// the one per-window park verdict: a fullscreen window is on its
    /// own Desktop (#670) and a sticky one may be exempt (#445).
    /// It answers as if `space` were hidden: whether it is shown is
    /// each asker's own input to pair with it, as the pointer's drag
    /// exemption is the engine's.
    func parksOnInactive(
        _ window: ManagedWindow,
        in space: SpaceID
    ) -> Bool {
        !window.isFullscreen
            && !stickyExemptFromStash(window, onSpace: space)
    }

    /// Whether sticky window is exempt from inactive stash on `space`
    /// (#414, #445).
    func stickyExemptFromStash(
        _ window: ManagedWindow,
        onSpace space: SpaceID
    ) -> Bool {
        switch window.stickyScope {
        case .none:
            return false
        case .global:
            return true
        case .display:
            // Its home area, as it renders (#3517).
            guard let home = homeArea(of: window.id) else { return true }
            return workspaces.placement(of: space) == home
        }
    }

    /// The window a focus-driven surface should treat as focused
    /// on `space` (#431, #416, #292). Normally `space.focused`,
    /// except when a sticky traveler is frontmost and can never BE
    /// that slot (the membership guard keeps `space.focused` off
    /// it). `lastFocused` is GLOBAL, so the anchor yields the
    /// traveler until a real member is next focused — an inactive
    /// space injects none and always yields its own focus.
    public func focusAnchor(
        of space: Space,
        tiled: [WindowID]
    ) -> WindowID? {
        guard let last = workspaces.lastFocused,
            !space.windows.contains(last)
        else { return space.focused }
        if anchorVisitors(of: space, tiled: tiled).contains(last) {
            return last
        }
        return space.focused
    }

    /// The windows homed elsewhere that `focusAnchor` may yield for
    /// `space` — tiled travelers, then floating sticky visitors. A
    /// surface drawing the anchor takes this set, so every anchor it
    /// can be handed has a slot (#2259).
    public func anchorVisitors(
        of space: Space,
        tiled: [WindowID]
    ) -> [WindowID] {
        tiled.filter { !space.windows.contains($0) }
            + floatingStickyVisitors(of: space)
    }

    /// Variant of `focusAnchor` computing its own `tiled` list (#416).
    public func focusAnchor(of space: Space) -> WindowID? {
        focusAnchor(
            of: space,
            tiled: effectiveTiledMembers(of: space)
        )
    }

    /// Space Bar membership including injected travelers and pruned stickies
    /// (#414 v2, #488, #445). Fullscreen stickies stay home (#670).
    public func effectiveMembers(
        of space: Space
    ) -> [WindowID] {
        let injected = effectiveTiledMembers(of: space)
        var result: [WindowID] = []
        var next = 0
        for id in space.windows {
            // Fullscreen first (#670), BEFORE the sticky skip:
            // absent from `injected`, the tiled cursor below would
            // drain past it and duplicate every later member, and
            // a fullscreen sticky travels nowhere — its one glyph
            // stays home.
            if let window = windows[id], window.isFullscreen {
                result.append(id)
                continue
            }
            if let window = windows[id], window.isSticky,
                stickyRenderSpace(of: window) != space.id
            {
                continue
            }
            guard windows[id]?.isFloating == false else {
                result.append(id)
                continue
            }
            while next < injected.count, injected[next] != id {
                result.append(injected[next])
                next += 1
            }
            result.append(id)
            if next < injected.count { next += 1 }
        }
        result.append(contentsOf: injected[next...])
        let floating = floatingStickyVisitors(of: space).filter {
            windows[$0]?.isFullscreen == false
        }
        return result + floating
    }

    /// Floating sticky windows homed elsewhere that render on `space`,
    /// by id (#2259). Fullscreen ones stay in; a reader keeping them
    /// home (#670) drops them itself.
    public func floatingStickyVisitors(of space: Space) -> [WindowID] {
        windows.all
            .filter {
                $0.isSticky && $0.isFloating
                    && !space.windows.contains($0.id)
                    && stickyRenderSpace(of: $0) == space.id
            }
            .map(\.id)
            .sorted { $0.raw < $1.raw }
    }

    /// Tiled-sticky windows homed elsewhere with derived home index (#670).
    private func tiledStickyTravelers(
        into space: Space
    ) -> [(id: WindowID, homeIndex: Int)] {
        windows.all
            .filter {
                $0.isSticky && !$0.isFloating && !$0.isFullscreen
                    && !space.windows.contains($0.id)
                    && stickyRenderSpace(of: $0) == space.id
            }
            .compactMap { window -> (WindowID, Int)? in
                guard
                    let homeID = workspaces.space(of: window.id),
                    let home = workspaces[homeID],
                    let index = localTiledMembers(of: home)
                        .firstIndex(of: window.id)
                else { return nil }
                return (window.id, index)
            }
            .sorted { ($0.1, $0.0.raw) < ($1.1, $1.0.raw) }
    }
}
