import Foundation

/// The side of another window's place in the order a window is put
/// on (`move_to_window`, #4528).
public enum NeighborSide: String, Sendable, CaseIterable {
    case before
    case after
}

/// Where `move_to_window` puts a window: beside another, or into the
/// column it stands in (#4619), which only Scrolling has.
public enum NeighborPlace: String, Sendable, CaseIterable {
    case before
    case after
    case joinBefore = "join_before"
    case joinAfter = "join_after"

    var side: NeighborSide {
        switch self {
        case .before, .joinBefore: .before
        case .after, .joinAfter: .after
        }
    }

    var joins: Bool { self == .joinBefore || self == .joinAfter }
}

extension Space {
    /// Puts `window` directly before or after `target` in the order,
    /// a member from its old place or an arrival from none; whether
    /// anything changed. A member keeps the sizes keyed to it, as in
    /// `swap`, save its track's. In a track Space it joins `target`'s
    /// track, never spilling, and before a head it takes the head's
    /// break and weight over. In a Scrolling Space it gets a column of
    /// its own beside `target`'s whole one (#4619; `join` shares it).
    /// A no-op unless `target` is a member.
    @discardableResult
    public mutating func place(
        _ window: WindowID,
        _ side: NeighborSide,
        _ target: WindowID,
        isTiled: (WindowID) -> Bool
    ) -> Bool {
        guard window != target, windows.contains(target) else {
            return false
        }
        let mates = columnMates(of: target).filter { $0 != window }
        let target =
            (side == .before ? mates.first : mates.last) ?? target
        let isMember = windows.contains(window)
        if isMember {
            guard !stands(window, side, target, isTiled: isTiled) else {
                return false
            }
            leaveColumn(window)
            leaveTrack(window, isTiled: isTiled)
            windows.removeAll { $0 == window }
        }
        let isHead =
            trackBreaks.contains(target)
            || windows.first(where: isTiled) == target
        guard let index = windows.firstIndex(of: target) else {
            return false
        }
        windows.insert(window, at: side == .before ? index : index + 1)
        if side == .before, isHead { takeHead(window, from: target) }
        // An arrival keeps the slot, as `insert` does (#1353).
        if isMember {
            releaseScrollSlot()
            endMaximize()
        }
        return true
    }

    /// Whether `window` already stands there: tiled neighbors, with no
    /// track boundary between them and no shared column to leave.
    func stands(
        _ window: WindowID,
        _ side: NeighborSide,
        _ target: WindowID,
        isTiled: (WindowID) -> Bool
    ) -> Bool {
        guard columnMates(of: window) == [window] else { return false }
        let tiled = windows.filter(isTiled)
        guard let from = tiled.firstIndex(of: window),
            let to = tiled.firstIndex(of: target),
            to - from == (side == .before ? 1 : -1)
        else { return false }
        return !trackBreaks.contains(side == .before ? target : window)
    }

    /// The array's first head holds its weight without a break, so it
    /// gets one to hand on.
    private mutating func leaveTrack(
        _ window: WindowID,
        isTiled: (WindowID) -> Bool
    ) {
        guard mode == .track else { return }
        if windows.first(where: isTiled) == window {
            trackBreaks.insert(window)
        }
        // A float heads no track: the break goes to the next tile.
        if let index = windows.firstIndex(of: window) {
            let next = windows[(index + 1)...].first(where: isTiled)
            windows.remove(at: index)
            let end = next.flatMap(windows.firstIndex(of:))
            windows.insert(window, at: end ?? windows.endIndex)
        }
        handTrackBreakToSuccessor(of: window)
    }

    /// A handed break becomes `window`'s own, as in `replace` (#1387);
    /// its width was only lent and goes back to its head (#4236).
    private mutating func takeHead(
        _ window: WindowID,
        from target: WindowID
    ) {
        if trackBreaks.remove(target) != nil { trackBreaks.insert(window) }
        let weight = trackWeights.removeValue(forKey: target)
        guard handedBreaks.remove(target) == nil else { return }
        if let weight { trackWeights[window] = weight }
    }
}
