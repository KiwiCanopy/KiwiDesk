import Foundation

/// Runs a z-order raise sequence and verifies each raise landed before issuing
/// the next (#684).
struct ZOrderDrain: Sendable {
    /// Issues the bare AX raise (`AXHelper.raiseQuietly`).
    let raise: @Sendable (WindowID) -> Void
    /// The WindowServer's on-screen stacking, front to back.
    let stacking: @Sendable () -> [WindowID]
    /// Monotonic seconds.
    let now: @Sendable () -> TimeInterval
    /// Blocks the calling queue for that many seconds.
    let sleep: @Sendable (TimeInterval) -> Void
    /// False once a newer raise sequence has superseded this one.
    let isCurrent: @Sendable () -> Bool
    /// Windows the sequence must land above but never raises (#418).
    let floor: [WindowID]
    /// The window just raised ahead of this sequence, waited on
    /// before the first raise for at most `landingLimit`: the old
    /// key window in the floor stands above a raise until the
    /// activation lands (#2985).
    var front: WindowID?
    /// Budget and exhaustion policy.
    let policy: Policy
    /// Further orders, each judged against a floor of its own and
    /// raised after `run`'s order: a shown Space's floats over that
    /// Space's tiles alone (#3826), so one screen's stacking never
    /// plans a raise on another's. Raised last, a lane float
    /// straddling an area edge lands above an overlapping float of
    /// the active Space — accepted residue.
    var lanes: [Lane] = []

    /// One order and the plane it must clear.
    struct Lane: Sendable {
        let order: [WindowID]
        let floor: [WindowID]
    }

    /// Max per-window landing wait — 6x the 20 ms worst case
    /// measured; per-window so one wedged app cannot stall the
    /// windows behind it.
    static let landingLimit: TimeInterval = 0.12
    /// Poll interval while awaiting landing (5ms).
    static let pollInterval: TimeInterval = 0.005

    /// Raises `order` deepest first; exactly one pass per window
    /// (owner QA 2026-08-02; #688, #689). Blocking: call on
    /// `zOrderQueue`, never the main actor — the one exception is
    /// the teardown restack (#688), which has no live session left
    /// to block. Returns the windows actually RAISED, and every
    /// one of them: the caller keys the echo ledger off this and
    /// drops the stamps of the rest (`releaseZOrderStamps`).
    func run(_ rawOrder: [WindowID]) -> [WindowID] {
        guard isCurrent() else { return [] }
        let deadline = now() + policy.budget
        // Uniqued to prevent duplicate raises on caller error
        // (review 2026-08-02).
        var seenIDs = Set<WindowID>()
        let order = rawOrder.filter { seenIDs.insert($0).inserted }
        let later = lanes.map { lane in
            Lane(
                order: lane.order.filter { seenIDs.insert($0).inserted },
                floor: lane.floor
            )
        }
        var raised = run(
            order,
            above: floor,
            observed: frontSettled(deadline: deadline),
            deadline: deadline
        )
        for lane in later where !lane.order.isEmpty {
            guard isCurrent() else { break }
            raised += run(
                lane.order,
                above: lane.floor,
                observed: stacking(),
                deadline: deadline
            )
        }
        return raised
    }

    /// One order's plan and raises against `floor`, from `observed`.
    private func run(
        _ order: [WindowID],
        above floor: [WindowID],
        observed: [WindowID],
        deadline: TimeInterval
    ) -> [WindowID] {
        // An empty read is `CGWindowListCopyWindowInfo` answering
        // nothing at all (the list otherwise always carries the
        // menu bar) — never a screen with no windows. Diffing
        // against it would drop every raise silently for as long
        // as the read failed (architect review, 2026-08-02).
        guard !observed.isEmpty else {
            order.forEach(raise)
            return order
        }
        let targets = Set(order)
        let seen = observed.filter { targets.contains($0) }
        let plan = Self.plan(
            raiseOrder: order,
            observed: observed,
            above: floor
        )
        guard !plan.isEmpty else { return [] }
        let planned = Set(plan)
        let untouched = seen.filter { !planned.contains($0) }
        return issue(
            plan,
            over: untouched,
            above: floor,
            deadline: deadline
        )
    }

