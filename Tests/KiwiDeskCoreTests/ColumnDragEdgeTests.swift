import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A mouse drag inside a shared Scrolling column (#4619): only an
/// edge with a shown mate behind it trades height.
@Suite(
    "Column drag edges (#4619)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct ColumnDragEdgeTests {
    /// Two windows that share one column, 400 pt each.
    private func desk() throws -> (KiwiCore, SpaceID) {
        let core = makeTestCore(
            configDirectory: testTemporaryDirectory.appendingPathComponent(
                "kiwi-column-drag-\(UUID().uuidString)"
            )
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.tiler.settings.gapsGlobal = Gaps.uniform(0)
        core.execute("set_min_window_size", args: [.number(100)])
        for id in UInt32(1)...2 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(id),
                        pid: pid_t(900_000 + Int32(id)),
                        appName: "App\(id)"
                    )
                )
            )
        }
        let space = try #require(
            core.state.workspaces.space(of: WindowID(1))
        )
        core.execute(
            "set_mode",
            args: [.string(space.raw), .string("scrolling")]
        )
        let label = ColumnID()
        core.state.workspaces.withSpace(space) {
            $0.label(WindowID(1), label)
            $0.label(WindowID(2), label)
        }
        return (core, space)
    }

    /// The upper window dragged from `top...bottom` off its slot.
    private func drag(top: CGFloat, bottom: CGFloat) throws -> Double? {
        let (core, space) = try desk()
        let row = try #require(core.state.workspaces[space])
        try #require(row.windows == [WindowID(1), WindowID(2)])
        let slot = CGRect(x: 0, y: 0, width: 1200, height: 400)
        let frame = CGRect(
            x: 0,
            y: top,
            width: 1200,
            height: 400 + bottom - top
        )
        let took = core.dragColumnMember(
            WindowID(1),
            slot: slot,
            frame: frame,
            in: row
        )
        return took
            ? core.state.workspaces[space]?.stackWeights[WindowID(1)] : nil
    }

    @Test("The edge two windows share trades their heights")
    func innerEdge() throws {
        let grown = try #require(try drag(top: 0, bottom: 80))
        #expect(grown > 1)
        let shrunk = try #require(try drag(top: 0, bottom: -80))
        #expect(shrunk < 1)
    }

    @Test("A grow past the column's end writes nothing")
    func outerEdge() throws {
        let grown = try drag(top: -80, bottom: 0)
        #expect(grown == nil)
    }
}
