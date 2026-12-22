import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

private typealias F = BootRestoreFixture

/// A window already up when the boot scan runs — "What's new"
/// after an update relaunch (#3840), or another app's window
/// opened while KiwiDesk was not running (#3852) — holds the keys,
/// and the scan files it ahead of the session replay in whatever
/// Space was active then; the boot tail files it again in the
/// Space the replay restored. Driven in that order: scan, then the boot
/// tail's `arrangeBootDesk`.
@Suite("A new window at boot opens in the Space in front (#3852)")
@MainActor
struct BootOwnWindowSpaceTests {
    private static let update = WindowID(900)
    private static let lone = WindowID(1)
    private static let used = WindowID(12)

    private static func window(
        _ raw: UInt32,
        in space: SpaceID
    ) -> F.Window {
        .init(
            id: WindowID(raw),
            space: space,
            frame: CGRect(x: 40, y: 60, width: 700, height: 500)
        )
    }

    /// The scan's active Space holds one window; the Space the
    /// user was in holds three, the middle one focused.
    private static let desk: [F.Window] = [
        window(1, in: F.shown),
        window(11, in: F.hidden),
        window(12, in: F.hidden),
        window(13, in: F.hidden),
    ]

    /// The stopped process's session, its user in `F.hidden`.
    private func session() throws -> StateSnapshot {
        let core = try #require(F.processA(Self.desk))
        core.state.workspaces.focus(Self.used, in: F.hidden)
        core.state.workspaces.activate(F.hidden)
        return try F.crossed(core.sessionSnapshot())
    }

    /// The relaunched process: the late window is up before the
    /// scan and holds the keys through the boot tail.
    private func relaunch(
        pid: pid_t = getpid(),
        session: StateSnapshot,
        shape: (inout ManagedWindow) -> Void = { _ in },
        configure: (KiwiCore) -> Void = { _ in }
    ) throws -> KiwiCore {
        let core = try #require(F.makeCore())
        configure(core)
        core.frontmostPIDProvider = { pid }
        core.eventLoop.processIdentity.appAt = { asked in
            guard asked == pid else { return nil }
            return RunningApp(
                pid: pid,
                activationPolicy: .regular,
                ref: AppRef(bundleID: nil, name: "KiwiDesk")
            )
        }
        core.eventLoop.shadows.focusedWindow = onMain {
            $0 == pid ? Self.update : nil
        }
        core.trustedFrontmostProvider = { Self.update }
        core.defersEventRetiles = true
        var late = ManagedWindow(
            id: Self.update,
            pid: pid,
            appName: "KiwiDesk",
            frame: CGRect(x: 200, y: 200, width: 500, height: 400),
            isFloating: true
        )
        shape(&late)
        core.handle(.windowCreated(late))
        for found in F.scanOrder(Self.desk) {
            core.handle(.windowCreated(F.managed(found)))
        }
        core.defersEventRetiles = false
        // The premise: the scan filed it in the wrong Space.
        #expect(core.state.workspaces.activeSpace == F.shown)
        core.arrangeBootDesk(session: session)
        return core
    }

    @Test(
        "It opens in the restored Space, and its close stays there",
        .enabled(if: NSScreen.main != nil)
    )
    func opensAndClosesInFront() throws {
        let core = try relaunch(session: session())
        #expect(core.state.workspaces.activeSpace == F.hidden)
        #expect(core.state.workspaces.space(of: Self.update) == F.hidden)
        #expect(core.focusedWindowID == Self.update)

        core.handle(.windowDestroyed(Self.update, wasMinimized: false))
        #expect(core.state.workspaces.activeSpace == F.hidden)
        #expect(core.focusedWindowID == Self.used)
    }

    @Test(
        "One an app rule filed keeps the rule's Space",
        .enabled(if: NSScreen.main != nil)
    )
    func ruleKeepsItsSpace() throws {
        let core = try relaunch(
            session: session(),
            configure: { $0.state.appRules = ["kiwidesk": F.shown] }
        )
        #expect(core.state.workspaces.space(of: Self.update) == F.shown)
    }

    @Test(
        "One the session names keeps the Space it names",
        .enabled(if: NSScreen.main != nil)
    )
    func recordedKeepsItsSpace() throws {
        let own = Self.window(900, in: F.shown)
        let a = try #require(F.processA(Self.desk + [own]))
        a.state.workspaces.activate(F.hidden)
        let core = try relaunch(session: F.crossed(a.sessionSnapshot()))
        #expect(core.state.workspaces.space(of: Self.update) == F.shown)
    }

    /// Another app's window the session does not name opens in
    /// the restored Space too, while every window it names keeps
    /// its recorded Space (#3852).
    @Test(
        "Another app's new window opens there; known ones stay",
        .enabled(if: NSScreen.main != nil)
    )
    func foreignWindowOpensInFront() throws {
        let core = try relaunch(pid: 900_001, session: session())
        #expect(core.state.workspaces.activeSpace == F.hidden)
        #expect(core.state.workspaces.space(of: Self.update) == F.hidden)
        #expect(core.focusedWindowID == Self.update)
        #expect(core.state.workspaces.space(of: Self.lone) == F.shown)
        #expect(core.state.workspaces.space(of: Self.used) == F.hidden)
    }

    /// A sticky window's home is its stickiness's, and a full-screen
    /// one's macOS Space is its own: the filing leaves both.
    @Test(
        "A sticky or full-screen new window stays",
        .enabled(if: NSScreen.main != nil),
        arguments: [false, true]
    )
    func stickyAndFullScreenStay(fullScreen: Bool) throws {
        let core = try relaunch(
            pid: 900_001,
            session: session(),
            shape: {
                if fullScreen {
                    $0.isFullscreen = true
                } else {
                    $0.stickyScope = .display
                }
            }
        )
        #expect(core.state.workspaces.space(of: Self.update) == F.shown)
    }
}
