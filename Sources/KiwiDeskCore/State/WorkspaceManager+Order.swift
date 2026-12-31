import Foundation

/// The Space order's merge and the cross-Space window
/// trade, split from `WorkspaceManager` at the §2.1 ceiling.
extension WorkspaceManager {
    /// Puts the Spaces `desired` names in its order. One it does not
    /// name stays behind the Space it stands behind, or first where
    /// it stood ahead of every named one, and those in `last` go
    /// behind all others. `StateCoordinator.orderSpaces` is the one
    /// caller: it knows which are held (#4530).
    mutating func arrange(
        naming desired: [SpaceID],
        last: Set<SpaceID>
    ) {
        let live = Set(order)
        var named: Set<SpaceID> = []
        let listed = desired.filter {
            live.contains($0) && named.insert($0).inserted
        }
        let tail = order.filter {
            last.contains($0) && !named.contains($0)
        }
        var lead: [SpaceID] = []
        var behind: [SpaceID: [SpaceID]] = [:]
        var anchor: SpaceID?
        for id in order where !tail.contains(id) {
            if named.contains(id) {
                anchor = id
            } else if let anchor {
                behind[anchor, default: []].append(id)
            } else {
                lead.append(id)
            }
        }
        order = lead + listed.flatMap { [$0] + (behind[$0] ?? []) } + tail
    }
}

extension WorkspaceManager {
    /// Trades two windows filed in different Spaces, each taking
    /// the other's slot (#2509). Nothing where either is unfiled
    /// or both share a Space — that is `Space.swap`'s.
    public mutating func trade(_ a: WindowID, _ b: WindowID) {
        guard let from = space(of: a), let to = space(of: b),
            from != to
        else { return }
        withSpace(from) { $0.replace(a, with: b) }
        withSpace(to) { $0.replace(b, with: a) }
    }
}
