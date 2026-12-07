import Foundation
import Testing

@testable import KiwiDeskCore

/// Issues #482/#483: a `move_to_space` WITHOUT follow must never
/// act like a follow. When the OS drops the origin-refocus raise,
/// the moved window keeps key focus and its app re-reports it —
/// the move-intent latch drops that re-report instead of letting
/// the focus-follow teleport the user, and the move settle
/// re-raises the origin's focus once when the drop is provable.
@Suite("No-follow move focus latch (#482/#483)", .serialized)
@MainActor
struct MoveFocusLatchTests {
    private func makeCore() -> KiwiCore {
        makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-move-latch-\(UUID().uuidString)"
                )
        )
    }

    /// Whether the latch HOLDS a stamp for `id` — read at
    /// `.distantPast`, so the answer is about the stamp and never
    /// about how long the runner took to reach the line: read at
    /// the runner's own clock, the one-second window races a
    /// loaded CI host (#1371). The window's ageing has its own
    /// test with an explicit clock.
    private func stamped(_ core: KiwiCore, _ raw: UInt32) -> Bool {
        core.moveLatch.isLatched(WindowID(raw), at: .distantPast)
    }

    private func addWindow(
        _ core: KiwiCore,
        _ raw: UInt32,
        pid: pid_t
    ) {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(raw),
                    pid: pid,
                    appName: "App\(pid)"
                )
            )
        )
    }

    @Test("Latch ages out; fresh stamps suppress")
    func latchAging() {
        let latch = MoveIntentLatch()
        let now = Date()
        latch.stamp(WindowID(1), at: now)
        #expect(latch.isLatched(WindowID(1), at: now))
        #expect(!latch.isLatched(WindowID(2), at: now))
        let later = now.addingTimeInterval(
            MoveIntentLatch.window + 0.1
        )
        #expect(!latch.isLatched(WindowID(1), at: later))
    }

    /// #493 edge case 2: the floating-mode re-anchor (#498) is
    /// pure geometry before the follow branch — a no-follow move
    /// into a floating-mode space relocates the frame but must
    /// compose with the latch exactly like any other no-follow
    /// move: stay on the origin space, schedule no follow.
    @Test("No-follow move to a floating-mode space stays put")
    func noFollowFloatingModeMoveStaysPut() {
        let core = makeCore()
        core.execute(
            "set_mode",
            args: [.string("2"), .string("floating")]
        )
        addWindow(core, 10, pid: 5)
        addWindow(core, 20, pid: 5)
        core.moveWindow(
            WindowID(20),
            to: SpaceID(2),
            follow: false,
            origin: .declaration
        )
        #expect(stamped(core, 20))
        #expect(
            core.state.workspaces.activeSpace == SpaceID(1)
        )
        #expect(core.deferred.task(for: .focusFollow) == nil)
    }

    @Test("No-follow move latches; follow move does not")
    func noFollowMoveStampsLatch() {
        let core = makeCore()
        addWindow(core, 10, pid: 5)
        addWindow(core, 20, pid: 6)
        core.moveWindow(
            WindowID(20),
            to: SpaceID(2),
            follow: false,
            origin: .declaration
        )
        #expect(stamped(core, 20))
        // The follow verb is the user CHOOSING to go — its own
        // switch runs, nothing to latch.
        core.execute("focus_space", args: [.string("1")])
        core.moveWindow(
            WindowID(10),
            to: SpaceID(3),
            follow: true,
            origin: .declaration
        )
        #expect(!stamped(core, 10))
    }

    /// An emptied origin takes the yield branch (#446); the moved
    /// window held focus and its app can re-report — same latch.
    @Test("Yield branch latches too")
    func yieldBranchStampsLatch() {
        let core = makeCore()
        addWindow(core, 10, pid: 5)
        core.moveWindow(
            WindowID(10),
            to: SpaceID(2),
            follow: false,
            origin: .declaration
        )
        #expect(stamped(core, 10))
    }

    /// The teleport itself (#482/#483 symptom 1): the moved
    /// window's focus re-report must not even schedule a follow.
    @Test("Focus re-report of a just-moved window never follows")
    func reReportAfterMoveIsDropped() {
        let core = makeCore()
        addWindow(core, 10, pid: 5)
        addWindow(core, 20, pid: 6)
        core.moveWindow(
            WindowID(20),
            to: SpaceID(2),
            follow: false,
            origin: .declaration
        )
        #expect(core.deferred.task(for: .focusFollow) == nil)
        // The latch ages out after a second of wall clock, and a
        // loaded CI runner spends more than that between the move
        // above and the report below (#1371) — so the stamp is
        // moved a minute ahead, which the latch reads as fresh,
        // rather than trusting the runner to be quick.
        core.moveLatch.stamp(
            WindowID(20),
            at: Date().addingTimeInterval(60)
        )
        core.handle(.windowFocused(WindowID(20)))
        #expect(core.deferred.task(for: .focusFollow) == nil)
        #expect(
            core.state.workspaces.activeSpace == SpaceID(1)
        )
    }

    /// The guardrail: a genuine focus of the moved window AFTER
    /// the latch ages out follows normally (#22 intact).
    @Test("An aged-out latch lets the follow schedule again")
    func expiredLatchFollowsNormally() {
        let core = makeCore()
        addWindow(core, 10, pid: 5)
        addWindow(core, 20, pid: 6)
        core.moveWindow(
            WindowID(20),
            to: SpaceID(2),
            follow: false,
            origin: .declaration
        )
        // Backdate the stamp past the window — the deliberate
        // click arriving later.
        core.moveLatch.stamp(
            WindowID(20),
            at: Date().addingTimeInterval(
                -(MoveIntentLatch.window + 0.1)
            )
        )
        core.handle(.windowFocused(WindowID(20)))
        #expect(core.deferred.task(for: .focusFollow) != nil)
    }

    @Test("Move settle armed only when the move held focus")
    func settleArmedOnlyWhenMovedHeldFocus() {
        let core = makeCore()
        addWindow(core, 10, pid: 5)
        addWindow(core, 20, pid: 6)
        addWindow(core, 30, pid: 7)
        // Window 10 did NOT hold focus (30 is `lastFocused`):
        // no hazard, no settle.
        core.moveWindow(
            WindowID(10),
            to: SpaceID(2),
            follow: false,
            origin: .declaration
        )
        #expect(core.deferred.task(for: .moveSettle) == nil)
        // Window 30 held focus and window 20 remains to refocus:
        // settle armed.
        core.moveWindow(
            WindowID(30),
            to: SpaceID(3),
            follow: false,
            origin: .declaration
        )
        #expect(core.deferred.task(for: .moveSettle) != nil)
    }

    /// End to end (#463 pattern): the moved window's app provably
    /// kept frontmost through the settle — re-raise the origin's
    /// focus once, and say so.
    @Test("Move settle re-raises when the refocus was dropped")
    func settleReassertsDroppedRefocus() async {
        let core = makeCore()
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        // The moved window's app (pid 6) never loses frontmost.
        core.frontmostPIDProvider = { 6 }
        addWindow(core, 10, pid: 5)
        addWindow(core, 20, pid: 6)
        core.moveWindow(
            WindowID(20),
            to: SpaceID(2),
            follow: false,
            origin: .declaration
        )
        // Await the settle's own `DeferredTasks` slot instead of
        // polling a 30 s clock for the line it logs (#994;
        // `tests.md` ▸ Async tests) — the canonical awaitable
        // case that section already names. The slot is read
        // after the call that schedules it: it is never cleared,
        // so a read before one would await a previous cycle's
        // finished task and assert nothing.
        let settle = core.deferred.task(for: .moveSettle)
        #expect(settle != nil, "the move scheduled no settle")
        await settle?.value
        #expect(
            logs.contains {
                $0.contains("move settle")
                    && $0.contains("re-raising window 10")
            }
        )
    }

    /// The latch is id-keyed bookkeeping, so a native-tab rekey
    /// (#308) inside the 1 s window must carry the stamp to the
    /// fresh id — the moved window still holds OS key focus in
    /// this exact hazard, so its re-report arrives under the NEW
    /// id (mirrors the `selfRaiseStamps` transfer).
    @Test("A rekey inside the window keeps the moved id latched")
    func rekeyCarriesLatch() {
        let core = makeCore()
        addWindow(core, 10, pid: 5)
        addWindow(core, 20, pid: 6)
        core.moveWindow(
            WindowID(20),
            to: SpaceID(2),
            follow: false,
            origin: .declaration
        )
        core.handle(
            .windowRekeyed(WindowID(20), WindowID(21))
        )
        #expect(!stamped(core, 20))
        #expect(stamped(core, 21))
    }

    /// The settle is origin-scoped: if the user switched spaces
    /// before it fired, hands off (mirrors `scheduleSpaceSettle`).
    @Test("Move settle inert once the origin is left")
    func settleInertAfterSpaceChange() async {
        let core = makeCore()
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        core.frontmostPIDProvider = { 6 }
        addWindow(core, 10, pid: 5)
        addWindow(core, 20, pid: 6)
        core.scheduleMoveSettle(
            origin: SpaceID(1),
            priorFrontmost: 6
        )
        core.execute("focus_space", args: [.string("4")])
        _ = await core.deferred.task(for: .moveSettle)?.value
        #expect(!logs.contains { $0.contains("re-raising") })
    }
}
