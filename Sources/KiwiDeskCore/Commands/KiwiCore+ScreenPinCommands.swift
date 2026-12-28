import Foundation

/// `unpin_space` and `renumber_screen` (#4360). Both are session
/// overrides, as `pin_space_to_display` is: `save_profile` stores
/// them, and a reload or a profile load brings the stored ones back.
extension KiwiCore {
    /// CLI only (`cliOnly`): a swap in `init.lua` naming a screen by
    /// its number would flip back on every reload.
    nonisolated public static let renumberScreenCommand =
        "renumber_screen"

    /// `unpin_space(space)`: the Space follows the main screen again,
    /// whether its pin names a connected screen, a missing one, or
    /// one held until a screen is known (#3631). No pin is no error.
    func unpinSpace(_ args: [JSONValue]) -> CommandResponse {
        guard let raw = args.first?.stringValue, !raw.isEmpty else {
            return .fail("expected space id")
        }
        let space = SpaceID(raw)
        let held = heldScreenCalls.contains { $0.pinnedSpace == space }
        guard held || state.workspaces[space] != nil else {
            return .fail("unknown space")
        }
        heldScreenCalls.removeAll { $0.pinnedSpace == space }
        guard spacePins.removeValue(forKey: space) != nil else {
            return .ok()
        }
        // The unpinned Space alone (#3578), as a pin places it.
        resolveSpaceDisplays(of: [space])
        retile(pass: .apply)
        emitSpaceChange()
        return .ok()
    }

    /// `renumber_screen(display, number)`: the screen holding
    /// `number` takes this one's. Pins and per-screen values follow
    /// their NUMBER, as at a Settings Save (#3647).
    func renumberScreen(_ args: [JSONValue]) -> CommandResponse {
        guard let id = resolveDisplayArg(args.first),
            let display = state.workspaces.allDisplays.first(where: {
                $0.id == id
            })
        else {
            return .fail("expected display index or name")
        }
        let order = liveScreenOrder
        guard let number = args.count > 1 ? args[1].intValue : nil,
            let next = order.renumbering(display.fingerprint, to: number)
        else {
            return .fail(
                "expected a screen number from 1 to "
                    + "\(order.fingerprints.count)"
            )
        }
        guard next != order else { return .ok() }
        guard fits(next) else {
            return .fail(
                "a screen is too small for the areas of its new number"
            )
        }
        let stored = storedPins()
        profiles.setSessionScreenOrder(next, for: profiles.currentName)
        // A pin no number stores — a temporary or held Space's, or a
        // missing screen's — keeps its screen.
        let unnumbered = spacePins.keys.filter { stored[$0] == nil }
        let before = spacePins
        spacePins = keepingPins(
            of: Set(unnumbered),
            over: runtimePins(stored)
        )
        syncAreaSplits()
        // The Spaces whose pin moved alone, so another's hand move
        // holds (#3578).
        resolveSpaceDisplays(
            of: state.workspaces.allSpaces.map(\.id).filter {
                spacePins[$0] != before[$0]
            }
        )
        retile(pass: .apply)
        emitSpaceChange()
        settingsLink.onProfilesChanged(.listed)
        return .ok()
    }

    /// Whether every screen draws the split its number has in `order`
    /// — asked only where some order lets them all, so a renumber
    /// never locks (#3647 ▸ no-fit ruling), as Settings greys it.
    private func fits(_ order: ScreenOrder) -> Bool {
        let shares = tiler.settings.displayAreas
        let floors = tiler.settings.areaFloors
        return order.fits(shares, floors: floors)
            || !order.anyFits(shares, floors: floors)
    }
}
