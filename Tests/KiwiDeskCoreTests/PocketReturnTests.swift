import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A window unmarked in the row it left goes back to its place, with
/// its column and its sizes (#4236); anywhere else it joins the end.
@Suite("The way back from the pocket (#4236)", .serialized)
@MainActor
struct PocketReturnTests {
    let one = SpaceID("1")
    let two = SpaceID("2")
    let first = WindowID(1)
    let second = WindowID(2)
    let third = WindowID(3)

    /// Windows 1–`count` in Space 1, and an empty Space 2.
    func makeCore(_ mode: LayoutMode, count: UInt32 = 2) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-back-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.ensureSpace(two)
        core.state.workspaces.setMode(one, mode)
        core.state.workspaces.activate(one)
        for id in 1...count { open(core, id) }
        core.state.workspaces.withSpace(one) {
            $0.windows = (1...count).map { WindowID($0) }
            $0.trackBreaks = mode == .track ? Set($0.windows) : []
        }
        return core
    }

    func open(_ core: KiwiCore, _ id: UInt32) {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(id),
                    pid: pid_t(id),
                    appName: "app\(id)",
                    appBundleID: "app\(id)",
                    title: "w\(id)",
                    frame: CGRect(x: 0, y: 0, width: 400, height: 300),
                    isFloating: false
                )
            )
        )
    }

    func pocket(_ core: KiwiCore, _ id: WindowID) {
        core.markAsPocketWindow(id, retiling: false)
        core.state.pocketWindow(id)
    }

    func row(_ core: KiwiCore, _ space: SpaceID? = nil) -> [WindowID] {
        core.state.workspaces[space ?? one]?.windows ?? []
    }

    /// A hand float is the premise: its Tile leaves it in its place.
    @Test("a Tile keeps a hand float's place in the row")
    func tileKeepsThePlace() {
        let core = makeCore(.bsp, count: 3)
        #expect(core.setFloating(first, true).isSuccess)
        #expect(core.setFloating(first, false).isSuccess)
        #expect(row(core) == [first, second, third])
    }

    @Test("BSP: the split's owner owns it again")
    func bspSplitComesBack() {
        let core = makeCore(.bsp)
        core.writeBspSplit(0.7, owner: first, sideBySide: true, for: one)
        pocket(core, first)
        core.unmarkPocketWindow(first)
        #expect(row(core) == [first, second])
        #expect(
            core.sessionRatios(of: one).bspSplits?
                .ratio(of: first, sideBySide: true) == 0.7
        )
        #expect(core.state.windows[first]?.isFloating == false)
    }

    @Test(
        "Track: either window heads its own column again",
        arguments: [1, 2]
    )
    func trackColumnComesBack(id: UInt32) {
        let core = makeCore(.track)
        core.state.workspaces.withSpace(one) {
            $0.trackWeights = [self.first: 1.5]
        }
        pocket(core, WindowID(id))
        core.unmarkPocketWindow(WindowID(id))
        #expect(row(core) == [first, second])
        let space = core.state.workspaces[one]
        #expect(space?.trackBreaks == [first, second])
        #expect(space?.trackWeights == [first: 1.5])
    }

    /// Window 1 heads a column it shares with window 2.
    func sharedColumn() -> KiwiCore {
        let core = makeCore(.track, count: 3)
        core.state.workspaces.withSpace(one) {
            $0.trackBreaks = [self.first, self.third]
            $0.trackWeights = [self.first: 1.5]
        }
        return core
    }

    @Test("Track: a head takes its column back from the next window")
    func sharedColumnComesBack() {
        let core = sharedColumn()
        pocket(core, first)
        #expect(core.state.workspaces[one]?.trackBreaks == [second, third])
        core.unmarkPocketWindow(first)
        let space = core.state.workspaces[one]
        #expect(space?.windows == [first, second, third])
        #expect(space?.trackBreaks == [first, third])
        #expect(space?.trackWeights == [first: 1.5])
        #expect(space?.handedBreaks == [])
    }

    @Test("a head that returns elsewhere leaves its column behind")
    func columnIsGivenUp() {
        let core = sharedColumn()
        pocket(core, first)
        #expect(core.state.workspaces[one]?.handedBreaks == [second])
        core.state.workspaces.activate(two)
        core.unmarkPocketWindow(first)
        #expect(row(core, two) == [first])
        let space = core.state.workspaces[one]
        #expect(space?.trackBreaks == [second, third])
        #expect(space?.trackWeights == [second: 1.5])
        #expect(space?.handedBreaks == [])
    }

    @Test("a head that closes in the pocket leaves its column behind")
    func closeGivesTheColumnUp() {
        let core = sharedColumn()
        pocket(core, first)
        core.handle(.windowDestroyed(first, wasMinimized: false))
        let space = core.state.workspaces[one]
        #expect(space?.trackBreaks == [second, third])
        #expect(space?.handedBreaks == [])
    }

    @Test("the width survives its holder leaving too")
    func widthWaitsForTheHead() {
        let core = sharedColumn()
        pocket(core, first)
        core.handle(.windowHidden(second))
        core.unmarkPocketWindow(first)
        let space = core.state.workspaces[one]
        #expect(space?.windows == [first, third])
        #expect(space?.trackBreaks == [first, third])
        #expect(space?.trackWeights == [first: 1.5])
    }

    @Test("the rank rule places it in a row that changed meanwhile")
    func changedRow() {
        let core = makeCore(.bsp, count: 3)
        pocket(core, second)
        core.handle(.windowDestroyed(first, wasMinimized: false))
        open(core, 4)
        core.unmarkPocketWindow(second)
        let ids = row(core)
        #expect(Set(ids) == [second, third, WindowID(4)])
        #expect(ids.firstIndex(of: second) == 0)
    }

    /// Taken out it floats at the row's end; its place stays vacant
    /// for the ranks of the windows that leave meanwhile.
    @Test("a window taken out first goes back all the same")
    func outOfThePocket() {
        let core = makeCore(.stack, count: 3)
        core.writeMasterRatio(0.7, for: one)
        pocket(core, first)
        #expect(core.takePocketOut(first))
        #expect(row(core) == [second, third, first])
        #expect(core.state.windows[first]?.isFloating == true)
        core.handle(.windowHidden(third))
        core.unmarkPocketWindow(first)
        #expect(row(core) == [first, second])
        #expect(core.sessionRatios(of: one).masterRatio == 0.7)
        open(core, 3)
        #expect(row(core) == [first, second, third])
    }

    @Test("a window that floated when marked joins the end")
    func markedFloating() {
        let core = makeCore(.bsp, count: 3)
        core.state.windows.setFloating(first, true)
        pocket(core, first)
        core.unmarkPocketWindow(first)
        #expect(row(core) == [second, third, first])
    }

    @Test("under another profile it joins the end")
    func otherProfile() {
        let core = makeCore(.bsp, count: 3)
        pocket(core, first)
        core.state.pocket[0].place?.arrangement = .profile("Other")
        core.unmarkPocketWindow(first)
        #expect(row(core) == [second, third, first])
    }

    @Test("on another Desktop it joins the end")
    func otherDesktop() {
        let core = makeCore(.bsp, count: 3)
        pocket(core, first)
        core.state.pocket[0].place?.desktop = 99
        core.desktopMemory.shownSpaces = ["Main": 10]
        core.desktopMemory.shownUserSpaces = ["Main": true]
        core.unmarkPocketWindow(first)
        #expect(row(core) == [second, third, first])
    }

    /// The pocket as the in-place stop writes it.
    func carried(_ core: KiwiCore) -> [PocketSlot] {
        let snapshot = core.state.inPlaceSnapshot(
            monocleShown: [:],
            ratios: { _ in .init(entries: [:], drawn: SessionRatios()) }
        )
        return snapshot.pocket
    }

    @Test("an in-place restart keeps the lent column lent")
    func restartKeepsTheLoan() {
        let core = sharedColumn()
        pocket(core, first)
        let slots = carried(core)
        core.state.workspaces.withSpace(one) { $0.handedBreaks = [] }
        core.state.adoptPocket(slots)
        core.unmarkPocketWindow(first)
        #expect(core.state.workspaces[one]?.trackBreaks == [first, third])
    }

    @Test("but lends no column the holder made its own")
    func restartLendsNothingNew() {
        let core = sharedColumn()
        pocket(core, first)
        core.state.workspaces.withSpace(one) {
            $0.promoteHandedBreak(of: self.second)
        }
        #expect(carried(core)[0].place?.handedTo == nil)
    }

    @Test("a wake keeps the lent column lent")
    func wakeKeepsTheLoan() {
        let core = sharedColumn()
        pocket(core, first)
        core.restore(core.state.snapshot().droppingPending())
        core.unmarkPocketWindow(first)
        let space = core.state.workspaces[one]
        #expect(space?.trackBreaks == [first, third])
        #expect(space?.trackWeights == [first: 1.5])
    }

    /// Window 1's column goes to window 2, then window 2 goes into
    /// the pocket too, and window 1 closes.
    @Test("a holder in the pocket inherits the column")
    func pocketedHolderInherits() {
        let core = sharedColumn()
        core.state.workspaces.withSpace(one) {
            $0.windows = [self.third, self.first, self.second]
        }
        pocket(core, first)
        pocket(core, second)
        core.handle(.windowDestroyed(first, wasMinimized: false))
        core.unmarkPocketWindow(second)
        let space = core.state.workspaces[one]
        #expect(space?.windows == [third, second])
        #expect(space?.trackBreaks == [third, second])
        #expect(space?.trackWeights == [second: 1.5])
    }

    /// Out at the row's end, window 1 is lent window 3's column while
    /// window 3 is hidden.
    @Test("leaving a lent column gives its head the width back")
    func lentWidthGoesBack() {
        let core = makeCore(.track, count: 3)
        core.state.workspaces.withSpace(one) {
            $0.trackWeights = [self.third: 1.5]
        }
        pocket(core, first)
        #expect(core.takePocketOut(first))
        core.state.workspaces.withSpace(one) {
            $0.trackBreaks.remove(self.first)
        }
        core.handle(.windowHidden(third))
        core.unmarkPocketWindow(first)
        open(core, 3)
        let space = core.state.workspaces[one]
        #expect(space?.windows == [first, second, third])
        #expect(space?.trackBreaks == [first, second, third])
        #expect(space?.trackWeights == [third: 1.5])
    }

    @Test("one member holds one loan")
    func newLoanEndsTheOld() {
        let core = sharedColumn()
        pocket(core, first)
        core.state.workspaces.withSpace(one) {
            $0.windows = [self.third, self.second]
            $0.trackBreaks = [self.third]
            $0.handedBreaks = []
            $0.trackWeights = [:]
        }
        core.handle(.windowHidden(third))
        #expect(core.state.departedSlots[third]?.handedTo == second)
        core.unmarkPocketWindow(first)
        #expect(core.state.workspaces[one]?.handedBreaks == [second])
        #expect(
            core.state.workspaces[one]?.trackBreaks == [first, second]
        )
    }

    @Test("undo has no step across the return")
    func returnClearsTheHistory() {
        let core = makeCore(.stack, count: 3)
        pocket(core, first)
        #expect(core.takePocketOut(first))
        #expect(
            core.execute(
                "toggle_pocket_window",
                args: [.string("1")]
            ).isSuccess
        )
        #expect(row(core) == [first, second, third])
        _ = core.execute("undo_layout")
        #expect(row(core) == [first, second, third])
    }
}
