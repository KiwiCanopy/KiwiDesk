import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Which windows count when a hand-set size is checked (#4236), and
/// on which row: full screen, hidden, pocketed and re-filed ones, and
/// a check that has to wait.
@Suite("Who a hand-set size still divides (#4236)", .serialized)
@MainActor
struct EmptySizeRowTests {
    private let one = SpaceID("1")
    private let two = SpaceID("2")
    private let second = WindowID(2)
    private let third = WindowID(3)

    /// Windows 1–3 of three apps in Space 1 on Desktop 10, the split
    /// resized, and an empty Space 2.
    private func makeCore(_ mode: LayoutMode = .bsp) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-row-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        show(core, 10)
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.ensureSpace(two)
        core.state.workspaces.setMode(one, mode)
        core.state.workspaces.activate(one)
        for id: UInt32 in 1...3 {
            core.state.apply(.windowCreated(window(id)))
        }
        core.state.workspaces.withSpace(one) {
            $0.windows = (1...3).map { WindowID(UInt32($0)) }
        }
        core.writeSplitRatioH(0.6, for: one)
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: pid_t(id), appName: "A\(id)")
    }

    /// The screen shows `desktop`, or full-screen Space 50 in front.
    private func show(_ core: KiwiCore, _ desktop: SkyLight.SpaceID) {
        core.desktopMemory.shownSpaces = ["Main": desktop]
        core.desktopMemory.shownUserSpaces = ["Main": desktop != 50]
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(10, display: "Main", current: desktop == 10),
            authoritySpace(11, display: "Main", current: desktop == 11),
            authoritySpace(
                50,
                display: "Main",
                current: desktop == 50,
                isUser: false
            ),
        ]
    }

    private func ratio(
        _ core: KiwiCore,
        of space: SpaceID? = nil,
        on desktop: SkyLight.SpaceID = 10
    ) -> Double? {
        core.desktopMemory.sessionRatios[desktop]?[core.liveArrangement]?[
            space ?? one
        ]?.splitRatioH
    }

    private func close(_ core: KiwiCore, _ id: UInt32) {
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.handle(.windowDestroyed(WindowID(id), wasMinimized: false))
    }

    /// `id` leaves with its Desktop, which another one replaces.
    private func vanish(
        _ core: KiwiCore,
        _ id: UInt32,
        onto host: SkyLight.SpaceID
    ) throws {
        core.desktopMemory.readWindowSpace = { _ in .hosted(host) }
        core.handle(.windowDestroyed(WindowID(id), wasMinimized: false))
        try #require(core.state.awayWindows[WindowID(id)] != nil)
    }

    @Test("a hidden window's own weight ends with its last neighbour")
    func hiddenWeightEnds() {
        let core = makeCore(.stack)
        core.state.workspaces.withSpace(one) {
            $0.stackWeights = [self.second: 2]
        }
        core.handle(.windowHidden(second))
        close(core, 3)
        core.handle(.windowCreated(window(2)))
        #expect(core.state.workspaces[one]?.windows.contains(second) == true)
        #expect(core.state.workspaces[one]?.stackWeights == [:])
    }

    @Test("so does one whose neighbour closes on a hidden Desktop")
    func awayWeightEnds() throws {
        let core = makeCore(.stack)
        core.state.workspaces.withSpace(one) {
            $0.stackWeights = [self.second: 2]
        }
        show(core, 11)
        for id: UInt32 in 1...3 { try vanish(core, id, onto: 10) }
        let host = AwayHosts(10, [1, 2])
        core.fold(host.census, pruning: true)
        try #require(core.state.awayWindows[third] == nil)
        show(core, 10)
        core.handle(.windowCreated(window(1)))
        core.handle(.windowCreated(window(2)))
        #expect(core.state.workspaces[one]?.stackWeights == [:])
    }

    @Test("a hidden app's exit checks the Desktop it left")
    func hiddenExitElsewhere() throws {
        let core = makeCore()
        close(core, 3)
        core.handle(.windowHidden(second))
        show(core, 11)
        try vanish(core, 1, onto: 10)
        core.writeSplitRatioH(0.7, for: one)
        core.handle(.appTerminated(pid: 2))
        #expect(ratio(core) == nil)
        #expect(ratio(core, on: 11) == 0.7)
    }

    @Test("a full-screen window counts while it is in front")
    func fullScreenInFront() throws {
        let core = makeCore()
        core.state.apply(.windowFullscreenChanged(third, isFullscreen: true))
        show(core, 50)
        for id: UInt32 in 1...2 { try vanish(core, id, onto: 10) }
        core.fold(AwayHosts(10, [2]).census, pruning: true)
        try #require(core.state.awayWindows[WindowID(1)] == nil)
        #expect(ratio(core) == 0.6)
        core.fold(AwayHosts(10, []).census, pruning: true)
        #expect(ratio(core) == nil)
    }

    /// Hosted on its own Space, it reads as off every shown Desktop.
    @Test("a full-screen window holds no check back")
    func fullScreenHoldsNothingBack() {
        let core = makeCore()
        core.state.apply(.windowFullscreenChanged(third, isFullscreen: true))
        core.desktopMemory.readOffShown = { $0.contains(self.third) }
        close(core, 2)
        #expect(ratio(core) == 0.6)
        close(core, 1)
        #expect(ratio(core) == nil)
    }

    @Test("a check held by a late window is paid when that one leaves")
    func lateWindowPays() throws {
        let core = makeCore()
        core.desktopMemory.readOffShown = { $0.contains(self.third) }
        close(core, 2)
        #expect(!core.desktopMemory.owedSizeChecks.isEmpty)
        try vanish(core, 3, onto: 11)
        #expect(ratio(core) == nil)
        #expect(core.desktopMemory.owedSizeChecks.isEmpty)
    }

    /// The profile live at the close is not live when the pass runs.
    @Test("an owed check waits for the profile it belongs to")
    func owedCheckKeepsItsProfile() {
        let core = makeCore()
        close(core, 3)
        core.lastDesktopSwitch = Date()
        close(core, 2)
        core.lastDesktopSwitch = .distantPast
        core.desktopMemory.installing = .init(
            arrangement: .profile("B"),
            switching: true
        )
        core.payOwedSizeChecks()
        core.desktopMemory.installing = nil
        #expect(ratio(core) == 0.6)
        core.payOwedSizeChecks()
        #expect(ratio(core) == nil)
        #expect(core.desktopMemory.owedSizeChecks.isEmpty)
    }

    /// Windows 4 and 5 in Space 2, their split resized.
    private func fillSpaceTwo(_ core: KiwiCore) {
        core.state.workspaces.activate(two)
        for id: UInt32 in 4...5 {
            core.state.apply(.windowCreated(window(id)))
        }
        core.writeSplitRatioH(0.6, for: two)
    }

    @Test("a pocket window counts only in the Space it left")
    func pocketCountsOnce() {
        let core = makeCore()
        core.state.markPocketWindow(second)
        core.state.pocketWindow(second)
        fillSpaceTwo(core)
        core.state.workspaces.add(second, to: two)
        core.state.markPocketOut(second, cameFrom: nil)
        close(core, 5)
        #expect(ratio(core, of: two) == nil)
    }

    /// A profile switch files it in another Space, where it has no
    /// recorded place.
    @Test("a re-filed hidden window counts where it comes back")
    func refiledCounts() {
        let core = makeCore()
        core.handle(.windowHidden(second))
        fillSpaceTwo(core)
        let refiled = core.state.refileAway(of: second, to: two)
        #expect(refiled)
        close(core, 5)
        #expect(ratio(core, of: two) == 0.6)
    }
}

/// A census of `ids` up on one Desktop, 10 of the two shown elsewhere.
private struct AwayHosts {
    let census: DesktopCensus

    init(_ host: SkyLight.SpaceID, _ ids: [UInt32]) {
        census = DesktopCensus(
            hosts: Dictionary(
                uniqueKeysWithValues: ids.map {
                    (
                        WindowID($0),
                        .init(space: host, pid: pid_t($0), isUp: true)
                    )
                }
            ),
            shown: [11]
        )
    }
}
