import Foundation
import Testing

@testable import KiwiDeskCore

/// Which Desktop, profile and stored undo step a check reaches, and
/// which it leaves alone (#4236).
extension EmptySizeRowTests {
    @Test("a screen no switch filed keeps the sizes it draws")
    func unfiledScreenKeepsSizes() throws {
        let core = makeCore()
        let screen = UUID().uuidString
        core.desktopMemory.shownSpaces = [screen: 10]
        core.desktopMemory.shownUserSpaces = [screen: true]
        try #require(core.shownDesktop(of: one) == .none)
        core.desktopMemory.tilingToggleDesktop = [one: 10]
        core.writeSplitRatioH(0.7, for: one)
        close(core, 3)
        #expect(core.sessionRatios(of: one).splitRatioH == 0.7)
        #expect(ratio(core) == 0.6)
        close(core, 2)
        #expect(core.sessionRatios(of: one).splitRatioH == nil)
        #expect(ratio(core) == 0.6)
    }

    @Test("a check behind another app's full screen names the Desktop")
    func coveredDesktopIsNamed() throws {
        let core = makeCore()
        close(core, 3)
        core.desktopMemory.tilingToggleDesktop = [one: 10]
        show(core, 50)
        core.handle(.windowHidden(second))
        try vanish(core, 1, onto: 10)
        #expect(ratio(core) == 0.6)
        core.handle(.appTerminated(pid: 2))
        #expect(ratio(core) == nil)
    }

    /// Desktop 11 has one window and a slot size set there, which
    /// stands; Desktop 10 loses its last pair.
    @Test("a close on a hidden Desktop leaves the shown one's steps")
    func hiddenCloseKeepsSteps() throws {
        let core = makeCore()
        show(core, 11)
        for id: UInt32 in 1...3 { try vanish(core, id, onto: 10) }
        core.state.apply(.windowCreated(window(4)))
        core.recordingLayoutStep("resize") {
            core.writeSplitRatioH(0.7, for: one)
        }
        core.fold(AwayHosts(10, [1]).census, pruning: true)
        try #require(ratio(core) == nil)
        #expect(ratio(core, on: 11) == 0.7)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(ratio(core, on: 11) == nil)
        #expect(core.execute("redo_layout").isSuccess)
        #expect(ratio(core, on: 11) == 0.7)
    }

    @Test("a step keeps a size while its check is owed")
    func owedCheckKeepsTheStep() throws {
        let core = makeCore(.stack)
        core.state.workspaces.focus(WindowID(1), in: one)
        core.state.workspaces.withSpace(one) {
            $0.stackWeights = [self.second: 2]
        }
        try #require(core.execute("swap", args: [.string("right")]).isSuccess)
        core.lastDesktopSwitch = Date()
        close(core, 3)
        #expect(core.state.workspaces[one]?.stackWeights == [second: 2])
        let row = core.state.workspaces[one]?.windows
        #expect(core.execute("undo_layout").isSuccess)
        #expect(core.state.workspaces[one]?.windows != row)
        #expect(core.state.workspaces[one]?.stackWeights == [second: 2])
        core.lastDesktopSwitch = .distantPast
        core.payOwedSizeChecks()
        #expect(core.state.workspaces[one]?.stackWeights == [:])
    }

    /// The live split is at its default already; the step to redo
    /// still holds the one set by hand.
    @Test("an exit ends a size only a step still holds")
    func exitEndsTheRedo() throws {
        let core = makeCore()
        core.desktopMemory.sessionRatios = [:]
        close(core, 3)
        core.recordingLayoutStep("resize") {
            core.writeSplitRatioH(0.7, for: one)
        }
        try #require(core.execute("undo_layout").isSuccess)
        try #require(ratio(core) == nil)
        core.handle(.windowHidden(second))
        core.handle(.appTerminated(pid: 2))
        _ = core.execute("redo_layout")
        #expect(ratio(core) == nil)
    }

    func applying(_ profile: String) -> DesktopMemory.Installing {
        .init(arrangement: .profile(profile), switching: true)
    }

    @Test("a pocket window closed under another profile frees its own")
    func pocketChecksItsProfile() {
        let core = makeCore()
        close(core, 3)
        core.markAsPocketWindow(second, retiling: false)
        core.state.pocketWindow(second)
        core.desktopMemory.installing = applying("B")
        close(core, 2)
        core.desktopMemory.installing = nil
        #expect(ratio(core) == 0.6)
        core.payOwedSizeChecks()
        #expect(ratio(core) == nil)
    }

