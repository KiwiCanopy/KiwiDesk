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
                "kiwidesk-focus-wrap-\(UUID().uuidString)"
            )
    )
    // Pin the display (tests.md / #531).
    core.tiler.visibleBounds = { _ in
        CGRect(x: 0, y: 25, width: 1440, height: 875)
    }
    return core
}

private func window(_ id: UInt32, x: CGFloat = 0) -> ManagedWindow {
    ManagedWindow(
        id: WindowID(id),
        pid: pid_t(900_000 + id),
        appName: "App\(id)",
        frame: CGRect(x: x, y: 25, width: 700, height: 875)
    )
}

/// One focus-wrap setting for every layout (#2493): Off stops at
/// the last window, This screen wraps within the screen — BSP,
/// Stack and Grid geometrically — and All screens continues onto
/// the neighbouring screen, wrapping this one where none has a
/// window. One BSP Space of two windows side by side.
@Suite("Focus wrap (#2493)", .serialized)
@MainActor
struct FocusWrapTests {
    private func pair() -> KiwiCore {
        let core = makeCore()
        core.state.apply(.windowCreated(window(1)))
        core.state.apply(.windowCreated(window(2, x: 740)))
        core.state.apply(.windowFocused(WindowID(2)))
        return core
    }

    private func focused(_ core: KiwiCore) -> WindowID? {
        core.state.workspaces.lastFocused
    }

    @Test("All screens is the default")
    func defaultMode() {
        #expect(FocusWrap.defaultMode == .allScreens)
        #expect(makeCore().focusWrap.mode == .allScreens)
    }

    @Test("Off stops at the last window with the dead end")
    func offStops() {
        let core = pair()
        core.execute("set_focus_wrap", args: [.string("off")])
        let response = core.navigate([.string("right")], swapping: false)
        #expect(!response.isSuccess)
        #expect(focused(core) == WindowID(2))
    }

    @Test("This screen wraps BSP to the window at the far edge")
    func thisScreenWrapsGeometrically() {
        let core = pair()
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(core.navigate([.string("right")], swapping: false).isSuccess)
        #expect(focused(core) == WindowID(1))
        #expect(core.navigate([.string("left")], swapping: false).isSuccess)
        #expect(focused(core) == WindowID(2))
    }

    /// Three BSP windows: 1 full height on the left, 2 above 3 on
    /// the right. ↑/↓ wrap inside the right column; window 1 has
    /// nothing above or below in its own column.
    @Test("This screen wraps BSP up and down within a column")
    func thisScreenWrapsVertically() {
        let core = pair()
        core.state.apply(.windowCreated(window(3, x: 740)))
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        let slots = core.tiler.calculatedFrames(state: core.state)
        let top = [WindowID(2), WindowID(3)].min {
            (slots[$0]?.minY ?? 0) < (slots[$1]?.minY ?? 0)
        }!
        let bottom = top == WindowID(2) ? WindowID(3) : WindowID(2)
        core.state.workspaces.focus(bottom, in: "1")
        #expect(core.navigate([.string("down")], swapping: false).isSuccess)
        #expect(focused(core) == top)
        #expect(core.navigate([.string("up")], swapping: false).isSuccess)
        #expect(focused(core) == bottom)
        core.state.workspaces.focus(WindowID(1), in: "1")
        #expect(!core.navigate([.string("up")], swapping: false).isSuccess)
        #expect(focused(core) == WindowID(1))
    }

    @Test("All screens with one screen wraps like This screen")
    func oneScreenAllScreensWraps() {
        let core = pair()
        #expect(core.navigate([.string("right")], swapping: false).isSuccess)
        #expect(focused(core) == WindowID(1))
    }

