import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

// MARK: - Suite

/// Move here files into the Space shown on the screen KiwiHub
/// opened on, not the focused screen's (#2791). Topology: the
/// #888 fixture — Space 1 on screen 1 (Desktop 10 shown), Space 5
/// on screen 2 (Desktop 20 shown, Desktop 21 away).
@Suite("Move here targets KiwiHub's screen (#2791)", .serialized)
@MainActor
struct JumpMoveHereScreenTests {
    private let pid: pid_t = 900_100
    private let bundle = "app.test.notes"

    private func makeCore() -> KiwiCore {
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        for (id, name) in [(1, "A"), (2, "B")] {
            core.state.workspaces.upsertDisplay(
                Display(id: DisplayID(UInt32(id)), name: name, frame: .zero)
            )
        }
        for space in ["1", "2", "5"] {
            core.state.workspaces.ensureSpace(SpaceID(space))
        }
        core.state.workspaces.assign("1", to: DisplayID(1))
        core.state.workspaces.assign("2", to: DisplayID(1))
        core.state.workspaces.assign("5", to: DisplayID(2))
        core.state.workspaces.activate("1")
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Notes",
            appBundleID: bundle
        )
    }

    private func track(_ core: KiwiCore, _ id: UInt32, in space: String) {
        core.state.apply(.windowCreated(window(id)))
        core.state.workspaces.add(WindowID(id), to: SpaceID(space))
    }

    @Test("a tracked window lands in KiwiHub's screen's Space")
    func trackedLandsOnThePanelScreen() {
        let core = makeCore()
        track(core, 1, in: "1")
        core.state.workspaces.focus(WindowID(1), in: "1")
        track(core, 2, in: "2")
        #expect(core.moveHere(.window(WindowID(2)), on: core.hub(2)))
        #expect(core.state.workspaces.space(of: WindowID(2)) == "5")
        #expect(core.state.workspaces.activeSpace == "5")
        #expect(core.state.workspaces.lastFocused == WindowID(2))
    }

    /// A refusal switches nothing: the gate runs before the switch.
    @Test("a refused Move here leaves the focused screen active")
    func refusalSwitchesNothing() {
        let core = makeCore()
        track(core, 1, in: "1")
        var fullscreen = window(3)
        fullscreen.isFullscreen = true
        core.state.apply(.windowCreated(fullscreen))
        core.state.workspaces.add(WindowID(3), to: "2")
        #expect(!core.moveHere(.window(WindowID(3)), on: core.hub(2)))
        #expect(core.state.workspaces.activeSpace == "1")
        #expect(core.state.workspaces.space(of: WindowID(3)) == "2")
    }

    /// Read at the pick: screen 2 now shows Space 6, so that is
    /// where the window goes.
    @Test("the target is what the panel's screen shows at the pick")
    func targetIsReadAtThePick() {
        let core = makeCore()
        core.state.workspaces.assign("6", to: DisplayID(2))
        core.state.workspaces.show("6", on: DisplayID(2))
        track(core, 1, in: "1")
        track(core, 2, in: "2")
        #expect(core.moveHere(.window(WindowID(2)), on: core.hub(2)))
        #expect(core.state.workspaces.space(of: WindowID(2)) == "6")
        #expect(core.state.workspaces.activeSpace == "6")
    }

    /// The list names the Space the pick lands in, and judges its
    /// rows against it.
    @Test("the panel's list reads the same here as the move")
    func snapshotReadsTheSameHere() {
        let core = makeCore()
        track(core, 1, in: "1")
        core.state.workspaces.focus(WindowID(1), in: "1")
        track(core, 2, in: "1")
        track(core, 3, in: "5")
        let snapshot = core.jumpSnapshot(on: core.hub(2))
        #expect(snapshot.here == "5")
        let moves = Dictionary(
            uniqueKeysWithValues: snapshot.entries.map {
                ($0.target, $0.movesHere)
            }
        )
        #expect(moves[.window(WindowID(2))] == true)
        #expect(moves[.window(WindowID(3))] == false)
        #expect(core.jumpSnapshot().here == "1")
    }

    /// The pocket's take-out reads the active Space, so the panel's
    /// screen is entered first.
    @Test("a pocketed window comes out on KiwiHub's screen")
    func pocketComesOutOnThePanelScreen() {
        let core = makeCore()
        track(core, 1, in: "1")
        core.state.apply(.windowFocused(WindowID(1)))
        #expect(core.execute("pocket").isSuccess)
        #expect(core.state.pocketPhase(of: WindowID(1)) == .pocketed)
        #expect(core.moveHere(.window(WindowID(1)), on: core.hub(2)))
        #expect(core.state.workspaces.space(of: WindowID(1)) == "5")
        #expect(core.state.workspaces.activeSpace == "5")
    }

    /// Swap here from KiwiHub on screen 2 trades with screen 2's
    /// focus, not the focused screen's, and stays there (#2885 ▸
    /// Ruling 2).
    @Test("Swap here trades with the panel screen's window")
    func swapTradesWithThePanelScreen() {
        let core = makeCore()
        track(core, 1, in: "1")
        core.state.workspaces.focus(WindowID(1), in: "1")
        track(core, 3, in: "5")
        core.state.workspaces.focus(WindowID(3), in: "5")
        track(core, 2, in: "2")
        let row = core.jumpSnapshot(on: core.hub(2)).entries.first {
            $0.target == .window(WindowID(2))
        }
        #expect(row?.swapsHere == true)
        core.swapHere(.window(WindowID(2)), on: core.hub(2))
        #expect(core.state.workspaces.space(of: WindowID(2)) == "5")
        #expect(core.state.workspaces.space(of: WindowID(3)) == "2")
        #expect(core.state.workspaces.space(of: WindowID(1)) == "1")
        #expect(core.state.workspaces.activeSpace == "5")
        #expect(core.state.workspaces.lastFocused == WindowID(2))
    }

    /// An empty Space on the panel's screen falls back to the
    /// global focus, and you stay on the focused screen.
    @Test("Swap here from an empty screen trades with the focus")
    func swapFromAnEmptyScreen() {
        let core = makeCore()
        track(core, 1, in: "1")
        core.state.workspaces.focus(WindowID(1), in: "1")
        track(core, 2, in: "2")
        #expect(core.jumpSnapshot(on: core.hub(2)).swapsInHere == false)
        core.swapHere(.window(WindowID(2)), on: core.hub(2))
        #expect(core.state.workspaces.space(of: WindowID(2)) == "1")
        #expect(core.state.workspaces.space(of: WindowID(1)) == "2")
        #expect(core.state.workspaces.activeSpace == "1")
    }
}

extension KiwiCore {
    /// The area a test opens KiwiHub over on display `id`: its
    /// first area, the whole screen while it is not split (#3572).
    fileprivate func hub(_ id: UInt32) -> PlacementID {
        hubArea(DisplayID(id))
    }

    fileprivate func hubArea(_ display: DisplayID) -> PlacementID {
        state.workspaces.placementOrWhole(of: display)
    }
}
