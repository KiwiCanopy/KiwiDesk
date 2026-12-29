import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Hand-set sizes end on the row a window leaves (#4236): by its
/// app's exit, a close on a Desktop no screen shows, a move to
/// another Space, and a move to another Desktop once seen there.
@Suite("Empty hand-set sizes past a plain close (#4236)", .serialized)
@MainActor
struct EmptySizeAwayTests {
    private let one = SpaceID("1")
    private let away = WindowID(2)

    /// Windows 1 and 2 of two apps in Space 1 on Desktop 10, the
    /// split between them resized.
    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-away-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        show(core, 10)
        core.desktopMemory.readOffShown = { _ in false }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.ensureSpace(SpaceID("2"))
        core.state.workspaces.activate(one)
        for id: UInt32 in 1...2 {
            core.state.apply(.windowCreated(window(id)))
        }
        core.writeSplitRatioH(0.6, for: one)
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: pid_t(id), appName: "A\(id)")
    }

    private func show(_ core: KiwiCore, _ desktop: SkyLight.SpaceID) {
        core.desktopMemory.shownSpaces = ["Main": desktop]
        core.desktopMemory.shownUserSpaces = ["Main": true]
    }

    private func ratio(
        _ core: KiwiCore,
        on desktop: SkyLight.SpaceID = 10
    ) -> Double? {
        core.desktopMemory.sessionRatios[desktop]?[core.liveArrangement]?[
            one
        ]?.splitRatioH
    }

    /// Window 2 leaves for a Desktop no screen shows.
    private func vanish(_ core: KiwiCore, onto host: SkyLight.SpaceID) {
        core.desktopMemory.readWindowSpace = { _ in .hosted(host) }
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(10, display: "Main", current: true),
            authoritySpace(11, display: "Main"),
        ]
        core.handle(.windowDestroyed(away, wasMinimized: false))
    }

    private func census(_ host: SkyLight.SpaceID?) -> DesktopCensus {
        DesktopCensus(
            hosts: host.map {
                [away: .init(space: $0, pid: 2, isUp: true)]
            } ?? [:],
            shown: [10]
        )
    }

    @Test("a hidden app's exit ends them")
    func hiddenAppExit() {
        let core = makeCore()
        core.handle(.windowHidden(away))
        #expect(ratio(core) == 0.6)
        core.handle(.appTerminated(pid: 2))
        #expect(ratio(core) == nil)
    }

    @Test("a pocketed window counts until it is closed")
    func pocketedCounts() {
        let core = makeCore()
        core.state.markPocketWindow(away)
        core.state.pocketWindow(away)
        core.endEmptySizes(of: one)
        #expect(ratio(core) == 0.6)
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.handle(.windowDestroyed(away, wasMinimized: false))
        #expect(ratio(core) == nil)
    }

    /// It shares its area: alone there a weight divides nothing.
    /// Marked with no Desktop read, as on a screen just plugged in.
    @Test("a pocketed window released into its Space has its share")
    func pocketReturnsShare() {
        let core = makeCore()
        core.state.apply(.windowCreated(window(3)))
        core.setSpaceMode(one, .stack, keepingSizes: false)
        let ids = [WindowID(1), away, WindowID(3)]
        core.state.workspaces.withSpace(one) {
            $0.windows = ids
            $0.stackWeights = [self.away: 2]
        }
        core.state.markPocketWindow(away)
        core.state.pocketWindow(away)
        #expect(core.state.workspaces[one]?.stackWeights == [:])
        core.unmarkPocketWindow(away)
        #expect(core.state.workspaces[one]?.windows == ids)
        #expect(core.state.workspaces[one]?.stackWeights == [away: 2])
    }

    @Test("one released into another Space ends the sizes it left")
    func pocketReleasedElsewhere() {
        let core = makeCore()
        core.state.markPocketWindow(away)
        core.state.pocketWindow(away)
        core.state.workspaces.activate(SpaceID("2"))
        core.unmarkPocketWindow(away)
        #expect(core.state.workspaces.space(of: away) == SpaceID("2"))
        #expect(ratio(core) == nil)
    }

    @Test("a move to another Space ends them where it left")
    func moveToSpace() {
        let core = makeCore()
        core.state.workspaces.focus(away, in: one)
        #expect(
            core.execute("move_to_space", args: [.string("2")]).isSuccess
        )
        #expect(core.state.workspaces.space(of: away) == SpaceID("2"))
        #expect(ratio(core) == nil)
    }

    @Test("a close on a hidden Desktop ends that Desktop's alone")
    func closeOnHiddenDesktop() throws {
        let core = makeCore()
        // Desktop 11 holds window 2 alone, resized while it had two.
        core.endEmptySizes(of: one)
        show(core, 11)
        core.writeSplitRatioH(0.7, for: one)
        show(core, 10)
        vanish(core, onto: 11)
        try #require(core.state.awayWindows[away] != nil)
        #expect(ratio(core, on: 11) == 0.7)
        core.fold(census(nil), pruning: true)
        try #require(core.state.awayWindows[away] == nil)
        #expect(ratio(core, on: 11) == nil)
    }

    @Test("a moved window counts until it is seen on the other Desktop")
    func movedWindowEndsOnSight() throws {
        let core = makeCore()
        core.noteSizesLeft(by: away, from: one, on: 10, to: 11)
        #expect(ratio(core) == 0.6)
        // Read once more where it still is.
        core.paySizesLeft(by: away, seenOn: 10)
        vanish(core, onto: 11)
        try #require(core.state.awayWindows[away] != nil)
        #expect(ratio(core) == nil)
        #expect(core.desktopMemory.sizesLeft.isEmpty)
    }

    /// The window never lands on 11: it stays counted on 10, and its
    /// close there still ends the sizes.
    @Test("a move that never completes holds nothing for ever")
    func unfinishedMove() {
        let core = makeCore()
        core.noteSizesLeft(by: away, from: one, on: 10, to: 11)
        core.paySizesLeft(by: away, seenOn: 10)
        #expect(ratio(core) == 0.6)
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.handle(.windowDestroyed(away, wasMinimized: false))
        #expect(ratio(core) == nil)
        #expect(core.desktopMemory.sizesLeft.isEmpty)
    }

    @Test("a check inside a Desktop switch waits for the pass after it")
    func switchHoldsTheCheck() {
        let core = makeCore()
        // Read, or a close inside a switch passes for a departure.
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(10, display: "Main", current: true)
        ]
        core.lastDesktopSwitch = Date()
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.handle(.windowDestroyed(away, wasMinimized: false))
        #expect(ratio(core) == 0.6)
        #expect(
            core.desktopMemory.owedSizeChecks
                == [SizeCheck(owner: nil, space: one, desktop: 10)]
        )
        core.lastDesktopSwitch = .distantPast
        core.payOwedSizeChecks()
        #expect(ratio(core) == nil)
        #expect(core.desktopMemory.owedSizeChecks.isEmpty)
    }

    @Test("a filing given up at boot ends them")
    func filingGivenUp() {
        let core = makeCore()
        let lost = WindowID(9)
        core.state.workspaces.remove(away)
        core.state.windows.remove(away)
        core.state.refilePending([lost], in: one)
        core.endEmptySizes(of: one)
        #expect(ratio(core) == 0.6)
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.retireGoneRestoredFilings()
        #expect(ratio(core) == nil)
    }

    /// Profile B filed windows 1 and 2 in its Space 1 and split them;
    /// window 2 closes while another arrangement is live.
    @Test("a profile that is not live is checked when it is applied")
    func otherProfileIsOwed() {
        let core = makeCore()
        let other = HeldOrigin.Arrangement.profile("B")
        let applied = DesktopMemory.Installing(
            arrangement: other,
            switching: true
        )
        core.desktopMemory.installing = applied
        core.writeSplitRatioH(0.7, for: one)
        core.desktopMemory.installing = nil
        core.state.profilePartitioning.record(
            [Space(id: one, windows: [WindowID(1), away])],
            as: other
        )
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.handle(.windowDestroyed(away, wasMinimized: false))
        core.payOwedSizeChecks()
        #expect(
            core.desktopMemory.owedSizeChecks
                == [SizeCheck(owner: other, space: one, desktop: 10)]
        )
        core.desktopMemory.installing = applied
        #expect(core.sessionRatios(of: one).splitRatioH == 0.7)
        core.payOwedSizeChecks()
        #expect(core.sessionRatios(of: one).splitRatioH == nil)
        #expect(core.desktopMemory.owedSizeChecks.isEmpty)
    }

    /// A check owed with no Desktop named waits when window 3 closes
    /// on the one shown, whose steps must still lose the weight.
    @Test("a check with no Desktop named holds no step back")
    func unnamedCheckHoldsNoStep() throws {
        let core = makeCore()
        core.setSpaceMode(one, .stack, keepingSizes: false)
        core.state.apply(.windowCreated(window(3)))
        core.state.workspaces.focus(WindowID(1), in: one)
        core.state.workspaces.withSpace(one) {
            $0.windows = [WindowID(1), self.away, WindowID(3)]
            $0.stackWeights = [self.away: 2]
        }
        try #require(core.execute("swap", args: [.string("right")]).isSuccess)
        core.desktopMemory.owedSizeChecks = [
            SizeCheck(owner: nil, space: one, desktop: nil)
        ]
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.handle(.windowDestroyed(WindowID(3), wasMinimized: false))
        #expect(core.state.workspaces[one]?.stackWeights == [:])
        let row = core.state.workspaces[one]?.windows
        #expect(core.execute("undo_layout").isSuccess)
        #expect(core.state.workspaces[one]?.windows != row)
    }

    @Test("a check follows its profile's rename and ends with it")
    func checksFollowTheProfile() {
        let core = makeCore()
        let check = SizeCheck(owner: .profile("B"), space: one, desktop: 10)
        core.desktopMemory.owedSizeChecks = [check]
        core.desktopMemory.sizesLeft = [away: check]
        var slot = PocketSlot(window: away, phase: .pocketed)
        slot.place = .init(space: one, arrangement: .profile("B"))
        core.state.pocket = [slot]
        core.rekeySizeChecks(profile: "B", to: "C")
        #expect(
            core.state.pocketSlot(of: away)?.place?.arrangement
                == .profile("C")
        )
        let renamed = SizeCheck(owner: .profile("C"), space: one, desktop: 10)
        #expect(core.desktopMemory.owedSizeChecks == [renamed])
        #expect(core.desktopMemory.sizesLeft == [away: renamed])
        core.forgetArrangementSession(.profile("C"))
        #expect(core.state.pocketSlot(of: away)?.place == nil)
        #expect(core.desktopMemory.owedSizeChecks.isEmpty)
        #expect(core.desktopMemory.sizesLeft.isEmpty)
    }

    @Test("a moved window back where it was has left nothing")
    func returnSettlesTheMove() {
        let core = makeCore()
        core.noteSizesLeft(by: away, from: one, on: 10, to: 11)
        core.handle(.windowHidden(away))
        core.handle(.windowCreated(window(2)))
        #expect(core.desktopMemory.sizesLeft.isEmpty)
        #expect(ratio(core) == 0.6)
    }

    @Test("a master count that takes every window ends the ratio")
    func masterCountEndsRatio() {
        let core = makeCore()
        core.setSpaceMode(one, .stack, keepingSizes: false)
        core.writeMasterRatio(0.7, for: one)
        #expect(
            core.execute("stack.set_master_count", args: [.number(1)])
                .isSuccess
        )
        #expect(core.sessionRatios(of: one).masterRatio == 0.7)
        #expect(
            core.execute("stack.set_master_count", args: [.number(2)])
                .isSuccess
        )
        #expect(core.sessionRatios(of: one).masterRatio == nil)
    }

    /// Hidden window 3 quits, which ends window 2's weight with no
    /// event fold to rebase the history: the step taken before must
    /// lose it too, or undo finds a desk it never saw.
    @Test("an app's exit keeps the undo steps it still can")
    func exitKeepsHistory() throws {
        let core = makeCore()
        core.setSpaceMode(one, .stack, keepingSizes: false)
        core.state.apply(.windowCreated(window(3)))
        core.state.workspaces.focus(WindowID(1), in: one)
        core.state.workspaces.withSpace(one) {
            $0.windows = [WindowID(1), self.away, WindowID(3)]
            $0.stackWeights = [self.away: 2]
        }
        try #require(core.execute("swap", args: [.string("right")]).isSuccess)
        core.handle(.windowHidden(WindowID(3)))
        #expect(core.state.workspaces[one]?.stackWeights == [away: 2])
        core.handle(.appTerminated(pid: 3))
        #expect(core.state.workspaces[one]?.stackWeights == [:])
        let row = core.state.workspaces[one]?.windows
        #expect(core.execute("undo_layout").isSuccess)
        #expect(core.state.workspaces[one]?.windows != row)
        #expect(core.state.workspaces[one]?.stackWeights == [:])
    }
}
