import Foundation

/// A Space renamed while it is live (#4362): the row takes its new id
/// with its windows, stores, area and place in the order, so a rename
/// never drops the Space and makes another.
extension KiwiCore {
    /// Renames every live Space `names` maps, old id to new, at once,
    /// so a swap or a chain is no collision. A Space already live
    /// under a new name was deleted in the same write, so its windows
    /// join the renamed one.
    /// `sparing` lists the Desktops whose memory keeps the old name.
    func renameLiveSpaces(
        _ names: [SpaceID: SpaceID],
        sparing desktops: Set<DesktopKey> = []
    ) {
        renameHeldHomes(names)
        profiles.renameSessionPins(names)
        let moves = names.filter {
            $0.key != $0.value && state.workspaces[$0.key] != nil
                && state.heldSpaces[$0.key] == nil
        }.sorted { $0.key.raw < $1.key.raw }
        guard !moves.isEmpty else { return }
        let renamed = Dictionary(uniqueKeysWithValues: moves)
        let order = state.workspaces.allSpaces.map {
            renamed[$0.id] ?? $0.id
        }
        // The rename rewrites the shortcuts itself.
        let owed = state.owedShortcutDrops
        var parked: [(SpaceID, SpaceID)] = []
        for (at, move) in moves.enumerated()
        where renamed[move.value] != nil {
            let aside = SpaceID("\u{1F}\(at)")
            renameLiveSpace(move.key, to: aside, sparing: desktops)
            parked.append((aside, move.value))
        }
        for move in moves where renamed[move.value] == nil {
            renameLiveSpace(move.key, to: move.value, sparing: desktops)
        }
        for (aside, name) in parked {
            renameLiveSpace(aside, to: name, sparing: desktops)
        }
        state.owedShortcutDrops = owed
        state.orderSpaces(order)
    }

    private func renameLiveSpace(
        _ old: SpaceID,
        to new: SpaceID,
        sparing desktops: Set<DesktopKey>
    ) {
        var focus = heldFocusTrackers()
        if state.workspaces[new] != nil {
            forwardWindows(of: new, to: old)
        }
        let area = state.workspaces.placement(of: old)
        let isShown = state.workspaces.visibleSpaces.contains(old)
        let isActive = state.workspaces.activeSpace == old
        let row = state.workspaces[old]
        moveMembers(of: old, to: new, under: liveArrangement)
        // The same Space still, so what a renumber drops stands.
        state.workspaces.withSpace(new) {
            $0.scrollRest = row?.scrollRest
            $0.maximized = row?.maximized
        }
        focus.spaceFocus[new] = focus.spaceFocus[old]
        if let area { state.workspaces.assign(new, to: area) }
        // Ahead of the drop, which would show another Space.
        if isActive {
            state.workspaces.activate(new)
        } else if isShown, let area {
            state.workspaces.show(new, on: area)
        }
        spacePins[new] = spacePins[old]
        if fallbackSpace == old { fallbackSpace = new }
        if initDeclaredSpaces.remove(old) != nil {
            initDeclaredSpaces.insert(new)
        }
        if state.temporaryArmed.contains(old) {
            state.temporaryArmed.insert(new)
        }
        renameHealSeed(old, to: new)
        renameDesktopSpaces(old, to: new, sparing: desktops)
        forwardWindows(of: old, to: new)
        focus.restore(into: &state.workspaces)
    }
}
