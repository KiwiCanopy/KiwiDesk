import Foundation
import Testing

@testable import KiwiDeskCore

/// A temporary Space the move empties retires as the window leaves;
/// the lineup shown is read again after that (#4472).
@Suite("move_to_space_and_follow_lineup, temporary origin", .serialized)
@MainActor
struct LineupMoveTemporaryTests {
    private let desk = HeldSpaceDesk()

    @Test("a retired origin still leaves the lineup showing")
    func retiredOrigin() throws {
        LocalizationManager.shared.select("en")
        let core = try desk.docked()
        #expect(core.execute("new_lineup").isSuccess)
        let origin = try #require(core.state.workspaces.activeSpace)
        #expect(core.isTemporary(origin))
        core.state.windows.upsert(desk.window(30))
        core.state.workspaces.add(WindowID(30), to: origin)
        core.state.workspaces.focus(WindowID(30), in: origin)
        let cells = core.state.workspaces.allDisplays.compactMap {
            display -> (String, JSONValue)? in
            guard
                let area = core.state.workspaces
                    .placements(of: display.id).first?.id,
                let key = core.state.workspaces[placement: area]?.key,
                let slot = core.liveScreenOrder.slot(of: key),
                let space = ["1", "3"].map({ SpaceID($0) }).first(where: {
                    core.state.workspaces.display(of: $0) == display.id
                })
            else { return nil }
            return (slot.description, .string(space.raw))
        }
        try #require(cells.count == 2)
        #expect(
            core.execute(
                "define_lineup",
                args: [
                    .string("Work"),
                    .object(Dictionary(uniqueKeysWithValues: cells)),
                ]
            ).isSuccess
        )
        let reply = core.execute(
            "move_to_space_and_follow_lineup",
            args: [.string("3"), .null, .number(30)]
        )
        #expect(reply.isSuccess)
        #expect(core.state.workspaces.space(of: WindowID(30)) == "3")
        #expect(core.state.workspaces.visibleSpaces == ["1", "3"])
        #expect(core.state.workspaces.activeSpace == "3")
        #expect(core.state.workspaces[origin] == nil)
    }
}
