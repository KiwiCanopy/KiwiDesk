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

    @Test("a pocketed window released into its Space has its share")
    func pocketReturnsShare() {
        let core = makeCore()
        core.setSpaceMode(one, .stack, keepingSizes: false)
        core.state.workspaces.withSpace(one) {
            $0.stackWeights = [self.away: 2]
        }
        core.state.markPocketWindow(away)
        core.state.pocketWindow(away)
        #expect(core.state.workspaces[one]?.stackWeights == [:])
        core.unmarkPocketWindow(away)
        #expect(core.state.workspaces[one]?.windows.contains(away) == true)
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
        core.lastDesktopSwitch = Date()
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.handle(.windowDestroyed(away, wasMinimized: false))
        #expect(ratio(core) == 0.6)
        core.lastDesktopSwitch = .distantPast
        core.payOwedSizeChecks()
        #expect(ratio(core) == nil)
        #expect(core.desktopMemory.owedSizeChecks.isEmpty)
    }
}
