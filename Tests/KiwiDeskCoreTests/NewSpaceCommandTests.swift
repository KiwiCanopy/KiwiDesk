import Foundation
import Testing

@testable import KiwiDeskCore

/// `new_space` (#4530) on `HeldSpaceDesk`: a temporary Space right
/// behind the one it was made from, on its screen.
@Suite("new_space (#4530)", .serialized)
@MainActor
struct NewSpaceCommandTests {
    private let desk = HeldSpaceDesk()

    private func order(_ core: KiwiCore) -> [String] {
        core.state.workspaces.allSpaces.map(\.id.raw)
    }

    private func made(_ reply: CommandResponse) throws -> SpaceID {
        let space = reply.data?.objectValue?["space"]?.stringValue
        return SpaceID(try #require(space))
    }

    @Test("It is made behind the current Space, and shown")
    func besideTheCurrentOne() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("2")])
        let space = try made(core.execute("new_space"))
        #expect(space == SpaceID("T1"))
        #expect(order(core) == ["1", "2", "T1", "3", "4"])
        #expect(core.state.workspaces.activeSpace == space)
        #expect(core.isTemporary(space))
        #expect(
            core.state.workspaces.placement(of: space)
                == core.state.workspaces.placement(of: SpaceID(2))
        )
    }

    @Test("It is made on the current Space's screen")
    func onItsScreen() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        let space = try made(core.execute("new_space"))
        #expect(order(core) == ["1", "2", "3", "T1", "4"])
        #expect(core.state.workspaces.display(of: space) == desk.dell.id)
    }

    /// Its own Space is 1, on the other screen.
    @Test("A focused sticky window does not take it to its own Space")
    func stickyFocus() throws {
        let core = try desk.docked()
        var sticky = desk.window(30)
        sticky.stickyScope = .global
        core.state.windows.upsert(sticky)
        core.state.workspaces.add(WindowID(30), to: "1")
        core.execute("focus_space", args: [.string("3")])
        core.state.workspaces.focus(WindowID(30), in: "1")
        try #require(core.focusedWindowID == WindowID(30))
        try #require(core.state.workspaces.activeSpace == "3")
        let space = try made(core.execute("new_space"))
        #expect(order(core) == ["1", "2", "3", "T1", "4"])
        #expect(core.state.workspaces.display(of: space) == desk.dell.id)
    }
}
