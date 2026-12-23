import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// Monocle's shown-member hold follows its Space's renumber and
/// ends with its Space (#4001): a float in front of a held Monocle
/// Space keeps the member the user was on.
@Suite("Held Space Monocle hold (#4001)", .serialized)
@MainActor
struct HeldSpaceMonocleTests {
    private let desk = HeldSpaceDesk()
    private let shown = WindowID(11)
    private let float = WindowID(30)

    /// Docked with the DELL's 3 in Monocle showing window 11 and
    /// a float focused over it. 10 heads the row, so a lost hold
    /// cannot read as 11 by position.
    private func dockedMonocle() throws -> KiwiCore {
        let core = try desk.docked()
        var profile = try core.profiles.read(name: "desk")
        profile.spaceModes[SpaceID(3)] = .monocle
        try core.profiles.write(profile)
        core.state.workspaces.setMode(SpaceID(3), .monocle)
        var window = ManagedWindow(id: float, pid: 4, appName: "Float")
        window.isFloating = true
        core.state.windows.upsert(window)
        core.state.workspaces.add(float, to: SpaceID(3))
        core.state.workspaces.withSpace(SpaceID(3)) { $0.focused = float }
        core.tiler.monocleShownMembers[SpaceID(3)] = shown
        try #require(anchor(core, 3) == shown)
        return core
    }

    /// The member the layout input of `space` shows.
    private func anchor(_ core: KiwiCore, _ space: Int) throws -> WindowID? {
        let space = try #require(core.state.workspaces[SpaceID(space)])
        let screen = try #require(NSScreen.screens.first)
        return core.tiler.layoutInput(
            state: core.state,
            space: space,
            screen: screen
        ).context.focused
    }

    @Test("a hold's renumber keeps the shown member")
    func holdKeepsTheShownMember() throws {
        let core = try dockedMonocle()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces[SpaceID(5)]?.name == SpaceID(3))
        #expect(try anchor(core, 5) == shown)
        #expect(core.tiler.monocleShownMembers[SpaceID(3)] == nil)
    }

    @Test("a held Space going home keeps the shown member")
    func goHomeKeepsTheShownMember() throws {
        let core = try dockedMonocle()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces[SpaceID(5)]?.name == SpaceID(3))
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        try #require(core.state.heldSpaces.isEmpty)
        core.state.workspaces.withSpace(SpaceID(3)) { $0.focused = float }
        #expect(try anchor(core, 3) == shown)
        #expect(core.tiler.monocleShownMembers[SpaceID(5)] == nil)
    }

    @Test("a dropped Space's hold ends with it")
    func dropForgetsTheHold() throws {
        let core = try dockedMonocle()
        core.forwardWindows(of: SpaceID(3), to: SpaceID(1))
        #expect(core.tiler.monocleShownMembers[SpaceID(3)] == nil)
    }
}
