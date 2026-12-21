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
                "kiwidesk-screen-handoff-\(UUID().uuidString)"
            )
    )
    // Pin the display (tests.md / #531): the window's slot is
    // the warp target, and must not be the host's screen.
    core.tiler.visibleBounds = { _ in
        CGRect(x: 0, y: 25, width: 1440, height: 875)
    }
    return core
}

private func window(_ id: UInt32) -> ManagedWindow {
    ManagedWindow(
        id: WindowID(id),
        pid: pid_t(900_000 + id),
        appName: "App\(id)",
        frame: CGRect(x: 0, y: 0, width: 400, height: 300)
    )
}

/// The screen handoff (#2548): a Space switch that moves focus
/// onto another screen moves the pointer there with the setting
/// off, and nothing else does. Space 1 sits on a screen no
/// `NSScreen` backs, Spaces 2 and 3 on the host's main screen —
/// the window's slot and the empty Space's frame are resolved
/// through a real screen, so a screenless runner skips.
@Suite("Screen handoff (#2548)", .serialized)
@MainActor
struct ScreenHandoffTests {
    private let away = DisplayID(9_999)
    /// The main screen's frame as the topology seam reports it.
    private static let mainFrame = CGRect(
        x: 0,
        y: 25,
        width: 1440,
        height: 875
    )

    private func twoScreenCore() -> (KiwiCore, DisplayID)? {
        guard let main = ScreenList.all.first?.kiwiDisplayID
        else { return nil }
        let core = makeCore()
        let away = self.away
        core.tiler.displayFrames = {
            [
                (away, CGRect(x: -1440, y: 25, width: 1440, height: 875)),
                (main, Self.mainFrame),
            ]
        }
        core.state.workspaces.assign(SpaceID("1"), to: away)
        core.state.workspaces.assign(SpaceID("2"), to: main)
        core.state.workspaces.assign(SpaceID("3"), to: main)
        core.state.workspaces.activate(SpaceID("2"))
        core.state.apply(.windowCreated(window(2)))
        core.state.workspaces.activate(SpaceID("1"))
        core.state.apply(.windowCreated(window(1)))
        core.state.apply(.windowFocused(WindowID(1)))
        return (core, main)
    }

    @Test("the pure gate hands off only across screens")
    func pureGate() {
        let a = DisplayID(1)
        let b = DisplayID(2)
        let win = CGRect(x: 10, y: 10, width: 100, height: 100)
        let scr = CGRect(x: 0, y: 0, width: 800, height: 600)
        func frame(
            _ prior: DisplayID?,
            _ target: DisplayID?,
            _ pointer: DisplayID?,
            _ window: CGRect?
        ) -> CGRect? {
            ScreenHandoff.frame(
                from: prior,
                to: target,
                pointerOn: pointer,
                window: window,
                screen: scr
            )
        }
        #expect(frame(a, b, a, win) == win)
        #expect(frame(a, b, a, nil) == scr)
        #expect(frame(a, b, nil, win) == win)
        #expect(frame(a, b, b, win) == nil)
        #expect(frame(a, a, b, win) == nil)
        #expect(frame(nil, b, a, win) == nil)
        #expect(frame(a, nil, a, win) == nil)
    }

