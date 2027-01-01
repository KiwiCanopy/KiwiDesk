import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// A drop's preview against the drop itself (#4528): the two share
/// their steps, and a layout that read one of them differently would
/// show a place the windows do not go to.
@Suite(
    "Overview drop preview (#4528)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct OverviewPreviewTests {
    private static let one = SpaceID("1")
    private static let two = SpaceID("2")

    /// What a picture shows of a window; its size is the live one.
    private struct Seen: Equatable {
        let id: WindowID
        let place: SpaceDesk.Place
        let isFloating: Bool
        let isFocused: Bool
        let flow: DropFlow?
    }

    /// Windows 1 to 4 in Space 1, laid out in `mode`; 21, 22 and the
    /// float 23 in Space 2.
    private func makeCore(_ mode: String, count: Int = 4) -> KiwiCore {
        let core = SpaceDeskTests().makeCore(mode, count: count)
        for raw in [UInt32(21), 22, 23] {
            core.state.windows.upsert(
                ManagedWindow(
                    id: WindowID(raw),
                    pid: pid_t(900_700 + raw),
                    appName: "App \(raw)",
                    frame: Self.home,
                    isFloating: raw == 23
                )
            )
            core.state.workspaces.add(WindowID(raw), to: Self.two)
        }
        // Puts Space 2's windows away, as they are before any drop.
        core.retile(animated: false)
        for id in [WindowID(21), WindowID(22), WindowID(23)] {
            reportParked(id, in: core)
        }
        return core
    }

    /// What the window's app reports of its way to the stash corner;
    /// unreported, a later pass finds it at home and sends nothing.
    private func reportParked(_ id: WindowID, in core: KiwiCore) {
        guard let corner = core.tiler.commandedFrame(of: id) else { return }
        core.state.windows.updateFrame(id, frame: corner)
        core.tiler.clearInstantTarget(id)
    }

    private static let home = CGRect(x: 300, y: 200, width: 400, height: 300)

    /// What the float's app reports once the drop has put it back; no
    /// app answers here, so its frame would stay the stash corner.
    private func reportFloatHome(in core: KiwiCore) {
        core.state.windows.updateFrame(WindowID(23), frame: Self.home)
    }

    private func seen(_ desk: SpaceDesk?) throws -> [Seen] {
        try #require(desk).windows.map {
            Seen(
                id: $0.id,
                place: $0.place,
                isFloating: $0.floating,
                isFocused: $0.focused,
                flow: $0.flow
            )
        }
    }

    /// Arrivals with a float among them, one on its own, and one of
    /// the Space's own windows.
    @Test(
        "the preview is the Space after the drop",
        arguments: [
            "bsp", "stack", "track", "grid", "scrolling", "monocle",
        ],
        [[UInt32(22), 23, 21], [21], [4], [1, 21]]
    )
    func sameAsTheDrop(mode: String, windows: [UInt32]) throws {
        for (side, focus) in [
            (NeighborSide.before, WindowID(2)), (.after, WindowID(2)),
            (.before, nil), (.after, nil),
        ] as [(NeighborSide, WindowID?)] {
            let core = makeCore(mode)
            let ids = windows.map { WindowID($0) }
            let slot = KiwiCore.OverviewSlot(WindowID(2), side)
            func rows() -> [[WindowID]?] {
                [Self.one, Self.two].map {
                    core.state.workspaces[$0]?.windows
                }
            }
            let before = rows()
            let preview = core.overviewPreview(
                of: ids,
                at: slot,
                in: Self.one,
                focusing: focus
            )
            #expect(rows() == before)
            #expect(core.focusedWindowID == WindowID(4))
            #expect(
                core.overviewDrop(ids, at: slot, in: Self.one, follow: false)
                    .isEmpty
            )
            if ids.contains(WindowID(23)) { reportFloatHome(in: core) }
            let after = core.spaceDesk(of: Self.one, focusing: focus)
            let (ours, real) = (try seen(preview), try seen(after))
            #expect(ours == real, "\(side) \(String(describing: focus))")
            #expect(preview?.marks == after?.marks, "\(side)")
        }
    }

    /// No pass draws it, so its rows rest where they did.
    @Test(
        "a Space on no screen is previewed as it then is",
        arguments: [
            "bsp", "stack", "track", "grid", "scrolling", "monocle",
        ]
    )
    func hiddenTarget(mode: String) throws {
        for slot in [
            nil, KiwiCore.OverviewSlot(WindowID(21), .before),
            .init(WindowID(22), .after),
        ] {
            let core = makeCore("bsp")
            core.execute("set_mode", args: [.string("2"), .string(mode)])
            // 4 holds the key focus.
            let ids = [WindowID(1), WindowID(4)]
            let preview = core.overviewPreview(of: ids, at: slot, in: Self.two)
            _ = core.overviewDrop(ids, at: slot, in: Self.two, follow: false)
            let after = core.spaceDesk(of: Self.two)
            let (ours, real) = (try seen(preview), try seen(after))
            #expect(ours == real, "\(String(describing: slot))")
            #expect(preview?.marks == after?.marks)
        }
    }

    /// The last to come holds the Space's focus; a run rested around
    /// it would show other windows once 2 is asked for.
    @Test("a hidden Space's run rests only when it is shown")
    func hiddenRun() throws {
        let core = makeCore("bsp")
        core.execute("set_mode", args: [.string("2"), .string("stack")])
        let ids = [WindowID(1), WindowID(2), WindowID(4)]
        let slot = KiwiCore.OverviewSlot(WindowID(22), .after)
        let preview = core.overviewPreview(
            of: ids,
            at: slot,
            in: Self.two,
            focusing: WindowID(2)
        )
        _ = core.overviewDrop(ids, at: slot, in: Self.two, follow: false)
        let after = core.spaceDesk(of: Self.two, focusing: WindowID(2))
        let (ours, real) = (try seen(preview), try seen(after))
        #expect(ours == real)
        #expect(preview?.marks.isEmpty == false)
        #expect(preview?.marks == after?.marks)
    }

    /// A third track leaves the narrow one too little (#944).
    @Test("a preview draws the track sizes the drop heals, and logs nothing")
    func healsTracks() throws {
        let core = makeCore("track", count: 2)
        core.execute("track.set_new_window", args: [.string("own_track")])
        core.state.workspaces.withSpace(Self.one) {
            $0.trackBreaks = [WindowID(1), WindowID(2)]
            $0.trackWeights[WindowID(1)] = 3
        }
        core.retile(animated: false)
        func weight() -> Double? {
            core.state.workspaces[Self.one]?.trackWeights[WindowID(1)]
        }
        #expect(weight() == 3)
        var lines: [String] = []
        core.onLog = { lines.append($0) }
        let ids = [WindowID(21)]
        let preview = core.overviewPreview(of: ids, at: nil, in: Self.one)
        #expect(lines.isEmpty)
        #expect(weight() == 3)
        _ = core.overviewDrop(ids, at: nil, in: Self.one, follow: false)
        // Else nothing was healed and the case proves nothing.
        #expect(weight() != 3)
        // The log is given back.
        #expect(!lines.isEmpty)
        let after = core.spaceDesk(of: Self.one)
        let (ours, real) = (try seen(preview), try seen(after))
        #expect(ours == real)
    }

    /// There the heal stands down and owes the live desk a pass.
    @Test("just after a Desktop switch a preview owes no pass")
    func owesNothing() {
        let core = makeCore("track", count: 2)
        core.lastDesktopSwitch = Date()
        core.deferred.cancel(.applySettlePass)
        let ids = [WindowID(21)]
        #expect(core.overviewPreview(of: ids, at: nil, in: Self.one) != nil)
        #expect(!core.deferred.isScheduled(.applySettlePass))
        // The live heal would.
        core.healTrackSessionWeights()
        #expect(core.deferred.isScheduled(.applySettlePass))
        core.deferred.cancel(.applySettlePass)
    }

    /// A float that takes the focus leaves the tile shown before it.
    @Test("Monocle's held window is put back after a preview")
    func monocleHolds() throws {
        let core = makeCore("monocle")
        let held = core.tiler.monocleShownMembers
        #expect(held[Self.one] == WindowID(4))
        let ids = [WindowID(21), WindowID(23)]
        let preview = core.overviewPreview(of: ids, at: nil, in: Self.one)
        #expect(core.tiler.monocleShownMembers == held)
        _ = core.overviewDrop(ids, at: nil, in: Self.one, follow: false)
        #expect(core.tiler.monocleShownMembers[Self.one] == WindowID(21))
        reportFloatHome(in: core)
        let after = core.spaceDesk(of: Self.one)
        let (ours, real) = (try seen(preview), try seen(after))
        #expect(ours == real)
    }

    /// A float last, alone it would leave the Maximize standing.
    @Test("a tile ends a Maximize in the preview as in the drop")
    func endsMaximize() throws {
        let core = makeCore("bsp")
        func maximized() -> WindowID? {
            core.state.workspaces[Self.one]?.maximized?.window
        }
        #expect(core.execute("toggle_maximized").isSuccess)
        #expect(maximized() == WindowID(4))
        let ids = [WindowID(21), WindowID(23)]
        let preview = core.overviewPreview(of: ids, at: nil, in: Self.one)
        #expect(maximized() == WindowID(4))
        _ = core.overviewDrop(ids, at: nil, in: Self.one, follow: false)
        #expect(maximized() != WindowID(4))
        reportFloatHome(in: core)
        let after = core.spaceDesk(of: Self.one)
        let (ours, real) = (try seen(preview), try seen(after))
        #expect(ours == real)
    }

    @Test("a drop that changes nothing has no preview")
    func nothing() {
        let core = makeCore("bsp")
        func preview(
            _ raw: UInt32,
            _ slot: KiwiCore.OverviewSlot?,
            in space: SpaceID = Self.one
        ) -> SpaceDesk? {
            core.overviewPreview(of: [WindowID(raw)], at: slot, in: space)
        }
        #expect(preview(1, .init(WindowID(2), .before)) == nil)
        #expect(preview(3, .init(WindowID(2), .before)) != nil)
        #expect(preview(1, nil) == nil)
        #expect(preview(21, nil) != nil)
        core.execute("set_mode", args: [.string("1"), .string("floating")])
        #expect(preview(21, nil) == nil)
    }

    /// The drop moves a BSP cut for a window's learned minimum
    /// (#3822), and so does its preview, which leaves no size behind.
    @Test("a preview borrows room for a plated window as the drop does")
    func fitsPlates() throws {
        let core = makeCore("bsp")
        // Room for window 3's minimum beside the two after it.
        core.execute("set_min_window_size", args: [.number(150)])
        let three = WindowID(3)
        for _ in 0..<2 {
            for asked in [CGFloat(300), 250] {
                for _ in 0..<2 {
                    core.tiler.boundLearner.recordAsk(
                        three,
                        size: CGSize(width: asked, height: 300)
                    )
                    core.tiler.boundLearner.observe(
                        three,
                        currentSize: CGSize(width: 420, height: 300),
                        settledRead: true
                    )
                }
            }
        }
        let slot = KiwiCore.OverviewSlot(WindowID(4), .after)
        let ids = [WindowID(21)]
        let before = core.sessionRatios(of: Self.one)
        let preview = core.overviewPreview(of: ids, at: slot, in: Self.one)
        #expect(core.sessionRatios(of: Self.one) == before)
        _ = core.overviewDrop(ids, at: slot, in: Self.one, follow: false)
        // Else this case fits nothing and proves nothing.
        #expect(core.sessionRatios(of: Self.one).bspSplits != nil)
        #expect(
            try seen(preview).map(\.place)
                == seen(core.spaceDesk(of: Self.one)).map(\.place)
        )
    }
}
