import Foundation
import Testing

/// The two decisions in a z-order raise sequence that **no unit
/// test can reach**, because their function needs live
/// `AXUIElement`s and returns before doing anything without them.
/// Both were found by removing them and watching the whole suite
/// stay green (`guard-prover`, 2026-08-02), and both are device-QA
/// regressions the owner has already hit once:
///
/// - **The drain's raised set must release the other stamps.**
///   `stampZOrderRaise` marks every target as "an echo is coming",
///   and `KiwiCore+FocusEvents` reverts the first focus report
///   from a stamped window. Since the sequence raises only what is
///   out of place, most of a pile is stamped and never raised, so
///   nothing consumes those stamps and each one swallows the
///   user's next CLICK on that window for a second. The unit test
///   proves `releaseZOrderStamps` does the right thing; nothing
///   but this proves it is called.
/// - **The float raise must derive its floor through
///   `raiseFloor`.** Its argument — that the floor excludes
///   the focused window because no quiet raise can beat the key
///   window — lives on that function with the measurement behind
///   it. Inlining a floor here would be invisible: no unit
///   test observes the floor the raise hands the sequence.
///
/// A **presence** scan, so deleting the call reds. That is the
/// polarity that works: a containment guard is inert when the
/// failure is a missing element, and here the failure IS the
/// missing call.
///
/// **What it still cannot see**, stated so the next reader does
/// not mistake green here for coverage: it matches source text,
/// so it verifies that the named call appears with the named
/// argument, never that the value is *correct*. A right call with
/// a wrong argument, or a same-named helper doing something else,
/// passes. The semantics live in the unit tests
/// (`floatFloorExcludesTheFocusedWindow`,
/// `unraisedStampsAreReleased`) — this suite only answers "is it
/// wired", which is the half that was free to regress.
@Suite("Z-order sequence wiring (#684)")
struct ZOrderSequenceWiringTests {