    @Test(
        "a switch onto another screen warps with the setting off",
        .enabled(if: NSScreen.main != nil)
    )
    func crossingWarps() throws {
        let (core, _) = try #require(twoScreenCore())
        #expect(!core.tiler.settings.mouse.followsFocus)
        core.mouse.pointerDisplay = { self.away }
        var warped: [CGRect] = []
        core.pointerWarp = { warped.append($0) }
        core.execute("focus_space", args: [.string("2")])
        let slot = try #require(
            core.tiler.calculatedFrames(state: core.state)[
                WindowID(2)
            ]
        )
        #expect(warped == [slot])
    }

    @Test(
        "an empty Space on another screen takes its centre",
        .enabled(if: NSScreen.main != nil)
    )
    func emptySpaceTakesTheScreen() throws {
        let (core, main) = try #require(twoScreenCore())
        core.mouse.pointerDisplay = { self.away }
        var warped: [CGRect] = []
        core.pointerWarp = { warped.append($0) }
        core.execute("focus_space", args: [.string("3")])
        #expect(core.handoffScreenFrame(of: main) == Self.mainFrame)
        #expect(warped == [Self.mainFrame])
    }

    @Test(
        "a pointer already on the target screen stays",
        .enabled(if: NSScreen.main != nil)
    )
    func pointerOnTargetStays() throws {
        let (core, main) = try #require(twoScreenCore())
        core.mouse.pointerDisplay = { main }
        var warps = 0
        core.pointerWarp = { _ in warps += 1 }
        core.execute("focus_space", args: [.string("2")])
        #expect(warps == 0)
    }

    @Test(
        "a same-screen switch is the setting's, a held button none",
        .enabled(if: NSScreen.main != nil)
    )
    func sameScreenAndHeldButton() throws {
        let (core, _) = try #require(twoScreenCore())
        core.mouse.pointerDisplay = { self.away }
        var warps = 0
        core.pointerWarp = { _ in warps += 1 }
        core.execute("focus_space", args: [.string("2")])
        #expect(warps == 1)
        // Space 2 → 3 stays on the main screen: setting off.
        core.execute("focus_space", args: [.string("3")])
        #expect(warps == 1)
        core.execute("focus_space", args: [.string("1")])
        #expect(warps == 1)
        core.mouse.pressedButtons = { 1 }
        core.execute("focus_space", args: [.string("2")])
        #expect(warps == 1)
    }

    /// The pointer and frame reads run only where the focus crossed
    /// (guard-prover, #2548): a same-screen switch reads nothing.
    @Test(
        "a same-screen switch reads no pointer",
        .enabled(if: NSScreen.main != nil)
    )
    func sameScreenReadsNothing() throws {
        let (core, _) = try #require(twoScreenCore())
        var reads = 0
        core.mouse.pointerDisplay = {
            reads += 1
            return self.away
        }
        core.pointerWarp = { _ in }
        core.execute("focus_space", args: [.string("2")])
        #expect(reads == 1)
        reads = 0
        core.execute("focus_space", args: [.string("3")])
        #expect(reads == 0)
    }

    /// A follow whose focus the #1345 gate refuses moves no pointer.
    @Test(
        "a refused follow moves no pointer",
        .enabled(if: NSScreen.main != nil)
    )
    func refusedFollowStays() throws {
        let (core, _) = try #require(twoScreenCore())
        core.mouse.pointerDisplay = { self.away }
        core.windowIsOnScreen = { $0 == WindowID(1) ? false : nil }
        var warps = 0
        core.pointerWarp = { _ in warps += 1 }
        core.execute(
            "move_to_space_and_follow",
            args: [.string("3")]
        )
        #expect(warps == 0)
    }

    @Test(
        "the scroll step never hands off",
        .enabled(if: NSScreen.main != nil)
    )
    func scrollStepStays() throws {
        let (core, _) = try #require(twoScreenCore())
        core.mouse.pointerDisplay = { self.away }
        var warps = 0
        core.pointerWarp = { _ in warps += 1 }
        core.switchSpace(to: SpaceID("2"), warp: false)
        #expect(warps == 0)
    }

    @Test(
        "a move-and-follow onto another screen hands off",
        .enabled(if: NSScreen.main != nil)
    )
    func followHandsOff() throws {
        let (core, _) = try #require(twoScreenCore())
        core.mouse.pointerDisplay = { self.away }
        var warps = 0
        core.pointerWarp = { _ in warps += 1 }
        core.execute(
            "move_to_space_and_follow",
            args: [.string("3")]
        )
        #expect(core.state.workspaces.activeSpace == SpaceID("3"))
        #expect(warps == 1)
    }

    /// The display follow (#446) and the AX focus follow's landing
    /// hand off like a switch: once with the pointer left behind,
    /// never with it already on the target screen.
    @Test(
        "the display follow and the focus follow hand off",
        .enabled(if: NSScreen.main != nil)
    )
    func followDoorsHandOff() throws {
        typealias Door = (KiwiCore) -> Void
        let doors: [Door] = [
            { $0.handFollowFocus(to: WindowID(2), in: SpaceID("2")) },
            { $0.landFocusFollow(WindowID(2), on: SpaceID("2")) },
        ]
        for door in doors {
            for onTarget in [false, true] {
                let (core, main) = try #require(twoScreenCore())
                core.mouse.pointerDisplay = {
                    onTarget ? main : self.away
                }
                var warps = 0
                core.pointerWarp = { _ in warps += 1 }
                door(core)
                #expect(core.state.workspaces.activeSpace == SpaceID("2"))
                #expect(warps == (onTarget ? 0 : 1))
            }
        }
    }
}
