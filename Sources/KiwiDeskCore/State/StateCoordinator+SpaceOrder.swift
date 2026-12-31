import Foundation

/// The one door that orders the live Spaces (#4530). The live order
/// is itself each Space's place, so nothing is stored beside it: a
/// door states the Spaces it knows, and the rest keep theirs.
extension StateCoordinator {
    /// Puts the Spaces `desired` names in its order. One it does not
    /// name stays behind the Space it stands behind; a held one goes
    /// last. A held one it names takes its place in the list: it is
    /// going home under that name.
    mutating func orderSpaces(_ desired: [SpaceID]) {
        workspaces.arrange(naming: desired, last: Set(heldSpaces.keys))
    }

    /// Moves the held Spaces back behind one made after them.
    mutating func keepHeldLast() {
        orderSpaces(
            workspaces.allSpaces.map(\.id).filter { heldSpaces[$0] == nil }
        )
    }

    /// Moves `id` right behind `neighbor`, or first without one.
    /// Held Spaces stay last, so behind one of them it goes behind
    /// the last other Space.
    mutating func placeSpace(_ id: SpaceID, after neighbor: SpaceID?) {
        var ids = workspaces.allSpaces.map(\.id).filter { $0 != id }
        var neighbor = neighbor
        if let held = neighbor, heldSpaces[held] != nil,
            heldSpaces[id] == nil
        {
            neighbor = ids.last { heldSpaces[$0] == nil }
        }
        let at = neighbor.flatMap { ids.firstIndex(of: $0) }
        ids.insert(id, at: at.map { $0 + 1 } ?? 0)
        orderSpaces(ids)
    }
}
