import CoreGraphics
import KiwiDeskCore

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What Core answers a drop, on the rig's desk.
extension SpaceOverviewRig {
    func landing(
        _ id: WindowID,
        _ slot: KiwiCore.OverviewSlot?,
        _ target: SpaceID
    ) -> KiwiCore.OverviewLanding {
        if let refusal { return .refused(refusal) }
        guard let home = desk.joined().first(where: { holds($0, id) }) else {
            return .gone
        }
        let isFloating = home.floats.contains(id.raw)
        guard home.id == target else {
            return slot == nil || isFloating ? .inSpace : .beside
        }
        guard slot != nil, !isFloating else { return .stays }
        let before = desk
        defer { desk = before }
        place([id], slot, target)
        return desk.joined().first { $0.id == target }?.windows
            == home.windows ? .stays : .beside
    }

    private func holds(_ space: Space, _ id: WindowID) -> Bool {
        (space.windows + space.floats).contains(id.raw)
    }

    func preview(
        _ ids: [WindowID],
        _ slot: KiwiCore.OverviewSlot?,
        _ target: SpaceID,
        _ focus: WindowID?
    ) -> SpaceDesk? {
        previews += 1
        guard hasEdges else { return nil }
        let before = desk
        defer { desk = before }
        place(ids, slot, target)
        return picture(of: target, focusing: focus)
    }

    func drop(
        _ ids: [WindowID],
        _ slot: KiwiCore.OverviewSlot?,
        _ target: SpaceID
    ) -> [KiwiCore.OverviewDropFailure] {
        drops.append((ids.map(\.raw), slot))
        moves += ids.map { ($0, target) }
        place(ids, slot, target)
        return []
    }

    /// Both take each other's place, as Core's swap has them.
    func trade(_ one: WindowID, _ other: WindowID) {
        for screen in desk.indices {
            for space in desk[screen].indices {
                desk[screen][space].windows = desk[screen][space].windows
                    .map { raw in
                        raw == one.raw
                            ? other.raw : raw == other.raw ? one.raw : raw
                    }
            }
        }
    }

    private func place(
        _ ids: [WindowID],
        _ slot: KiwiCore.OverviewSlot?,
        _ target: SpaceID
    ) {
        var next = slot
        for id in ids {
            let isFloating = desk.joined().contains {
                $0.floats.contains(id.raw)
            }
            for screen in desk.indices {
                for space in desk[screen].indices {
                    desk[screen][space].windows.removeAll { $0 == id.raw }
                    desk[screen][space].floats.removeAll { $0 == id.raw }
                    guard desk[screen][space].id == target else { continue }
                    if isFloating {
                        desk[screen][space].floats.append(id.raw)
                        continue
                    }
                    if desk[screen][space].hidesArrivals
                        || hides.contains(id.raw)
                    {
                        desk[screen][space].hidden.append(id.raw)
                        continue
                    }
                    let row = desk[screen][space].windows
                    let at = next.flatMap { next in
                        row.firstIndex(of: next.target.raw)
                            .map { next.side == .before ? $0 : $0 + 1 }
                    }
                    desk[screen][space].windows
                        .insert(id.raw, at: at ?? row.count)
                }
            }
            if !isFloating { next = .init(id, .after) }
        }
    }
}
