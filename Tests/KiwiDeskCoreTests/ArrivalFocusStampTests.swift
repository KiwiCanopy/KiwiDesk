import Foundation
import Testing

@testable import KiwiDeskCore

/// A launched app reports its first window's focus before KiwiDesk
/// observes it, so the arrival stamps it as used (#3971). Each
/// let-out differs from the stamped case by one input.
@Suite("A new window that arrives focused counts as used (#3971)")
@MainActor
struct ArrivalFocusStampTests {
    private typealias Fixture = BackgroundArrivalFocusTests
    private let opened = WindowID(7)

    /// w1 used last, its app in front, KiwiDesk past its boot.
    private func makeCore() -> KiwiCore {
        let core = Fixture.makeCore()
        core.boot.reachedReady = true
        core.rememberHonoredFocus(WindowID(1))
        core.eventLoop.axReads.dispatchOverride = { _, read in read() }
        core.eventLoop.axReads.deliver = { answer in
            MainActor.assumeIsolated { answer() }
        }
        core.eventLoop.shadows.focusedWindow = { _ in WindowID(7) }
        return core
    }

    private func open(_ core: KiwiCore, front: Bool = true) {
        if front { core.eventLoop.lastActivePid = 900_607 }
        Fixture.arrive(
            7,
            pid: 900_607,
            bundleID: Fixture.other,
            on: core
        )
    }

    private func rank(_ core: KiwiCore) -> UInt64 {
        core.state.focusRecencyRank(of: opened)
    }

    @Test("going back from it, the last app is the one just opened")
    func launchedWindowIsUsed() {
        let core = makeCore()
        open(core)
        #expect(core.focusedWindowID == opened)
        #expect(rank(core) > core.state.focusRecencyRank(of: WindowID(1)))
        core.handle(.windowFocused(WindowID(1)))
        #expect(core.state.lastStep(before: WindowID(1)) == opened)
    }

    @Test("of several opened at once, only the one its app names")
    func oneOfSeveral() {
        let core = makeCore()
        open(core)
        Fixture.arrive(
            8,
            pid: 900_607,
            bundleID: Fixture.other,
            on: core
        )
        #expect(rank(core) > 0)
        #expect(core.state.focusRecencyRank(of: WindowID(8)) == 0)
    }

    @Test("an app that does not answer counts its only window")
    func noAnswer() {
        let core = makeCore()
        core.eventLoop.shadows.focusedWindow = { _ in nil }
        open(core)
        #expect(rank(core) > 0)
        // With a second window nothing says which one it is.
        Fixture.arrive(
            8,
            pid: 900_607,
            bundleID: Fixture.other,
            on: core
        )
        #expect(core.state.focusRecencyRank(of: WindowID(8)) == 0)
    }

    @Test("an answer after you left keeps the place of the arrival")
    func lateAnswerKeepsItsPlace() {
        let core = makeCore()
        var waiting: [@MainActor () -> Void] = []
        core.eventLoop.axReads.deliver = { answer in
            MainActor.assumeIsolated { waiting.append(answer) }
        }
        let before = core.state.focusRecencyRank(of: WindowID(1))
        open(core)
        core.rememberHonoredFocus(WindowID(1))
        #expect(rank(core) == 0)
        waiting.forEach { $0() }
        #expect(rank(core) > before)
        #expect(rank(core) < core.state.focusRecencyRank(of: WindowID(1)))
    }

    @Test("an answer never moves a newer use back")
    func newerUseStays() {
        let core = makeCore()
        var waiting: [@MainActor () -> Void] = []
        core.eventLoop.axReads.deliver = { answer in
            MainActor.assumeIsolated { waiting.append(answer) }
        }
        open(core)
        core.rememberHonoredFocus(WindowID(1))
        core.rememberHonoredFocus(opened)
        let newest = rank(core)
        waiting.forEach { $0() }
        #expect(rank(core) == newest)
    }

    @Test("a window opened behind another app is not used")
    func backgroundIsNot() {
        let core = makeCore()
        open(core, front: false)
        #expect(core.state.windows[opened] != nil)
        #expect(rank(core) == 0)
    }

    @Test("nor one opened behind into a Space with no focus")
    func backgroundIntoFocuslessIsNot() {
        let core = makeCore()
        core.state.workspaces.ensureSpace(SpaceID("2"))
        core.state.workspaces.activate(SpaceID("2"))
        open(core, front: false)
        #expect(core.focusedWindowID == opened)
        #expect(rank(core) == 0)
    }

    @Test("nor one its app rule files into another Space")
    func otherSpaceIsNot() {
        let core = makeCore()
        core.state.workspaces.ensureSpace(SpaceID("2"))
        core.state.appRules[Fixture.other] = SpaceID("2")
        open(core)
        #expect(core.state.workspaces.space(of: opened) == SpaceID("2"))
        #expect(rank(core) == 0)
    }

    @Test("nor one coming back to the Space it left")
    func returningIsNot() {
        let core = makeCore()
        core.state.workspaces.ensureSpace(SpaceID("2"))
        core.state.workspaces.activate(SpaceID("2"))
        core.state.rememberedSpaces[opened] = .departed(SpaceID("2"))
        open(core)
        #expect(core.focusedWindowID == opened)
        #expect(rank(core) == 0)
    }

    @Test("nor one the boot scan finds")
    func bootScanIsNot() {
        let core = makeCore()
        core.boot.reachedReady = false
        open(core)
        #expect(core.focusedWindowID == opened)
        #expect(rank(core) == 0)
    }

    @Test("nor one a Desktop switch brings up")
    func switchRevealIsNot() {
        let core = makeCore()
        core.eventLoop.switchReads.applying = true
        open(core)
        core.eventLoop.switchReads.applying = false
        #expect(core.focusedWindowID == opened)
        #expect(rank(core) == 0)
    }
}
