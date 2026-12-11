import ApplicationServices
import Foundation
import Testing

@testable import KiwiDeskCore

/// What ends the desktop yield's echo ahead of its second (#3861).
extension DesktopYieldEchoTests {
    private func activation(of pid: pid_t) -> AppActivation {
        AppActivation(pid: pid, bundleID: nil, launchedAt: nil)
    }

    /// macOS reports a pick once, so one dropped inside the second
    /// would leave the user stuck on the empty Space.
    @Test("A pick once the desktop holds the key is honored")
    func pickAfterTheLandingIsHonored() throws {
        let (core, box) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box)
        box.now += 0.2
        core.desktopTookKey()
        box.now += 0.1
        report(Self.finderWindow, in: core, box)
        expectHonored(core, box)
    }

    /// A read still under way at the landing names the window Finder
    /// held before it.
    @Test("A report asked ahead of the landing is stale")
    func landingOutdatesOlderReads() throws {
        let (core, _) = try makeCore()
        let asked = ContinuousClock.now
        #expect(!core.eventLoop.reportOutdated(since: asked))
        core.desktopTookKey()
        #expect(core.eventLoop.reportOutdated(since: asked))
        #expect(!core.eventLoop.reportOutdated(since: .now))
    }

    /// Move here and a screen's return owe a focus from before the
    /// landing, and one read as the user's own would drop it.
    @Test("A landing is no commanded focus")
    func landingIsNoCommand() throws {
        let (core, _) = try makeCore()
        core.state.settling.focus = UnplugFocus(
            window: Self.tile,
            screen: "gone",
            at: .now,
            wallAt: core.wallClock()
        )
        core.desktopTookKey()
        #expect(core.eventLoop.lastCommandedFocus == nil)
        #expect(core.unplugFocusStanding()?.window == Self.tile)
    }

    @Test("A return to the desktop's app is honored")
    func returnIsHonored() throws {
        let (core, box) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box)
        box.now += 0.2
        core.noteAppActivation(activation(of: 900_003), now: box.now)
        box.now += 0.2
        core.noteAppActivation(activation(of: Self.finder), now: box.now)
        report(Self.finderWindow, in: core, box)
        expectHonored(core, box)
    }

    /// The app of the Space left a moment ago may come forward late.
    @Test(
        "A late landing of our own raise ends nothing",
        arguments: ["focus", "stacking", "lent", "activated"]
    )
    func ownLandingKeepsTheEcho(raise: String) throws {
        let (core, box) = try makeCore()
        switch raise {
        case "focus": core.stampSelfRaise(Self.tile, now: box.now)
        case "stacking": core.zOrderRaiseEchoes[Self.tile] = box.now
        case "lent": core.raiseHandBack.lent[Self.app] = box.now
        default: core.noteOwnActivation(Self.app)
        }
        core.execute("focus_space", args: [.string("2")])
        box.now += 0.1
        core.noteAppActivation(activation(of: Self.app), now: box.now)
        core.noteAppActivation(activation(of: Self.finder), now: box.now)
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box)
    }

    /// KiwiDesk's focus of another app behind the hand-over is the
    /// user's own move, unlike a raise ahead of it.
    @Test("A raise behind the hand-over ends the echo")
    func laterRaiseEndsTheEcho() throws {
        let (core, box) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        box.now += 0.2
        core.stampSelfRaise(Self.tile, now: box.now)
        core.noteAppActivation(activation(of: Self.app), now: box.now)
        box.now += 0.2
        core.noteAppActivation(activation(of: Self.finder), now: box.now)
        report(Self.finderWindow, in: core, box)
        expectHonored(core, box)
    }

    /// The user's own pick of the desktop's app inside the gap.
    @Test("A hand-over that brought nothing forward leaves no echo")
    func unsentLeavesNoEcho() throws {
        let (core, box) = try makeCore()
        core.noteOwnActivation(Self.app)
        core.execute("focus_space", args: [.string("2")])
        #expect(core.raiseHandBack.activation?.pid == Self.finder)
        core.desktopYieldUnsent()
        #expect(core.raiseHandBack.activation?.pid == Self.app)
        report(Self.finderWindow, in: core, box)
        expectHonored(core, box)
    }

    /// An app KiwiDesk opened behind the stamp keeps its own record.
    @Test("An unsent hand-over leaves a newer activation's record")
    func unsentKeepsANewerActivation() throws {
        let (core, _) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        core.noteOwnActivation(Self.app)
        core.desktopYieldUnsent()
        #expect(core.raiseHandBack.activation?.pid == Self.app)
    }

    /// The raise's own report comes later than a running hand-over's
    /// restore, which would key the older window over it.
    @Test("KiwiDesk's own raise there ends the debt at once")
    func ownRaiseEndsTheDebt() throws {
        let (core, _) = try makeCore()
        let handOver = owe(core)
        core.eventLoop.elements[Self.finder] = [
            Self.finderWindow: AXUIElementCreateApplication(Self.finder)
        ]
        core.raiseWindow(Self.finderWindow)
        #expect(handOver.owed == nil)
    }

    private func owe(_ core: KiwiCore) -> DesktopKeyHandOver {
        core.desktopYield.giveBack = .init(
            key: { _ in .unanswered },
            front: { Self.app },
            makeMain: { _ in true }
        )
        core.desktopYield.handOver.owed = .init(
            app: Self.finder,
            window: Self.finderWindow
        )
        return core.desktopYield.handOver
    }

    @Test("Another app coming forward starts the give-back")
    func leavingStartsTheGiveBack() throws {
        let (core, box) = try makeCore()
        let handOver = owe(core)
        core.noteAppActivation(activation(of: Self.finder), now: box.now)
        #expect(handOver.returning == nil)
        core.noteAppActivation(activation(of: Self.app), now: box.now)
        #expect(handOver.returning != nil)
    }

    /// A hand-over in its gap may have let an untracked window go, and
    /// its restore reads the debt.
    @Test("A window gone meanwhile keeps its debt for the give-back")
    func goneWindowKeepsTheDebt() async throws {
        let (core, box) = try makeCore()
        let handOver = owe(core)
        core.state.windows.remove(Self.finderWindow)
        core.noteAppActivation(activation(of: Self.app), now: box.now)
        #expect(handOver.owed != nil)
        #expect(handOver.returning != nil)
        #expect(await !core.desktopKeyReturn().makeMain(Self.finderWindow))
    }

    @Test("A window of the desktop's app the user took ends the debt")
    func pickEndsTheDebt() throws {
        let (core, box) = try makeCore()
        let handOver = owe(core)
        report(Self.tile, in: core, box)
        #expect(handOver.owed != nil)
        report(Self.finderWindow, in: core, box)
        #expect(handOver.owed == nil)
    }

    @Test("A native-tab switch carries the debt")
    func debtFollowsRekey() throws {
        let (core, _) = try makeCore()
        let handOver = owe(core)
        core.handle(.windowRekeyed(Self.finderWindow, WindowID(9)))
        #expect(handOver.owed?.window == WindowID(9))
    }
}
