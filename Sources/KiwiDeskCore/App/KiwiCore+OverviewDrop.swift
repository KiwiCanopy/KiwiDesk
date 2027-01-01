import Foundation

/// Dropping windows on another one in the Space overview (#4528):
/// next to it, through `move_to_window`, or as a swap. The pure asks
/// answer beforehand what the drop then does.
extension KiwiCore {
    /// One window a drop left where it was; no reason where only the
    /// verb refused.
    public struct OverviewDropFailure: Sendable, Equatable {
        public let window: WindowID
        public let reason: OverviewMoveRefusal?
    }

    /// Where a dropped window goes.
    public enum OverviewLanding: Sendable, Equatable {
        /// Directly next to the target, on the side asked for.
        case beside
        /// Into the Space, where its layout puts it: a float, or a
        /// target outside that Space's order.
        case inSpace
        /// It is there already.
        case stays
        case refused(OverviewMoveRefusal)
        /// Not known any more: it closed meanwhile.
        case gone
    }

    /// Where `window` goes on a drop on `side` of `target`, which the
    /// user sees in `space`; asked now, and it cues nothing.
    public func overviewLanding(
        _ window: WindowID,
        beside target: WindowID,
        _ side: NeighborSide,
        in space: SpaceID
    ) -> OverviewLanding {
        guard window != target else { return .stays }
        let isHome = state.workspaces.space(of: window) == space
        let ordered = hasPlace(window, beside: target, in: space)
        switch overviewMoveRefusal(window, into: space, follow: false) {
        case .alreadyIn?: break
        // Within its own Space it only reorders.
        case .sticky? where isHome && ordered: break
        case let refusal?: return .refused(refusal)
        case nil:
            guard state.windows[window] != nil else { return .gone }
        }
        guard isHome else { return ordered ? .beside : .inSpace }
        let stands = state.workspaces[space]?
            .stands(window, side, target, isTiled: tilesInOrder)
        return ordered && stands == false ? .beside : .stays
    }

    /// Puts `windows` next to `target` in `space`, in their order, as
    /// one undo step. One that cannot go stays and the others go;
    /// `follow` goes to the first of those.
    public func overviewDrop(
        _ windows: [WindowID],
        beside target: WindowID,
        _ side: NeighborSide,
        in space: SpaceID,
        follow: Bool
    ) -> [OverviewDropFailure] {
        let failures = windows.compactMap { id -> OverviewDropFailure? in
            switch overviewLanding(id, beside: target, side, in: space) {
            case .refused(let reason): .init(window: id, reason: reason)
            case .gone: .init(window: id, reason: nil)
            case .beside, .inSpace, .stays: nil
            }
        }
        let staying = Set(failures.map(\.window))
        let going = windows.filter { $0 != target && !staying.contains($0) }
        guard !going.isEmpty else { return failures }
        return withUserMotion {
            recordingLayoutStep(
                layoutHistory.gestureLabel("overview drop"),
                spansSpaces: true
            ) {
                failures
                    + place(
                        going,
                        beside: (target, side),
                        in: space,
                        follow: follow
                    )
            }
        }
    }

    /// Trades two windows' places by the `swap` verb, which goes to
    /// neither; whether the verb did.
    @discardableResult
    public func overviewSwap(_ window: WindowID, _ other: WindowID) -> Bool {
        overviewSend(
            "swap",
            [.number(Double(window.raw)), .number(Double(other.raw))]
        )
    }

    /// Why `overviewSwap` would refuse, asked now: "yours" is
    /// `other`.
    public func overviewSwapRefusal(
        _ window: WindowID,
        _ other: WindowID
    ) -> JumpSwapBlock? {
        for id in [window, other] {
            if case .otherDesktop(let number) = awayMoveBlock(id) {
                return .otherDesktop(number)
            }
        }
        return jumpSwapBlock(window, partner: other)
    }

    /// Whether `window` can stand next to `target` in `space`'s order.
    private func hasPlace(
        _ window: WindowID,
        beside target: WindowID,
        in space: SpaceID
    ) -> Bool {
        state.workspaces.space(of: target) == space
            && neighborBlock(window, target) == nil
    }

    /// Each after the one placed before it. A follow's window goes
    /// last, before the second: a move without a follow settles the
    /// focus where it was.
    private func place(
        _ windows: [WindowID],
        beside slot: (target: WindowID, side: NeighborSide),
        in space: SpaceID,
        follow: Bool
    ) -> [OverviewDropFailure] {
        var failures: [OverviewDropFailure] = []
        var next = slot
        var placed: WindowID?
        func go(_ id: WindowID, follow: Bool) {
            let ordered = hasPlace(id, beside: next.target, in: space)
            let moved =
                ordered
                ? overviewSend(
                    follow
                        ? Self.moveToWindowFollowingCommand
                        : Self.moveToWindowCommand,
                    [
                        .number(Double(next.target.raw)),
                        .string(next.side.rawValue),
                        .number(Double(id.raw)),
                    ]
                )
                : sendInto(space, id, follow: follow)
            guard moved else {
                failures.append(.init(window: id, reason: nil))
                return
            }
            // The next goes beside it, save beside a float.
            guard tilesInOrder(id) else { return }
            if placed == nil { placed = id }
            next = (id, .after)
        }
        for id in follow ? Array(windows.dropFirst()) : windows {
            go(id, follow: false)
        }
        if follow, let first = windows.first {
            next = placed.map { ($0, .before) } ?? slot
            go(first, follow: true)
        }
        return failures
    }

    /// One with no place next to the target; one that is in `space`
    /// already stays.
    private func sendInto(
        _ space: SpaceID,
        _ window: WindowID,
        follow: Bool
    ) -> Bool {
        guard state.workspaces.space(of: window) == space else {
            return overviewMove(window, into: space, follow: follow)
        }
        return !follow
            || overviewSend("focus_window", [.number(Double(window.raw))])
    }
}