    /// The stacking once `front` clears the floor, or as it stands
    /// when no front is named or the wait runs out.
    private func frontSettled(deadline: TimeInterval) -> [WindowID] {
        var observed = stacking()
        guard let front, !floor.isEmpty else { return observed }
        let below = Set(floor)
        let limit = min(now() + Self.landingLimit, deadline)
        while !observed.isEmpty,
            !Self.clears([front], floor: below, in: observed),
            now() < limit, isCurrent()
        {
            sleep(Self.pollInterval)
            observed = stacking()
        }
        return observed
    }

    /// Issues the planned raises, awaiting verification per step.
    /// Every window here comes back in the return value, the
    /// unverified tail included — a raise left out would have its
    /// echo-ledger stamp dropped while its echo was in flight,
    /// which is the focus jump all over again.
    private func issue(
        _ plan: [WindowID],
        over untouched: [WindowID],
        above floor: [WindowID],
        deadline: TimeInterval
    ) -> [WindowID] {
        var raised: [WindowID] = []
        for (index, id) in plan.enumerated() {
            guard isCurrent() else { return raised }
            raise(id)
            raised.append(id)
            guard now() < deadline else {
                guard policy.spendsBudgetOnUnverifiedTail else {
                    return raised
                }
                // Out of budget: issue remaining unverified.
                let rest = plan.dropFirst(index + 1)
                rest.forEach(raise)
                return raised + rest
            }
            _ = awaitLanding(
                raised: raised,
                over: untouched,
                above: floor,
                deadline: deadline
            )
        }
        return raised
    }

    /// Polls until raised windows stand in desired relative order
    /// above the floor. RELATIVE, never "is it frontmost": the
    /// focused window sits above the whole pile by design, and a
    /// window on another display can never be beaten.
    private func awaitLanding(
        raised: [WindowID],
        over untouched: [WindowID],
        above floor: [WindowID],
        deadline: TimeInterval
    ) -> Bool {
        let want = Array(raised.reversed()) + untouched
        let members = Set(want)
        let below = Set(floor)
        let limit = min(now() + Self.landingLimit, deadline)
        while true {
            let observed = stacking()
            if observed.filter({ members.contains($0) }) == want,
                Self.clears(raised, floor: below, in: observed)
            {
                return true
            }
            guard now() < limit else { return false }
            sleep(Self.pollInterval)
        }
    }

    /// Whether every raised window stands in front of the floor set.
    private static func clears(
        _ raised: [WindowID],
        floor: Set<WindowID>,
        in observed: [WindowID]
    ) -> Bool {
        guard
            let ceiling = observed.firstIndex(where: {
                floor.contains($0)
            })
        else { return true }
        return raised.allSatisfy { id in
            guard let at = observed.firstIndex(of: id) else {
                return false
            }
            return at < ceiling
        }
    }

    /// Computes minimal out-of-order window prefix to raise (#418).
    static func plan(
        raiseOrder: [WindowID],
        observed: [WindowID],
        above floor: [WindowID]
    ) -> [WindowID] {
        let onScreen = Set(observed)
        let desired = raiseOrder.reversed().filter {
            onScreen.contains($0)
        }
        let below = Set(floor)
        var settled = 0
        while settled < desired.count {
            let tail = Array(desired.suffix(settled + 1))
            let members = Set(tail)
            guard observed.filter({ members.contains($0) }) == tail,
                clears(tail, floor: below, in: observed)
            else { break }
            settled += 1
        }
        return Array(
            desired.prefix(desired.count - settled).reversed()
        )
    }
}
