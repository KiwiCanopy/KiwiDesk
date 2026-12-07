import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A press beside a refusal (#2774, #3808): outside a layout that
/// plates, a press stops at a window's least refusal and names the
/// app's floor; in one, the refusal plates the cell and the press
/// reads `min_window_size` alone. `.enabled(if:)` because the
/// press resolves the Space's screen.
@Suite(
    "Refusal floors in a press (#2774, #3808)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct RunPressFloorTests {
    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-run-press-\(UUID().uuidString)"
                )
        )
        // Pinned (tests.md, #531).
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 800)
        }
        return core
    }

    /// Three windows in one `mode` Space at a 200 pt
    /// `min_window_size`, focus on w2.
    private func makeSpace(
        _ core: KiwiCore,
        mode: String = "stack"
    ) -> SpaceID {
        for id in 1...3 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(id)),
                        pid: pid_t(900_000 + id),
                        appName: "App\(id)"
                    )
                )
            )
        }
        let space = core.state.workspaces.space(of: WindowID(1))!
        _ = core.execute(
            "set_mode",
            args: [.string(space.raw), .string(mode)]
        )
        _ = core.execute("set_min_window_size", args: [.number(200)])
        core.state.workspaces.focus(WindowID(2), in: space)
        core.retile(animated: false)
        return space
    }

    /// One refusal of w3's height: `answer` to a 50 pt ask.
    private func refuse(_ core: KiwiCore, at answer: CGFloat) {
        core.tiler.boundLearner.bounds[WindowID(3)] = .init(height: [
            .init(asked: 50, answered: answer)
        ])
        core.retile(animated: false)
    }

    /// A press that stops at a refusal names the app's floor, never
    /// the setting's (#1261) — outside a layout that plates.
    @Test("A float's refusal reads as the app's minimum")
    func refusalIsAppBound() {
        let core = makeCore()
        _ = makeSpace(core, mode: "floating")
        #expect(!core.minimumIsAppBound(of: WindowID(3), axis: "y"))
        refuse(core, at: 500)
        #expect(core.minimumIsAppBound(of: WindowID(3), axis: "y"))
    }

    /// A plated window's floor is the setting's (#3808).
    @Test("A refusal in a plating layout is not the app's minimum")
    func platedRefusalIsTheSettings() {
        let core = makeCore()
        _ = makeSpace(core)
        refuse(core, at: 500)
        #expect(!core.minimumIsAppBound(of: WindowID(3), axis: "y"))
        #expect(core.plannedMinSize(of: WindowID(3), axis: "y") == 200)
    }
}
