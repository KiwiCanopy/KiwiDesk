import Foundation
import Testing

@testable import KiwiDeskCore

/// Who made a Space decides where it stays (#3805): an act pins
/// it to the screen it was made on, a declaration leaves it
/// unpinned, following the main screen. `HeldSpaceDesk`'s docked
/// desk: Spaces 1 and 2 unpinned on the built-in, 3 and 4 pinned
/// to the DELL.
@Suite("A new Space is pinned where it was made (#3805)", .serialized)
@MainActor
struct SpaceCreationOriginTests {
    private let desk = HeldSpaceDesk()
    private let made = SpaceID(7)

    @Test("a command's Space is pinned to the active Space's screen")
    func commandPinsToTheActiveScreen() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.execute("create_space", args: [.string(made.raw)])
        #expect(core.spacePins[made] == desk.dell.fingerprint)
    }

    @Test("a command on the built-in pins there")
    func commandOnBuiltIn() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.execute("focus_space", args: [.string("1")])
        core.execute("create_space", args: [.string(made.raw)])
        #expect(core.spacePins[made] == desk.builtIn.fingerprint)
    }

    /// The bar's New Space names the area it was chosen in, which
    /// outranks the focus.
    @Test("the bar's New Space pins to its own area")
    func barPinsToItsArea() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        let area = try #require(
            core.state.workspaces.leadPlacement(of: desk.builtIn.id)
        )
        _ = core.createSpace([.string(made.raw)], in: area)
        #expect(core.spacePins[made] == desk.builtIn.fingerprint)
    }

    @Test("focusing an undeclared id pins it where it was asked")
    func focusPins() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.execute("focus_space", args: [.string(made.raw)])
        #expect(core.spacePins[made] == desk.dell.fingerprint)
    }

    /// The sticky gate is told the screen before the move, read off
    /// the focused window; the filing moves that window into the new
    /// Space, so a screen read after it would name the main screen.
    @Test("a move pins the Space where its gate said it lands")
    func moveLandsWhereTheGateSaid() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        let moved = try #require(core.focusedWindowID)
        #expect(core.state.workspaces.space(of: moved) == SpaceID(3))
        let gate = core.landingDisplay(
            of: made,
            origin: .act(in: core.actArea)
        )
        #expect(gate == desk.dell.id)
        core.execute("move_to_space", args: [.string(made.raw)])
        #expect(core.state.workspaces.space(of: moved) == made)
        #expect(core.state.workspaces.display(of: made) == gate)
        #expect(core.spacePins[made] == desk.dell.fingerprint)
    }

    /// The sticky gate itself, through the verb: a screen-sticky
    /// window is already on every Space of its screen, so a move
    /// to a new Space made on that screen is refused and makes
    /// nothing. A gate told a declaration names the main built-in
    /// and lets the move through.
    @Test("the sticky gate refuses a move that lands on its screen")
    func stickyGateNamesTheLanding() throws {
        let saved = PositionalDisplays.mainIDOverride
        defer { PositionalDisplays.mainIDOverride = saved }
        let core = try desk.docked()
        // After the build: `makeTestCore` sets its own main.
        let builtIn = desk.builtIn.id
        PositionalDisplays.mainIDOverride = { builtIn }
        core.execute("focus_space", args: [.string("3")])
        let moved = try #require(core.focusedWindowID)
        #expect(core.execute("make_display_sticky").isSuccess)
        core.execute("move_to_space", args: [.string(made.raw)])
        #expect(core.state.workspaces.space(of: moved) == SpaceID(3))
        #expect(core.state.workspaces[made] == nil)
    }

    /// Gather, the Space Bar drop, a rider or a restore files into a
    /// Space it did not make by an act: the net places it, unpinned.
    @Test("a filing that is no act leaves the Space unpinned")
    func plainFilingDeclares() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.fileMembership(WindowID(13), into: made, from: SpaceID(1))
        #expect(core.state.workspaces[made] != nil)
        #expect(core.spacePins[made] == nil)
        let other = SpaceID(8)
        core.fileMembership(
            WindowID(12),
            into: other,
            from: SpaceID(4),
            restoring: true
        )
        #expect(core.spacePins[other] == nil)
    }

    /// A call during a config load is a declaration: `init.lua`'s
    /// Space follows the main screen.
    @Test("a call during a config load stays unpinned")
    func configLoadDeclares() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.configLoading = true
        core.execute("create_space", args: [.string(made.raw)])
        core.configLoading = false
        #expect(core.spacePins[made] == nil)
        #expect(core.state.workspaces[made] != nil)
    }

    /// Naming an existing Space makes nothing, so nothing is
    /// pinned: an unpinned Space keeps following main.
    @Test("an existing Space is left as it was")
    func existingIsUntouched() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.execute("create_space", args: [.string("2")])
        #expect(core.spacePins[SpaceID(2)] == nil)
        #expect(core.spacePins[SpaceID(3)] == desk.dell.fingerprint)
    }
}
