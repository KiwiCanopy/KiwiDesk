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
        #expect(!core.eventLoop.focusCommanded(since: asked))
        core.desktopTookKey()
        #expect(core.eventLoop.focusCommanded(since: asked))
        #expect(!core.eventLoop.focusCommanded(since: .now))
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
        arguments: [false, true]
    )
    func ownLandingKeepsTheEcho(stacking: Bool) throws {
        let (core, box) = try makeCore()
        if stacking {
            core.zOrderRaiseEchoes[Self.tile] = box.now
        } else {
            core.stampSelfRaise(Self.tile, now: box.now)
        }
        core.execute("focus_space", args: [.string("2")])
        box.now += 0.1
        core.noteAppActivation(activation(of: Self.app), now: box.now)
        core.noteAppActivation(activation(of: Self.finder), now: box.now)
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box)
    }

    /// Finder would otherwise come back with the desktop as its key.
    @Test("Leaving the desktop's app gives its window the key back, once")
    func leavingGivesTheKeyBack() throws {
        let (core, box) = try makeCore()
        var given: [DesktopKeyTaken] = []
        core.desktopYield.giveBack = { given.append($0) }
        let taken = DesktopKeyTaken(
            pid: Self.finder,
            window: Self.finderWindow
        )
        core.noteAppActivation(activation(of: Self.app), now: box.now)
        #expect(given.isEmpty)
        core.desktopYield.taken = taken
        core.noteAppActivation(activation(of: Self.finder), now: box.now)
        #expect(given.isEmpty)
        for _ in 0..<2 {
            core.noteAppActivation(activation(of: Self.app), now: box.now)
        }
        #expect(given == [taken])
    }
}
