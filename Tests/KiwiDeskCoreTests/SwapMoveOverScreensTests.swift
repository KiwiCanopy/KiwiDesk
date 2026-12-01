import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

@MainActor
private func makeCore() -> KiwiCore {
    let core = makeTestCore(
        configDirectory:
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwidesk-swap-move-over-\(UUID().uuidString)"
            )
    )
    // Pin the display (tests.md / #531): the main screen's slots.
    core.tiler.visibleBounds = { _ in mainFrame }
    return core
}

private let mainFrame = CGRect(x: 0, y: 25, width: 1440, height: 875)

private func window(_ id: UInt32, x: CGFloat) -> ManagedWindow {
    ManagedWindow(
        id: WindowID(id),
        pid: pid_t(900_000 + id),
        appName: "App\(id)",
        frame: CGRect(x: x, y: 25, width: 700, height: 875)
    )
}

private func ids(_ raw: [UInt32]) -> [WindowID] {
    raw.map { WindowID($0) }
}

/// The All screens swap from a row (#3756): past the row's last
/// window the window moves over to the next screen's Space and
/// nothing comes back; a geometric press keeps #3755's trade.
/// Space 1 (11, 12) lays out on a left screen no `NSScreen`
/// backs, Spaces 2 (21, 22) and 3 (empty) on the host's main
/// screen, so a screenless runner skips.
@Suite(
    "Swap moves a row's window over screens (#3756)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct SwapMoveOverScreensTests {
    private let left = DisplayID(9_998)
    private let leftFrame = CGRect(
        x: -1440,
        y: 25,
        width: 1440,
        height: 875
    )

    private func twoScreens(
        _ mode: String,
        emptyMain: Bool = false
    ) -> (KiwiCore, DisplayID)? {
        guard let main = ScreenList.all.first?.kiwiDisplayID
        else { return nil }
        let core = makeCore()
        core.tiler.displayFrames = {
            [(self.left, self.leftFrame), (main, mainFrame)]
        }
        core.state.workspaces.assign(SpaceID("1"), to: left)
        core.state.workspaces.assign(SpaceID("2"), to: main)
        core.state.workspaces.assign(SpaceID("3"), to: main)
        core.state.workspaces.activate(SpaceID("2"))
        core.state.apply(.windowCreated(window(21, x: 0)))
        core.state.apply(.windowCreated(window(22, x: 740)))
        core.state.workspaces.activate(
            emptyMain ? SpaceID("3") : SpaceID("2")
        )
        core.state.workspaces.activate(SpaceID("1"))
        core.execute("set_mode", args: [.string("1"), .string(mode)])
        core.state.apply(.windowCreated(window(11, x: -1440)))
        core.state.apply(.windowCreated(window(12, x: -700)))
        core.state.apply(.windowFocused(WindowID(12)))
        return (core, main)
    }

    private func members(_ core: KiwiCore, _ space: String) -> [WindowID]? {
        core.state.workspaces[SpaceID(space)]?.windows
    }

    private func swap(
        _ core: KiwiCore,
        _ direction: String,
        origin: WindowID? = nil
    ) -> CommandResponse {
        core.navigate(
            [.string(direction)],
            swapping: true,
            origin: origin
        )
    }

    @Test("a Scrolling row's window enters the next row at its front")
    func scrollingMovesOver() {
        guard let (core, _) = twoScreens("scrolling") else { return }
        core.execute("set_mode", args: [.string("2"), .string("scrolling")])
        #expect(swap(core, "right").isSuccess)
        #expect(members(core, "1") == ids([11]))
        #expect(members(core, "2") == ids([12, 21, 22]))
        #expect(core.state.workspaces.activeSpace == SpaceID("2"))
        #expect(core.state.workspaces.lastFocused == WindowID(12))
    }

    /// The back is also where any move appends; the front case
    /// above is the one that tells the placement apart.
    @Test("a press toward the start enters at the back")
    func leftEntersAtTheBack() {
        guard let (core, _) = twoScreens("scrolling") else { return }
        core.execute("set_mode", args: [.string("2"), .string("scrolling")])
        core.state.workspaces.activate(SpaceID("2"))
        core.state.apply(.windowFocused(WindowID(21)))
        #expect(swap(core, "left").isSuccess)
        #expect(members(core, "1") == ids([11, 12, 21]))
        #expect(members(core, "2") == ids([22]))
    }

    @Test("a Monocle row moves over; BSP takes its own spot")
    func monocleMovesOver() {
        guard let (core, _) = twoScreens("monocle") else { return }
        #expect(swap(core, "right").isSuccess)
        #expect(members(core, "1") == ids([11]))
        #expect(members(core, "2") == ids([21, 22, 12]))
    }

    /// The spawn rule shares one track and puts 12 ahead of 11,
    /// so the press starts from the order's last window.
    @Test("Track along its own track moves over")
    func trackAlongMovesOver() throws {
        guard let (core, _) = twoScreens("track") else { return }
        core.execute("track.set_axis", args: [.string("horizontal")])
        let last = try #require(members(core, "1")?.last)
        core.state.apply(.windowFocused(last))
        #expect(swap(core, "right").isSuccess)
        #expect(members(core, "1")?.contains(last) == false)
        #expect(members(core, "1")?.count == 1)
        #expect(members(core, "2") == ids([21, 22]) + [last])
    }

    @Test("Track across tracks keeps the trade")
    func trackAcrossTrades() throws {
        guard let (core, _) = twoScreens("track") else { return }
        core.execute("track.set_axis", args: [.string("vertical")])
        let last = try #require(members(core, "1")?.last)
        core.state.apply(.windowFocused(last))
        #expect(swap(core, "right").isSuccess)
        #expect(members(core, "1")?.contains(WindowID(21)) == true)
        #expect(members(core, "1")?.contains(last) == false)
        #expect(members(core, "2") == [last, WindowID(22)])
    }

    @Test("a press across a Scrolling row keeps the trade")
    func crossAxisTrades() {
        guard let (core, _) = twoScreens("scrolling") else { return }
        core.execute(
            "scroll.set_orientation_override",
            args: [.string("1"), .string("vertical")]
        )
        #expect(swap(core, "right").isSuccess)
        #expect(members(core, "1") == ids([11, 21]))
        #expect(members(core, "2") == ids([12, 22]))
    }

    @Test("an empty Space on the next screen takes the window")
    func emptyTargetTakesIt() {
        guard let (core, _) = twoScreens("scrolling", emptyMain: true)
        else { return }
        #expect(swap(core, "right").isSuccess)
        #expect(members(core, "1") == ids([11]))
        #expect(members(core, "3") == ids([12]))
        #expect(members(core, "2") == ids([21, 22]))
        #expect(core.state.workspaces.activeSpace == SpaceID("3"))
    }

    @Test("a swap naming its window moves no focus")
    func namedSwapStays() {
        guard let (core, _) = twoScreens("scrolling") else { return }
        core.execute("set_mode", args: [.string("2"), .string("scrolling")])
        #expect(swap(core, "right", origin: WindowID(12)).isSuccess)
        #expect(members(core, "2") == ids([12, 21, 22]))
        #expect(core.state.workspaces.activeSpace == SpaceID("1"))
    }

    /// A sticky window falls back to #3755's trade, as ruled: a
    /// screen-sticky one trades onto the other screen, where a
    /// move-over would send it alone.
    @Test("a sticky window falls back to the trade")
    func stickyTrades() throws {
        guard let (core, _) = twoScreens("scrolling") else { return }
        var sticky = try #require(core.state.windows[WindowID(12)])
        sticky.stickyScope = .display
        core.state.windows.upsert(sticky)
        #expect(swap(core, "right").isSuccess)
        #expect(members(core, "1") == ids([11, 21]))
        #expect(members(core, "2") == ids([12, 22]))
    }

    /// A global sticky window meets the trade's own sticky gate,
    /// which refuses; nothing moves.
    @Test("a global sticky window is refused by the trade")
    func globalStickyRefused() throws {
        guard let (core, _) = twoScreens("scrolling") else { return }
        var sticky = try #require(core.state.windows[WindowID(12)])
        sticky.stickyScope = .global
        core.state.windows.upsert(sticky)
        #expect(!swap(core, "right").isSuccess)
        #expect(members(core, "1") == ids([11, 12]))
        #expect(members(core, "2") == ids([21, 22]))
    }

    /// Pinned on the instance's seams, never the process-global
    /// override `FullscreenStandDownTests` holds.
    @Test("a screen on a full-screen Space refuses the move")
    func fullScreenRefuses() {
        guard let (core, main) = twoScreens("scrolling") else { return }
        core.desktopMemory.readDisplayUUID = { $0 == main ? "FS" : "U" }
        core.desktopMemory.shownUserSpaces = ["FS": false, "U": true]
        let refused = swap(core, "right")
        #expect(
            refused.error
                == "a window cannot move to a screen showing a "
                + "full-screen Space"
        )
        #expect(members(core, "1") == ids([11, 12]))
        #expect(members(core, "2") == ids([21, 22]))
    }
}