    @Test("A swap wraps by trading with focus's landing (#3755)")
    func swapWraps() {
        let core = pair()
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(core.navigate([.string("right")], swapping: true).isSuccess)
        #expect(
            core.state.workspaces["1"]?.windows
                == [WindowID(2), WindowID(1)]
        )
        #expect(focused(core) == WindowID(2))
    }

    /// A tiled-sticky traveler homed on Space 2 injects at index 0
    /// on Space 1: it takes the left half, 1 and 2 stack on the
    /// right. The wrap from 1 lands on it and nothing moves; the
    /// refusal's pill is a cue no state records (#435).
    @Test("A wrapping swap onto a traveler moves nothing")
    func swapWrapRefusesTraveler() {
        let core = pair()
        core.state.workspaces.ensureSpace("2")
        var sticky = window(9)
        sticky.stickyScope = .global
        core.state.windows.upsert(sticky)
        core.state.workspaces.add(WindowID(9), to: "2")
        core.state.workspaces.focus(WindowID(1), in: "1")
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(core.navigate([.string("right")], swapping: true).isSuccess)
        #expect(
            core.state.workspaces["1"]?.windows
                == [WindowID(1), WindowID(2)]
        )
        #expect(core.state.workspaces["2"]?.windows == [WindowID(9)])
    }

    /// A traveler at index 1 of a Scrolling row `1 9 2 3`: the
    /// wrap from 3 lands on 1, and the run holding the traveler,
    /// which is no member to reorder, trades rather than pushes —
    /// a push would write 9 into Space 1's own order (#3755).
    @Test("A row holding a traveler trades at the wrap")
    func swapWrapTradesPastTraveler() {
        let core = pair()
        core.state.apply(.windowCreated(window(3, x: 740)))
        core.execute("set_mode", args: [.string("1"), .string("scrolling")])
        core.state.workspaces.ensureSpace("2")
        core.state.windows.upsert(window(100))
        core.state.workspaces.add(WindowID(100), to: "2")
        var sticky = window(9)
        sticky.stickyScope = .global
        core.state.windows.upsert(sticky)
        core.state.workspaces.add(WindowID(9), to: "2")
        core.state.workspaces.focus(WindowID(3), in: "1")
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(core.navigate([.string("right")], swapping: true).isSuccess)
        #expect(
            core.state.workspaces["1"]?.windows
                == [3, 2, 1].map { WindowID($0) }
        )
    }

    /// The window-id swap refuses a float (`slotBlock`); the wrap
    /// does not trade one into a slot either (#3755). 1 and 3 tile
    /// side by side, float 2 sits over the right edge: the wrap
    /// would land on 1, and a trade would reorder the array.
    @Test("A swap from a float stops at the edge")
    func swapFromFloatStops() {
        let core = pair()
        core.state.apply(.windowCreated(window(3, x: 740)))
        var float = window(2, x: 1000)
        float.isFloating = true
        core.state.windows.upsert(float)
        core.state.workspaces.focus(WindowID(2), in: "1")
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(!core.navigate([.string("right")], swapping: true).isSuccess)
        #expect(
            core.state.workspaces["1"]?.windows
                == [1, 2, 3].map { WindowID($0) }
        )
        // The control: the tiled window at that edge does wrap.
        core.state.workspaces.focus(WindowID(3), in: "1")
        #expect(core.navigate([.string("right")], swapping: true).isSuccess)
        #expect(
            core.state.workspaces["1"]?.windows
                == [3, 2, 1].map { WindowID($0) }
        )
    }

    @Test("A swap stops at the last window under Off")
    func swapStopsUnderOff() {
        let core = pair()
        core.execute("set_focus_wrap", args: [.string("off")])
        #expect(!core.navigate([.string("right")], swapping: true).isSuccess)
        #expect(
            core.state.workspaces["1"]?.windows
                == [WindowID(1), WindowID(2)]
        )
    }

    @Test("set_focus_wrap reads its values from the type")
    func verbRefusesUnknown() {
        let core = makeCore()
        #expect(
            !core.execute("set_focus_wrap", args: [.string("wrap")])
                .isSuccess
        )
        for mode in FocusWrap.allCases {
            #expect(
                core.execute("set_focus_wrap", args: [.string(mode.rawValue)])
                    .isSuccess
            )
            #expect(core.focusWrap.mode == mode)
        }
    }

    @Test("a profile's override wins over the base")
    func profileOverrideWins() {
        let core = makeCore()
        core.applyFocusWrap(base: .thisScreen, profile: .off)
        #expect(core.focusWrap.mode == .off)
        core.execute("set_focus_wrap", args: [.string("all_screens")])
        #expect(core.focusWrap.mode == .off)
        core.applyFocusWrap(profile: nil)
        #expect(core.focusWrap.mode == .allScreens)
    }

    @Test("the per-layout verbs retired for set_focus_wrap")
    func layoutVerbsRetired() {
        for layout in ["scroll", "monocle", "track"] {
            #expect(
                APIReference.retired["\(layout).set_wrap_focus"]
                    == .some("set_focus_wrap")
            )
        }
    }

    @Test("the scroll gesture reads All screens as This screen")
    func gestureStaysOnItsScreen() {
        #expect(FocusWrap.allScreens.withinScreen == .thisScreen)
        #expect(FocusWrap.thisScreen.withinScreen == .thisScreen)
        #expect(FocusWrap.off.withinScreen == .off)
    }
}
