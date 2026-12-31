import Foundation

/// The Space order a Lua-owned config states (#3625): the order
/// in which its `init.lua` run first references each Space.
extension KiwiCore {
    /// The ids `ensureSpace` is handed while `body` runs, once
    /// each, in first-reference order — the braces are the window,
    /// so the script's asks can never be read after a later
    /// ensurer's. A run ledger rather than a before/after diff of
    /// the space set: a reload's `create_space` of a live space
    /// changes nothing a diff could see (#1509).
    func recordingSpaceReferences(
        _ body: () -> Void
    ) -> [SpaceID] {
        state.workspaces.referenced = []
        body()
        return state.workspaces.referenced
    }

    /// Puts the live Spaces in `declared` order on every load of a
    /// Lua-owned config, cold boot and reload alike; a Space the
    /// run never named — temporary, CLI-created — stays behind the
    /// Space it stands behind (#4530), and a held one goes last. An
    /// active profile's order is applied after this and wins.
    func applyLuaSpaceOrder(_ declared: [SpaceID]) {
        orderLoadedSpaces(declared)
    }

    /// Orders the Spaces a config load names. One another source
    /// brought ahead of them, the placeholder or `init.lua`'s beside
    /// a sidecar, has no place yet, so it goes behind them.
    func orderLoadedSpaces(_ named: [SpaceID]) {
        let others = state.workspaces.allSpaces.map(\.id).filter {
            !named.contains($0) && state.heldSpaces[$0] == nil
                && ($0 == state.placeholderSpace
                    || initDeclaredSpaces.contains($0))
        }
        state.orderSpaces(named + others)
    }

    /// Orders the Spaces an arrangement names as it applies. The
    /// `first` of a session finds only what the config load seeded,
    /// which has no place of its own, so it goes behind them.
    func orderAppliedSpaces(_ named: [SpaceID], first: Bool) {
        let seeded = state.workspaces.allSpaces.map(\.id).filter {
            first && !named.contains($0) && state.heldSpaces[$0] == nil
        }
        state.orderSpaces(named + seeded)
    }
}
