import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A window back from the Dock takes its old place in the row it was
/// minimized from (#4236), and is a new window anywhere else, through
/// the real event handler.
@Suite("A minimized window's place (#4236)", .serialized)
@MainActor
struct MinimizedPlaceTests {
    private let one = SpaceID("1")
    private let two = SpaceID("2")
    private let master = WindowID(1)

    /// Windows 1–3 of three apps in Stack Space 1 on Desktop 10,
    /// window 9 in Space 2, the master ratio resized.
    private func makeCore(_ mode: LayoutMode = .stack) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-dock-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        show(core, 10)
        core.desktopMemory.readOffShown = { _ in false }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.ensureSpace(two)
        core.state.workspaces.setMode(one, mode)
        core.state.workspaces.activate(one)
        for id: UInt32 in [1, 2, 3, 9] {
            core.state.apply(.windowCreated(window(id)))
        }
        core.state.workspaces.add(WindowID(9), to: two)
        core.state.workspaces.withSpace(one) {
            $0.windows = [WindowID(1), WindowID(2), WindowID(3)]
        }
        core.writeMasterRatio(0.7, for: one)
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: pid_t(id), appName: "A\(id)")
    }

    private func show(_ core: KiwiCore, _ desktop: SkyLight.SpaceID) {
        core.desktopMemory.shownSpaces = ["Main": desktop]
        core.desktopMemory.shownUserSpaces = ["Main": true]
    }

    private func minimize(_ core: KiwiCore, _ id: UInt32) {
        core.handle(.windowDestroyed(WindowID(id), wasMinimized: true))
    }

    private func row(_ core: KiwiCore, _ space: SpaceID) -> [UInt32] {
        core.state.workspaces[space]?.windows.map(\.raw) ?? []
    }

    private func ratio(_ core: KiwiCore) -> Double? {
        core.desktopMemory.sessionRatios[10]?[core.liveArrangement]?[
            one
        ]?.masterRatio
    }

    @Test("a master takes the master area back, and the focus")
    func masterComesBack() {
        let core = makeCore()
        minimize(core, 1)
        #expect(row(core, one) == [2, 3])
        core.state.workspaces.focus(WindowID(3), in: one)
        core.handle(.windowCreated(window(1)))
        #expect(row(core, one) == [1, 2, 3])
        #expect(core.state.workspaces[one]?.focused == master)
        #expect(ratio(core) == 0.7)
        #expect(core.state.rememberedSpaces[master] == nil)
    }

    @Test("in the Dock it still counts, until its app quits")
    func countsUntilExit() {
        let core = makeCore()
        minimize(core, 3)
        minimize(core, 1)
        core.endEmptySizes(of: one)
        #expect(ratio(core) == 0.7)
        core.handle(.appTerminated(pid: 1))
        #expect(ratio(core) == 0.7)
        core.handle(.appTerminated(pid: 3))
        #expect(ratio(core) == nil)
    }

    @Test("restored in another Space it is a new window there")
    func elsewhereIsNew() {
        let core = makeCore()
        minimize(core, 1)
        minimize(core, 3)
        core.state.workspaces.activate(two)
        core.handle(.windowCreated(window(1)))
        #expect(row(core, two) == [9, 1])
        #expect(ratio(core) == 0.7)
        core.handle(.windowCreated(window(3)))
        #expect(row(core, one) == [2])
        // Neither is waited for in Space 1 any more.
        #expect(ratio(core) == nil)
    }

    @Test("restored on another Desktop it stops counting on the old one")
    func otherDesktop() {
        let core = makeCore()
        minimize(core, 3)
        core.state.workspaces.remove(WindowID(2))
        core.state.windows.remove(WindowID(2))
        core.state.workspaces.remove(master)
        core.state.windows.remove(master)
        #expect(ratio(core) == 0.7)
        show(core, 11)
        core.handle(.windowCreated(window(3)))
        #expect(row(core, one) == [3])
        #expect(ratio(core) == nil)
    }

    /// Window 2 heads a column with window 3 behind it.
    @Test("its Track column is lent, and given up where it goes elsewhere")
    func lentColumn() {
        for comesHome in [true, false] {
            let core = makeCore(.track)
            core.state.workspaces.withSpace(one) {
                $0.trackBreaks = [WindowID(1), WindowID(2)]
                $0.trackWeights = [WindowID(2): 1.5]
            }
            minimize(core, 2)
            #expect(core.state.workspaces[one]?.handedBreaks == [WindowID(3)])
            if !comesHome { core.state.workspaces.activate(two) }
            core.handle(.windowCreated(window(2)))
            let space = core.state.workspaces[one]
            let head = WindowID(comesHome ? 2 : 3)
            #expect(space?.handedBreaks == [])
            #expect(space?.trackBreaks == [WindowID(1), head])
            #expect(space?.trackWeights == [head: 1.5])
        }
    }

    @Test("it keeps no Space open, and its number is not reused for a hold")
    func holdsNoSpace() {
        let core = makeCore()
        minimize(core, 9)
        #expect(core.spaceHoldsNothing(two))
        #expect(!core.returningSpaces.contains(two))
        #expect(core.expectingSpaces.contains(two))
        core.forwardWindows(of: two, to: one)
        #expect(core.state.rememberedSpaces[WindowID(9)] == nil)
        #expect(core.state.departedOwners[WindowID(9)] == nil)
        #expect(!core.expectingSpaces.contains(two))
    }

    @Test("a place whose window is gone at boot is dropped")
    func goneAtBoot() {
        let core = makeCore()
        minimize(core, 1)
        minimize(core, 3)
        core.desktopMemory.readWindowSpace = {
            $0 == WindowID(1) ? .gone : .hosted(10)
        }
        core.retireGoneRestoredFilings()
        #expect(core.state.minimizedFrom(master) == nil)
        #expect(core.state.minimizedFrom(WindowID(3)) == one)
        #expect(ratio(core) == 0.7)
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.retireGoneRestoredFilings()
        #expect(ratio(core) == nil)
    }

    /// The close of a window in the Dock sends no event, so the next
    /// arrival finds it out, before the new window is placed.
    @Test("closed in the Dock, it stops counting at the next arrival")
    func closedInTheDock() {
        for reading in [WindowSpaceReading.gone, .unavailable, .hosted(10)] {
            let core = makeCore()
            minimize(core, 3)
            minimize(core, 1)
            core.desktopMemory.readWindowSpace = { _ in reading }
            #expect(ratio(core) == 0.7)
            core.handle(.windowCreated(window(4)))
            #expect((ratio(core) == nil) == (reading == .gone))
            #expect(
                (core.state.minimizedFrom(master) == nil)
                    == (reading == .gone)
            )
        }
    }

    /// The other profile's record names the master in Space 2.
    @Test("a profile switch leaves its place where it was")
    func switchKeepsThePlace() {
        let core = makeCore()
        core.state.profilePartitioning.record(
            [Space(id: two, windows: [master])],
            as: .profile("other")
        )
        minimize(core, 1)
        _ = core.restorePartitioning(
            of: .profile("other"),
            declaring: [one, two]
        )
        #expect(core.state.minimizedFrom(master) == one)
        core.handle(.windowCreated(window(1)))
        #expect(row(core, one) == [1, 2, 3])
    }

    @Test("it names no Space it will come back to")
    func promisesNoReturn() {
        let core = makeCore()
        minimize(core, 1)
        #expect(core.state.rememberedSpace(of: master) == nil)
        #expect(core.state.rememberedSpaces[master]?.space == one)
    }
}
