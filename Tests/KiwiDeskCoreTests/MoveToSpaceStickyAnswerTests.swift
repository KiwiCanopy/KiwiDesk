import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `move_to_space` answers the sticky gate's refusal (#3990): a
/// move the gate stands down fails, and the window stays.
@Suite("move_to_space answers a sticky refusal (#3990)")
@MainActor
struct MoveToSpaceStickyAnswerTests {
    private let displayA = DisplayID(1)
    private let displayB = DisplayID(2)

    /// Two screens, Spaces 1–2 on A and 5 on B, window 1 focused
    /// on Space 1 with the given scope.
    private func seed(scope: StickyScope) -> KiwiCore {
        let core = makeTestCore()
        for (id, x) in [(displayA, 0.0), (displayB, 1920.0)] {
            core.state.workspaces.upsertDisplay(
                Display(
                    id: id,
                    name: "\(id)",
                    frame: CGRect(x: x, y: 0, width: 1920, height: 1080)
                )
            )
        }
        for (space, display) in [
            ("1", displayA), ("2", displayA), ("5", displayB),
        ] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: display)
        }
        core.state.workspaces.activate(SpaceID("1"))
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(1),
                    pid: 900_001,
                    appName: "App",
                    stickyScope: scope
                )
            )
        )
        core.state.workspaces.add(WindowID(1), to: SpaceID("1"))
        core.state.apply(.windowFocused(WindowID(1)))
        return core
    }

    private func move(_ core: KiwiCore, to space: String) -> CommandResponse {
        core.execute("move_to_space", args: [.string(space), .number(1)])
    }

    @Test(
        "a refused move fails and the window stays",
        arguments: [
            (StickyScope.global, "2"), (.global, "5"), (.display, "2"),
        ]
    )
    func refusedMoveFails(scope: StickyScope, target: String) {
        let core = seed(scope: scope)
        let answer = move(core, to: target)
        #expect(answer == .fail("a sticky window keeps its Space"))
        #expect(core.state.workspaces.space(of: WindowID(1)) == "1")
    }

    /// An undeclared id has no screen yet: the gate is told it
    /// lands where the move starts, so a display sticky stays and
    /// no Space is made.
    @Test("a display sticky stays out of a Space made here")
    func undeclaredSpaceIsSameScreen() {
        let core = seed(scope: .display)
        #expect(
            move(core, to: "9") == .fail("a sticky window keeps its Space")
        )
        #expect(core.state.workspaces.space(of: WindowID(1)) == "1")
        #expect(
            !core.state.workspaces.allSpaces.contains { $0.id == "9" }
        )
    }

    @Test("a display sticky's cross-screen move answers ok")
    func crossScreenMoveSucceeds() {
        let core = seed(scope: .display)
        #expect(move(core, to: "5").isSuccess)
        #expect(core.state.workspaces.space(of: WindowID(1)) == "5")
    }
}