    private func body(
        of function: String,
        in file: String,
        under directory: String = "Commands",
        _ path: StaticString = #filePath
    ) throws -> String {
        let url = SourceScan.repoRoot(from: "\(path)")
            .appendingPathComponent("Sources/KiwiDeskCore")
            .appendingPathComponent(directory)
            .appendingPathComponent(file)
        let source = SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        )
        let characters = Array(source)
        let marker = Array("func \(function)(")
        guard
            let start = (0...(characters.count - marker.count))
                .first(where: { index in
                    Array(
                        characters[index..<(index + marker.count)]
                    ) == marker
                })
        else {
            Issue.record("\(function) not found in \(file)")
            return ""
        }
        // Past the signature, then the balanced body. The cursor
        // must land ON the opening paren first: `balanced` returns
        // nil without advancing when the next non-space character
        // is not its opener, which would silently reduce the walk
        // below to "the first `{` after the `func` keyword" — and
        // a signature carrying a brace (a defaulted closure
        // parameter) would then capture that instead of the body
        // (guard-prover, 2026-08-02).
        var cursor = start + marker.count - 1
        guard
            SourceScan.balanced(
                characters,
                from: &cursor,
                open: "(",
                close: ")"
            ) != nil
        else {
            Issue.record("\(function): signature not balanced")
            return ""
        }
        while cursor < characters.count, characters[cursor] != "{" {
            cursor += 1
        }
        return SourceScan.balanced(
            characters,
            from: &cursor,
            open: "{",
            close: "}"
        ) ?? ""
    }

    @Test("The drain's completion releases the unraised stamps")
    func sequenceReleasesStamps() throws {
        let source = try body(
            of: "performZOrderSequence",
            in: "KiwiCore+ZOrderSequence.swift"
        )
        // Match the EDGE, not the two nodes. Both calls present
        // with nothing flowing between them is not a contrived
        // shape: `keeping: []` releases every stamp, including
        // those of windows whose echoes are still in flight, which
        // is the focus jump this branch already shipped once. A
        // two-string presence check passed that mutation
        // (guard-prover, 2026-08-02).
        #expect(source.contains("let raised = drain.run()"))
        #expect(source.contains("keeping: raised"))
    }

    /// The AX focus-follow's deferred body reads the live
    /// frontmost and AX, so no unit test reaches it; its landing
    /// — and with it the #412 float raise — is pinned here as
    /// the CALL (#1727). `FollowSwitchFloatRaiseTests` pins what
    /// the landing does.
    @Test("The AX focus-follow lands through landFocusFollow")
    func focusFollowTakesTheLanding() throws {
        let source = try body(
            of: "scheduleFocusFollow",
            in: "KiwiCore+SpaceCommands.swift"
        )
        #expect(source.contains("self.landFocusFollow(id, on: space)"))
    }

    /// The live restore's policy, which nothing else can see.
    ///
    /// `zOrderDrain` is a private helper and no unit test reaches
    /// it, so handing it `.teardown` passed all 2424 tests
    /// (guard-prover, 2026-08-03) — and that swap is not cosmetic:
    /// it would hold the mouse warp for 2.5x as long through
    /// `zOrderRestoresInFlight`, and DROP the tail whose stamps
    /// nothing would then consume, which is the click-swallowing
    /// focus bug `releaseZOrderStamps` exists for.
    ///
    /// The unit suites pin what each policy MEANS
    /// (`exhaustedBudgetIssuesTheRemainder` reds if `.restore`
    /// stops issuing its tail); this pins which one arrives here.
    @Test("The float raise drains on the restore policy")
    func floatRaiseUsesTheRestorePolicy() throws {
        let source = try body(
            of: "zOrderDrain",
            in: "KiwiCore+ZOrderSequence.swift"
        )
        #expect(source.contains("policy: .restore"))
    }

    /// Two hops since #1286: the raise takes `floatRaiseFloor`,
    /// which asks the effective float before handing the plane
    /// to `raiseFloor`. A raise that re-derived either beside the
    /// call would put a floating-mode member back on the plane
    /// with `FloatingModeRaiseTests` green — that suite reads the
    /// derivation, not the call site. A shown Space's pass takes
    /// the same rule for its own plane (#3826).
    @Test("The float raise derives its floors through the rule")
    func floatRaiseUsesTheFloorRule() throws {
        let raise = try body(
            of: "raiseFloatsAndSticky",
            in: "KiwiCore+ZOrderFloats.swift"
        )
        #expect(raise.contains("floatRaisePasses("))
        #expect(!raise.contains("effectiveTiledMembers("))
        let passes = try body(
            of: "floatRaisePasses",
            in: "KiwiCore+FloatRaisePasses.swift"
        )
        #expect(passes.contains("floatRaiseFloor("))
        #expect(passes.contains("shownFloatFloor("))
        #expect(passes.contains("shownFloatSpaces()"))
        #expect(!passes.contains("effectiveTiledMembers("))
        let shown = try body(
            of: "shownFloatFloor",
            in: "KiwiCore+FloatRaisePasses.swift"
        )
        #expect(shown.contains("floatRaiseFloor("))
        #expect(shown.contains("raiseFloor("))
        let floor = try body(
            of: "floatRaiseFloor",
            in: "KiwiCore+ZOrderFloatLayer.swift"
        )
        #expect(floor.contains("raiseFloor("))
        #expect(floor.contains("EffectiveFloat.applies("))
    }

    /// The held-warp re-fire (#689) is the same
    /// unreachable-completion class as the stamp release above:
    /// no unit test reaches the foreign branch, so deleting the
    /// call silently re-ships the warp loss on every real drain
    /// with every behavior test green (guard-prover,
    /// 2026-08-03). The EDGE matters too: firing before the
    /// decrement finds the counter still up and keeps holding
    /// past the LAST drain — the warp is then lost exactly as
    /// before #689 — so the order is asserted, not just
    /// presence.
    @Test("The drain's completion re-fires the held warp")
    func sequenceRefiresHeldWarp() throws {
        let source = try body(
            of: "performZOrderSequence",
            in: "KiwiCore+ZOrderSequence.swift"
        )
        let decrement = source.range(
            of: "zOrderRestoresInFlight -= 1"
        )
        let refire = source.range(
            of: "runPendingMouseWarp()"
        )
        #expect(decrement != nil)
        #expect(refire != nil)
        if let decrement, let refire {
            #expect(decrement.lowerBound < refire.lowerBound)
        }
    }

    /// Monocle's floor is not an optimization, it is the whole
    /// raise: a lone target with no floor plans empty, so
    /// `restoreMonocleZOrder` shipped once raising nothing at all.
    /// The maths is pinned by `ZOrderRaisePlanTests`; this pins
    /// that this call site still asks for it, because the function
    /// is `private`, no unit test reaches it (`eventLoop
    /// .element(for:)` is nil under `makeTestCore`, so it returns
    /// before the drain), and reverting the argument to `above: []`
    /// re-ships the bug with every test green (code review,
    /// 2026-08-02).
    @Test("The monocle restore raises against a floor")
    func monocleRestoreUsesAFloor() throws {
        let source = try body(
            of: "restoreMonocleZOrder",
            in: "KiwiCore+ZOrder.swift"
        )
        #expect(source.contains("raiseFloor("))
    }

    /// The close path's #674 arm is the same unreachable-wiring
    /// class: the destroy-raise block gated on
    /// `eventLoop.isListed`, unconditionally false under
    /// `makeTestCore`, so the full suite stayed green with the
    /// call deleted (guard-prover, 2026-08-04); #1345 retired that
    /// gate, and the arm's own gate is self-contained. The arm's
    /// arithmetic is pinned by `ZOrderCloseReturnArmTests`; this
    /// pins that the destroy handler still calls it — the one
    /// line free to regress.
    @Test("The destroy handler arms the close-return restack")
    func destroyHandlerArmsCloseReturnRestack() throws {
        let source = try body(
            of: "runCloseReturnTail",
            in: "KiwiCore+CloseReturn.swift",
            under: "App"
        )
        #expect(source.contains("armCloseReturnRestack("))
    }

    /// The teardown restack is the one raise sequence that cannot
    /// self-heal — nothing runs after it — so it is also the one
    /// where reverting to a bare `AXHelper.raiseQuietly` loop
    /// leaves the user looking at the scramble permanently (#688).
    /// It is unreachable from a unit test for the same reason as
    /// the three above: `eventLoop.element(for:)` is nil under
    /// `makeTestCore`, so the function returns before the drain.
    ///
    /// The teardown restack's seams, bound to the real machine.
    ///
    /// This test used to carry the DECISIONS as well — seven scans
    /// re-typing `restackForTeardown`'s body, which red on renaming
    /// a local and pass on `budget * 2` (architect review,
    /// 2026-08-03). Those decisions moved behind seams into
    /// `TeardownRestack`, where `TeardownRestackTests` asserts them
    /// as behavior: the Accessibility gate, the dropped window, the
    /// per-group narrowing, the stop-dead boundary.
    ///
    /// What is left is the half no unit test in either target can
    /// reach, because `makeTestCore` has neither AX nor a
    /// WindowServer: that these four seams are bound to the real
    /// machine rather than to something inert. A `TeardownRestack`
    /// built with `isTrusted: { true }` and a drain factory
    /// returning nil satisfies every behavioral test in that suite
    /// and raises nothing at all on a real quit.
    @Test("The teardown restack binds the real seams")
    func teardownRestackUsesTheDrain() throws {
        let source = try body(
            of: "restackForTeardown",
            in: "KiwiCore+TeardownRaise.swift",
            under: "App"
        )
        #expect(source.contains("AXHelper.isTrusted()"))
        #expect(source.contains("teardownDrain("))
        #expect(source.contains("policy: .teardown"))
    }

    /// The frontmost app's key window is resolved ONCE and spent
    /// twice — the grid places it last (`placingLast`) and the
    /// circle leaves it out (`unbeatable`). Those are two views of
    /// one fact: that nothing can raise above it. Resolving it
    /// twice, or wiring only one of the two, half-fixes the
    /// arrangement in a way no unit test can see — `collect` is
    /// pure and testable, the AX read is not, and only this pins
    /// that the same value reaches both.
    ///
    /// Placement alone would put the window in the right slot and
    /// still burn the budget failing to raise things above it;
    /// the exemption alone is what shipped before device QA, and
    /// left the window covering its pile-mates (owner QA,
    /// 2026-08-03).
    @Test("One resolved window both places and exempts")
    func frontmostWindowIsPlacedAndExemptedFromOneRead() throws {
        let source = try body(
            of: "gatherWindows",
            in: "KiwiCore+Teardown.swift",
            under: "App"
        )
        #expect(
            source.components(
                separatedBy: "trustedFrontmostFocusedWindowID()"
            ).count == 2
        )
        // Both consumers, and both off that one local: it is
        // placed by the one `collect`, whose groups the frames and
        // the circle both read (#1709), and exempted by the circle.
        #expect(
            source.components(separatedBy: "placingLast: frontmost")
                .count == 2
        )
        #expect(
            source.components(separatedBy: "groups: groups")
                .count == 3
        )
        #expect(source.contains("unbeatable: frontmost"))
    }

    /// The circle partitions the groups `gatherWindows` collected
    /// ONCE — never a second `collect`, which would drop the
    /// `placingLast` the frames were dealt with (#688, #1709).
    @Test("The restack reads the handed groups, never re-collects")
    func restackReadsTheHandedGroups() throws {
        let source = try body(
            of: "restackForTeardown",
            in: "KiwiCore+TeardownRaise.swift",
            under: "App"
        )
        #expect(!source.isEmpty)
        #expect(!source.contains("collect("))
        #expect(source.contains("groups"))
    }
}
