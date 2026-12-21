import Foundation
import Testing

@testable import KiwiDeskCore

/// A temporary Space a profile switch drops leaves no screen pin
/// behind (#4138): a later Space under its number is another Space,
/// pinned where it is made. `HeldSpaceDesk`'s docked desk.
@Suite("A dropped Space takes its pin along (#4138)", .serialized)
@MainActor
struct DroppedSpacePinTests {
    private let desk = HeldSpaceDesk()
    private let made = SpaceID(7)

    /// Docked on `desk`, with an empty temporary 7 pinned to the DELL
    /// and the focus back on the built-in.
    private func withTemporary() throws -> KiwiCore {
        let core = try desk.docked()
        // Both screens, and no 7: the switch drops the empty one.
        try core.profiles.write(
            desk.profile(
                "other",
                screens: [
                    desk.builtIn.fingerprint, desk.dell.fingerprint,
                ],
                spaces: [SpaceID(1), SpaceID(2), SpaceID(3), SpaceID(4)],
                pins: [SpaceID(3): desk.dell.fingerprint]
            )
        )
        core.execute("focus_space", args: [.string("3")])
        core.execute("create_space", args: [.string(made.raw)])
        try #require(core.spacePins[made] == desk.dell.fingerprint)
        core.execute("focus_space", args: [.string("1")])
        try #require(core.state.workspaces[made] != nil)
        return core
    }

    @Test("a profile switch that drops the Space drops its pin")
    func switchDropsThePin() throws {
        let core = try withTemporary()
        core.execute("load_profile", args: [.string("other")])
        try #require(core.state.workspaces[made] == nil)
        #expect(core.spacePins[made] == nil)
    }

    @Test("a Space made again lands on the screen it was made on")
    func remadeSpaceLandsWhereMade() throws {
        let core = try withTemporary()
        core.execute("load_profile", args: [.string("other")])
        core.execute("focus_space", args: [.string("1")])
        core.execute("create_space", args: [.string(made.raw)])
        #expect(core.spacePins[made] == desk.builtIn.fingerprint)
        #expect(core.state.workspaces.display(of: made) == desk.builtIn.id)
    }
}
