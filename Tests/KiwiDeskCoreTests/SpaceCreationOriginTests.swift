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
