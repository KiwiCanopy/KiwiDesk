import Foundation

/// Dropping windows in the Space overview (#4528): next to another
/// one, through `move_to_window`, into a Space, or as a swap. The
/// pure asks answer beforehand what the drop then does.
extension KiwiCore {
    /// The place a drop names: a side of a window.
    public struct OverviewSlot: Sendable, Equatable {
        public let target: WindowID
        public let side: NeighborSide

        public init(_ target: WindowID, _ side: NeighborSide) {
            self.target = target
            self.side = side
        }
    }

    /// One window a drop left where it was; no reason where only the
    /// verb refused.
    public struct OverviewDropFailure: Sendable, Equatable {
        public let window: WindowID
        public let reason: OverviewMoveRefusal?

        public init(window: WindowID, reason: OverviewMoveRefusal?) {
            self.window = window
            self.reason = reason
        }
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

    /// Where `window` goes on a drop at `slot`, which the user sees in
    /// `space`, or nil for the Space alone; asked now, and it cues
    /// nothing.
    public func overviewLanding(
        _ window: WindowID,
        at slot: OverviewSlot?,
        in space: SpaceID
    ) -> OverviewLanding {
        guard window != slot?.target else { return .stays }
        let isHome = state.workspaces.space(of: window) == space
        let ordered = hasPlace(window, at: slot, in: space)
        switch overviewMoveRefusal(window, into: space, follow: false) {
        case .alreadyIn?: break
        // Within its own Space it only reorders.
        case .sticky? where isHome && ordered: break
        case let refusal?: return .refused(refusal)
        case nil:
            guard state.windows[window] != nil else { return .gone }
        }
        guard isHome else { return ordered ? .beside : .inSpace }
        guard ordered, let slot else { return .stays }
        let stands = state.workspaces[space]?
            .stands(window, slot.side, slot.target, isTiled: tilesInOrder)
        return stands == false ? .beside : .stays
    }

    /// Puts `windows` at `slot` in `space`, or where the Space puts a
    /// new window, in their order and as one undo step. One that
    /// cannot go stays and the others go; `follow` goes to the first
    /// of those.
    public func overviewDrop(
        _ windows: [WindowID],
        at slot: OverviewSlot?,
        in space: SpaceID,
        follow: Bool
    ) -> [OverviewDropFailure] {
        let (going, failures) = overviewGoing(windows, at: slot, in: space)
        guard !going.isEmpty else { return failures }
        return withUserMotion {
            recordingLayoutStep(
                layoutHistory.gestureLabel("overview drop"),
                spansSpaces: true
            ) {
                failures
                    + place(
                        going,
                        at: slot,
                        in: space,
                        follow: follow,
                        by: send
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

    /// Those of `windows` a drop takes, and why the others stay.
    func overviewGoing(
        _ windows: [WindowID],
        at slot: OverviewSlot?,
        in space: SpaceID
    ) -> (going: [WindowID], failures: [OverviewDropFailure]) {
        let failures = windows.compactMap { id -> OverviewDropFailure? in
            switch overviewLanding(id, at: slot, in: space) {
            case .refused(let reason): .init(window: id, reason: reason)
            case .gone: .init(window: id, reason: nil)
            case .beside, .inSpace, .stays: nil
            }
        }
        let staying = Set(failures.map(\.window))
        return (
            windows.filter { $0 != slot?.target && !staying.contains($0) },
            failures
        )
    }

    /// Whether `window` can stand at `slot` in `space`'s order.
    private func hasPlace(
        _ window: WindowID,
        at slot: OverviewSlot?,
        in space: SpaceID
    ) -> Bool {
        guard let target = slot?.target else { return false }
        return state.workspaces.space(of: target) == space
            && neighborBlock(window, target) == nil
    }

    /// Puts one window at a slot of a Space, or into it for none;
    /// whether it went.
    typealias OverviewPlacing = (
        _ window: WindowID, _ slot: OverviewSlot?, _ space: SpaceID,
        _ follow: Bool
    ) -> Bool

    /// Each after the one placed before it, `by` the verbs or on a
    /// copy of the state (`overviewPreview`). A follow's window goes
    /// last, before the second: a move without a follow settles the
    /// focus where it was.
    func place(
        _ windows: [WindowID],
        at slot: OverviewSlot?,
        in space: SpaceID,
        follow: Bool,
        by put: OverviewPlacing
    ) -> [OverviewDropFailure] {
        var failures: [OverviewDropFailure] = []
        var next = slot
        var placed: WindowID?
        func go(_ id: WindowID, follow: Bool) {
            let ordered = hasPlace(id, at: next, in: space)
            guard put(id, ordered ? next : nil, space, follow) else {
                failures.append(.init(window: id, reason: nil))
                return
            }
            // The next goes beside it, save beside a float.
            guard tilesInOrder(id) else { return }
            if placed == nil { placed = id }
            next = OverviewSlot(id, .after)
        }
        for id in follow ? Array(windows.dropFirst()) : windows {
            go(id, follow: false)
        }
        if follow, let first = windows.first {
            next = placed.map { OverviewSlot($0, .before) } ?? slot
            go(first, follow: true)
        }
        return failures
    }

    /// By the verbs. One without a slot that is in `space` already
    /// stays.
    private func send(
        _ window: WindowID,
        to slot: OverviewSlot?,
        in space: SpaceID,
        follow: Bool
    ) -> Bool {
        if let slot {
            return overviewSend(
                follow
                    ? Self.moveToWindowFollowingCommand
                    : Self.moveToWindowCommand,
                [
                    .number(Double(slot.target.raw)),
                    .string(slot.side.rawValue),
                    .number(Double(window.raw)),
                ]
            )
        }
        guard state.workspaces.space(of: window) == space else {
            return overviewMove(window, into: space, follow: follow)
        }
        return !follow
            || overviewSend("focus_window", [.number(Double(window.raw))])
    }
}
