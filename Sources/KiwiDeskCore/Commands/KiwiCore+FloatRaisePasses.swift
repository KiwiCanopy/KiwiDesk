import ApplicationServices
import Foundation

/// The passes of one float raise (#3826): each float rides at
/// most one, the Space it renders on naming it, and is judged against that
/// Space's tiles alone. A float over two areas stays its own Space's,
/// never placed by geometry.
extension KiwiCore {
    /// The shown Spaces' passes by id, then the active Space's, so
    /// the focused area ends on top. `focused` rides the active pass.
    func floatRaisePasses(excluding focused: WindowID?) -> [RaisePass] {
        // A door that already moved the focus raised its window ahead
        // of these passes; until that lands, the old key tile in a
        // floor beats every quiet raise (#2985).
        let front = focused.flatMap {
            $0 == state.workspaces.lastFocused ? $0 : nil
        }
        var passes = shownFloatSpaces().compactMap { space in
            floatRaisePass(
                over: shownFloatFloor(of: space, excluding: focused),
                raising: shownFloats(of: space).filter { $0 != focused },
                front: front
            )
        }
        // A shown Space with no plane, as in floating mode (#1286) or
        // under its own key tile, lifts nothing; the active one still
        // keeps its floats' order.
        passes.removeAll { $0.floor.isEmpty }
        guard let space = activeSpace else { return passes }
        let active = floatRaisePass(
            over: floatRaiseFloor(of: space, excluding: focused),
            raising: floatLayerTargets().filter {
                $0 == focused || rendersFloat($0, on: space)
            }
        )
        return passes + [active].compactMap { $0 }
    }

    /// A pass over the drawn floats the AX can reach, or nil.
    private func floatRaisePass(
        over floor: [WindowID],
        raising floats: [WindowID],
        front: WindowID? = nil
    ) -> RaisePass? {
        let pairs = floats.filter(floatIsDrawn).compactMap { id in
            eventLoop.element(for: id).map { (id, $0) }
        }
        guard !pairs.isEmpty else { return nil }
        return RaisePass(pairs: pairs, floor: floor, front: front)
    }

    /// The floats drawn on a shown `space`, sticky ones last by id,
    /// its maximized one lowest (#3036).
    private func shownFloats(of space: Space) -> [WindowID] {
        let sticky = state.windows.all.filter(\.isSticky).map(\.id)
            .sorted { $0.raw < $1.raw }
        let members = space.windows.filter { !sticky.contains($0) }
        return maximizedFloatLowest(
            (members + sticky).filter { rendersFloat($0, on: space) },
            of: space
        )
    }

    func rendersFloat(_ id: WindowID, on space: Space) -> Bool {
        guard let window = state.windows[id] else { return false }
        return window.isFloating
            && state.renderSpace(of: window) == space.id
    }

    /// `space`'s plane less the key window, which no quiet raise
    /// clears, through `raiseFloor`, the one exemption rule.
    private func shownFloatFloor(
        of space: Space,
        excluding focused: WindowID?
    ) -> [WindowID] {
        Self.raiseFloor(
            tiled: floatRaiseFloor(of: space, excluding: focused),
            excluding: state.workspaces.lastFocused
        )
    }

    /// Whether `key` is a shown Space's tile that `focused` takes the
    /// key from: that Space's floats may still stand under it, since
    /// no raise clears the key window, so leaving it owes them one.
    func keyLeavingOwesFloatRaise(
        _ key: WindowID?,
        to focused: WindowID
    ) -> Bool {
        guard let key, key != focused else { return false }
        return shownFloatSpaces().contains { space in
            floatRaiseFloor(of: space, excluding: focused).contains(key)
                && shownFloats(of: space).contains(where: floatIsDrawn)
        }
    }

    /// Whether a shown Space beside the active one draws a float,
    /// sticky ones included: `shownSpacesHoldFloat` at raise time,
    /// where the WindowServer read is paid anyway.
    func shownSpacesDrawFloat() -> Bool {
        shownFloatSpaces().contains { space in
            shownFloats(of: space).contains(where: floatIsDrawn)
        }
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

    /// Whether a shown Space beside the active one holds a
    /// non-sticky float: a pure state read, so a focus report's gate
    /// pays no WindowServer read before the raise is coalesced. A
    /// sticky one is `floatLayerTargets`'.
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
}
