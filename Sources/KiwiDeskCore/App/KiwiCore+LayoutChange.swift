import Foundation

/// The `layout_change` event (#3989). Every door that changes a
/// layout writes through `setSpaceMode`, which notes the mode it
/// replaces; the settle after the pass announces each Space whose
/// mode moved. No door emits by itself.
extension KiwiCore {
    /// Notes `id`'s mode before its first change since the last
    /// settle, so a reset and a redeclare within one pass cancel;
    /// nil inside where the Space did not exist.
    func noteLayout(of id: SpaceID) {
        guard layoutsNoted[id] == nil else { return }
        layoutsNoted[id] = .some(state.workspaces[id]?.mode)
    }

    /// Sends one `layout_change` per noted Space whose mode differs
    /// from the one noted, in Space order. Stands down while a
    /// config load or a boot runs, each settling once at its tail.
    func settleLayouts() {
        guard !configLoading, !boot.isRunning, !layoutsNoted.isEmpty
        else { return }
        let noted = layoutsNoted
        layoutsNoted = [:]
        for space in state.workspaces.allSpaces {
            guard let before = noted[space.id], before != space.mode
            else { continue }
            emitLayoutChange(space: space)
        }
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
