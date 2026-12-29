import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `shift_screens` (#4366): the moves Settings offers, the answer it
/// files, and the three ways it moves nothing. The arrangement is a
/// fake; `ScreenShiftPlanTests` owns the plan.
@Suite("shift_screens (#4366)")
@MainActor
struct ShiftScreensCommandTests {
    /// The arrangement macOS would hold, and what was written to it.
    private final class Desk {
        var bounds: [(id: DisplayID, uuid: String, rect: CGRect)]
        var writes = 0
        var lands = true

        init(_ rects: [(String, CGRect)]) {
            bounds = rects.enumerated().map {
                (DisplayID(UInt32($0.offset + 1)), $0.element.0, $0.element.1)
            }
        }
    }

    /// A laptop between two taller screens, boxed in at both corners.
    private static let boxedIn: [(String, CGRect)] = [
        ("laptop", CGRect(x: 0, y: 0, width: 1728, height: 1117)),
        ("lg", CGRect(x: -2560, y: -100, width: 2560, height: 1440)),
        ("dell", CGRect(x: 1728, y: -159, width: 2560, height: 1440)),
    ]

    private func core(on desk: Desk) -> KiwiCore {
        let core = makeTestCore()
        core.state.workspaces.displays = [:]
        for screen in desk.bounds {
            core.state.workspaces.displays[screen.id] = Display(
                id: screen.id,
                name: screen.uuid,
                frame: screen.rect
            )
        }
        core.tiler.displayFrames = { desk.bounds.map { ($0.id, $0.rect) } }
        core.tiler.readArrangement = { _ in
            desk.bounds.map {
                DisplayReading(
                    id: $0.id,
                    uuid: $0.uuid,
                    bounds: $0.rect,
                    isMain: $0.id == DisplayID(1)
                )
            }
        }
        core.tiler.writeArrangement = { origins in
            desk.writes += 1
            guard desk.lands else { return false }
            for index in desk.bounds.indices {
                if let origin = origins[desk.bounds[index].id] {
                    desk.bounds[index].rect.origin = origin
                }
            }
            return true
        }
        return core
    }

    @Test("it makes the offered moves and files the yes")
    func shifts() throws {
        let desk = Desk(Self.boxedIn)
        let core = core(on: desk)
        var filed: [(ScreenShiftAnswer, String)] = []
        core.appVerbs.fileShiftAnswer = { filed.append(($0, $1)) }
        let offer = try #require(
            ScreenShiftPlan.offer(core.arrangedScreens())
        )
        try #require(!offer.shifts.isEmpty)
        let reply = core.execute(KiwiCore.shiftScreensCommand)
        let moved = reply.data?.objectValue?["shifted"]?.arrayValue ?? []
        #expect(
            moved.map { $0.objectValue?["name"]?.stringValue }
                == offer.shifts.map(\.screen)
        )
        #expect(desk.writes == 1)
        let after = core.arrangedScreens()
        #expect(ScreenShiftPlan.offer(after) == nil)
        // Filed under the arrangement the shift produced.
        #expect(filed.count == 1)
        #expect(filed.first?.0 == .shifted(offer.shifts.map(\.screen)))
        #expect(filed.first?.1 == ScreenShiftPlan.arrangementKey(after))
        // Nothing is boxed in any more: a success that moves nothing.
        #expect(
            core.execute(KiwiCore.shiftScreensCommand).data
                == .object(["shifted": .array([])])
        )
        #expect(desk.writes == 1)
    }

    /// The lower screen reaches further past both corners than one
    /// move is tried.
    @Test("a boxed-in screen no shift frees is refused, unwritten")
    func noPlan() throws {
        let desk = Desk([
            ("small", CGRect(x: 0, y: 0, width: 1000, height: 1000)),
            (
                "wide",
                CGRect(x: -5500, y: 1000, width: 12_000, height: 1000)
            ),
        ])
        let core = core(on: desk)
        var filed = 0
        core.appVerbs.fileShiftAnswer = { _, _ in filed += 1 }
        let offer = try #require(
            ScreenShiftPlan.offer(core.arrangedScreens())
        )
        try #require(offer.shifts.isEmpty)
        let reply = core.execute(KiwiCore.shiftScreensCommand)
        #expect(reply.error?.hasPrefix("no shift") == true)
        #expect(desk.writes == 0)
        #expect(filed == 0)
    }

    @Test("an arrangement it cannot read or write is refused")
    func refused() {
        let desk = Desk(Self.boxedIn)
        let core = core(on: desk)
        var filed = 0
        core.appVerbs.fileShiftAnswer = { _, _ in filed += 1 }
        desk.lands = false
        #expect(!core.execute(KiwiCore.shiftScreensCommand).isSuccess)
        #expect(desk.writes == 1)
        core.tiler.readArrangement = { _ in nil }
        let unread = core.execute(KiwiCore.shiftScreensCommand)
        #expect(unread.error?.contains("could not be read") == true)
        #expect(desk.writes == 1)
        #expect(filed == 0)
    }
}