    @Test("and holds no size of another profile's Space")
    func pocketHoldsNoOtherProfile() {
        let core = makeCore()
        core.markAsPocketWindow(second, retiling: false)
        core.state.pocketWindow(second)
        core.desktopMemory.installing = applying("B")
        core.writeSplitRatioH(0.7, for: one)
        close(core, 3)
        #expect(core.sessionRatios(of: one).splitRatioH == nil)
        #expect(ratio(core) == 0.6)
    }

    @Test("a re-filed float no user made still counts nowhere")
    func refiledFloatNeverCounts() {
        let core = makeCore()
        core.state.windows.setFloating(second, true)
        core.handle(.windowHidden(second))
        fillSpaceTwo(core)
        let refiled = core.state.refileAway(of: second, to: two)
        #expect(refiled)
        close(core, 5)
        #expect(ratio(core, of: two) == nil)
    }

    /// The profile that re-filed it may tile it.
    @Test("a re-filed float comes back placed as new")
    func refiledFloatIsPlacedAsNew() {
        let core = makeCore()
        core.state.windows.setFloating(second, true)
        core.handle(.windowHidden(second))
        fillSpaceTwo(core)
        let refiled = core.state.refileAway(of: second, to: two)
        #expect(refiled)
        core.state.spawnOverride[two] = .first
        core.state.apply(.windowCreated(window(2)))
        #expect(core.state.workspaces[two]?.windows.first == second)
    }

    /// Window 3 is away on Desktop 10 with no Space: it may be one
    /// of the row's.
    @Test("a check held by an unfiled window is still owed")
    func unfiledWindowOwesTheCheck() throws {
        let core = makeCore()
        show(core, 11)
        for id: UInt32 in 1...3 { try vanish(core, id, onto: 10) }
        core.state.rememberedSpaces[third] = nil
        core.fold(AwayHosts(10, [1, 3]).census, pruning: true)
        #expect(ratio(core) == 0.6)
        core.fold(AwayHosts(10, [1]).census, pruning: true)
        #expect(ratio(core) == nil)
    }

    @Test("a pocket window closed on a hidden Desktop frees its row")
    func awayPocketClose() throws {
        let core = makeCore()
        close(core, 3)
        core.markAsPocketWindow(second, retiling: false)
        core.state.pocketWindow(second)
        show(core, 11)
        for id: UInt32 in 1...2 { try vanish(core, id, onto: 10) }
        #expect(ratio(core) == 0.6)
        core.fold(AwayHosts(10, [1]).census, pruning: true)
        #expect(ratio(core) == nil)
    }

    /// Space 4's only window is in the pocket, so the Space reads as
    /// empty.
    @Test("a held renumber avoids a Space a pocket window left")
    func renumberAvoidsPocketSpace() {
        let core = makeCore()
        let held = SpaceID("3")
        core.state.workspaces.ensureSpace(held)
        core.state.heldSpaces[held] = HeldOrigin(
            name: held,
            screen: "gone",
            icon: nil,
            arrangement: .profile("Other")
        )
        core.markAsPocketWindow(second, retiling: false)
        core.state.pocketWindow(second)
        core.state.pocket[0].place?.space = SpaceID("4")
        core.reclaimHeldNames(declared: [held], into: .profile("Here"))
        #expect(core.state.heldSpaces.keys.map(\.raw) == ["5"])
    }

    /// Space 2 is empty but for the pocket window that left it, so
    /// the next number would be 2.
    @Test("and so does a Space held as its screen goes")
    func holdAvoidsPocketSpace() {
        let core = makeCore()
        core.markAsPocketWindow(second, retiling: false)
        core.state.pocketWindow(second)
        core.state.pocket[0].place?.space = two
        core.spacePins[one] = "gone"
        core.holdDepartingSpaces(
            declared: [one],
            icons: [:],
            temporaries: []
        )
        #expect(core.state.heldSpaces.keys.map(\.raw) == ["3"])
    }

    /// The pocket is adopted after the holds, so only the snapshot
    /// names the place.
    @Test("and one renumbered as KiwiDesk starts")
    func bootAvoidsPocketSpace() throws {
        let old = makeCore()
        old.state.heldSpaces[one] = HeldOrigin(
            name: one,
            screen: "gone",
            icon: nil,
            arrangement: .profile("Other")
        )
        var snapshot = old.state.snapshot()
        try #require(snapshot.spaces.contains { $0.held != nil })
        var slot = PocketSlot(window: WindowID(9), phase: .pocketed)
        slot.place = .init(space: SpaceID("3"), rank: 0)
        snapshot.pocket = [slot]
        let plan = makeCore().restoreHeldSpaces(from: snapshot)
        #expect(plan.remembered.keys.map(\.raw) == ["4"])
    }
}
