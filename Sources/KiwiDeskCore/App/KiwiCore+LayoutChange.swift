import Foundation

/// What `layout_change` last said of each Space, and the holds on it.
struct AnnouncedLayouts {
    /// A deleted Space keeps its entry, so a namesake is told apart
    /// from it.
    var modes: [SpaceID: LayoutMode] = [:]
    var holds = 0
}

/// The `layout_change` event (#3989). Whatever door writes a mode,
/// the pass after it settles here; no door emits by itself.
extension KiwiCore {
    /// Sends one `layout_change` per live Space whose mode differs
    /// from the one last announced, `bsp` for one never announced.
    /// Stands down while held and while a config load or a boot
    /// runs, each settling once at its tail.
    func settleLayouts() {
        guard !configLoading, !boot.isRunning,
            announcedLayouts.holds == 0
        else { return }
        for id in state.workspaces.allSpaces.map(\.id) {
            // Read live: a Lua hook on an earlier event may have
            // changed this one, and announced it.
            guard let space = state.workspaces[id],
                space.mode != announcedLayouts.modes[id] ?? .bsp
            else { continue }
            announcedLayouts.modes[id] = space.mode
            emitLayoutChange(space: space)
        }
    }

    /// Holds the settle through a door that reloads the config and
    /// then applies the modes itself. Nests; pair it with a deferred
    /// `releaseLayoutSettle`.
    func holdLayoutSettle() { announcedLayouts.holds += 1 }

    func releaseLayoutSettle() {
        announcedLayouts.holds -= 1
        settleLayouts()
    }

    private func emitLayoutChange(space: Space) {
        bus.emit(
            .layoutChange,
            data: .object([
                "space_id": .string(space.id.raw),
                "mode": .string(space.mode.rawValue),
            ]),
            luaArgs: [
                .string(space.id.raw),
                .string(space.mode.rawValue),
            ]
        )
    }
}
