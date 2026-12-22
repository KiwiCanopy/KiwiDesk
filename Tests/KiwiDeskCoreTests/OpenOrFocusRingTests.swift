import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// #636: Open or Focus (`focus_or_spawn`) pulls a window forward
/// on another space; the focused ring must land on it after the
/// switch. The shortcut itself is a fire-and-forget
/// `NSRunningApplication.activate()`, so everything KiwiDesk
/// knows arrives as racing events afterwards — these suites
/// replay the two orderings that switch spaces.
@MainActor
@Suite("Open-or-focus ring after space switch", .serialized)
struct OpenOrFocusRingTests {

    private func makeCore() -> KiwiCore {
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 875)
        }
        // The ring assertions below reason from the shipped
        // default — focused-only rings; pin it (tests.md).
        #expect(
            !core.tiler.settings.borderStyle.unfocusedEnabled
        )
        return core
    }

    private func window(
        _ id: UInt32,
        pid: pid_t
    ) -> ManagedWindow {
        ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "App\(pid)",
            appBundleID: "app.test.\(pid)"
        )
    }

    /// The ring the specs grant `id`, if any.
    private func ring(
        _ core: KiwiCore,
        _ id: UInt32
    ) -> BorderManager.Spec? {
        core.desiredBorderSpecs().first {
            $0.window == WindowID(id)
        }
    }

    // MARK: - Virtual-space follow path

    /// Space 1 active; the aimed window (20) and another app's
    /// window (30) live on space 2, whose last-focused was 30.
    /// The activation's focus report lands, the focus-follow
    /// switches — the ring must sit on 20, in focused colour.
    @Test("Follow switch rings the reported window")
    func followSwitchRingsAimedWindow() {
        let core = makeCore()
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.ensureSpace("2")
        core.state.workspaces.activate("1")
        let pids: [(UInt32, pid_t)] = [
            (10, 200), (20, 100), (30, 300),
        ]
        for (id, pid) in pids {
            core.state.windows.upsert(window(id, pid: pid))
        }
        core.state.workspaces.add(WindowID(10), to: "1")
        core.state.workspaces.add(WindowID(20), to: "2")
        core.state.workspaces.add(WindowID(30), to: "2")
        core.state.workspaces.focus(WindowID(30), in: "2")
        core.state.workspaces.focus(WindowID(10), in: "1")

        // The activation report for the hidden aimed window.
        core.handle(.windowFocused(WindowID(20)))
        #expect(core.deferred.task(for: .focusFollow) != nil)
        // The follow body's switch (its NSWorkspace guards are
        // uncheckable here; the switch is what it commits).
        core.applyFocusedSpaceSwitch(to: "2")

        let focused = core.tiler.settings.borderStyle.focusedColor
        #expect(ring(core, 20)?.colorHex == focused)
        #expect(ring(core, 30) == nil)
    }

    // MARK: - Native-switch re-track path

    /// Both windows of desktop 2 vanish when the user leaves and
    /// are re-tracked when the shortcut pulls them back. The
    /// activation notification lands first (re-tracks the aimed
    /// window, reports its focus), THEN the space-change
    /// reconcile re-tracks the other window — whose create-fold
    /// must not steal the focus the OS just reported (#636).
    @Test("Re-track after the focus report keeps the ring")
    func reTrackDoesNotStealReportedFocus() {
        // The returning-focus memory (#1207) records under each
        // window's native Space and owes at the switch: pinned —
        // Desktop 2's windows on native 10, Desktop 1's on 11 —
        // so this reads no host's SkyLight (it passed locally and
        // failed on CI on that read alone, 2026-09-02) AND reaches
        // the owe: the memory owes the window focused last (30),
        // the OS then reports 20, and 30's arrival must not pay
        // over that report.
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedMainUUID = "UUID-A"
        core.desktopMemory.readWindowSpace = {
            .hosted($0 == WindowID(10) ? 11 : 10)
        }
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")

        // On desktop 2: aimed (20) and another app (30); the
        // other window was focused last.
        core.handle(.windowCreated(window(20, pid: 100)))
        core.handle(.windowCreated(window(30, pid: 300)))
        core.handle(.windowFocused(WindowID(30)))

        // Leave for desktop 1: both vanish, its window appears.
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 11,
            secondaryCurrent: 20
        )
        core.handle(.desktopChanged)
        core.handle(
            .windowDestroyed(WindowID(20), wasMinimized: false)
        )
        core.handle(
            .windowDestroyed(WindowID(30), wasMinimized: false)
        )
        core.handle(.windowCreated(window(10, pid: 200)))
        core.handle(.windowFocused(WindowID(10)))

        // Shortcut: macOS switches back. Activation notification
        // first — the aimed window is re-tracked and reported
        // focused — then the bulk reconcile re-tracks the rest.
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.handle(.desktopChanged)
        #expect(
            core.desktopMemory.returnFocus.owed() == WindowID(30)
        )
        core.handle(.windowCreated(window(20, pid: 100)))
        core.handle(.windowFocused(WindowID(20)))
        core.handle(.windowCreated(window(30, pid: 300)))
        core.handle(
            .windowDestroyed(WindowID(10), wasMinimized: false)
        )

        #expect(
            core.state.workspaces.lastFocused == WindowID(20)
        )
        let focused = core.tiler.settings.borderStyle.focusedColor
        #expect(ring(core, 20)?.colorHex == focused)
        #expect(ring(core, 30) == nil)
    }

    /// The grant arm of the #636 condition, red-proofed: when a
    /// native switch returns a space whose members ALL left
    /// with it (`focused == nil`), the first returner must
    /// seed the focus — the settle fallback needs a target even
    /// when no focus report ever arrives.
    @Test("A returning window seeds an empty space's focus")
    func returningWindowSeedsEmptyFocus() {
        let core = makeCore()
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        core.handle(.windowCreated(window(20, pid: 100)))
        core.handle(.windowCreated(window(30, pid: 300)))
        core.handle(.desktopChanged)
        core.handle(
            .windowDestroyed(WindowID(20), wasMinimized: false)
        )
        core.handle(
            .windowDestroyed(WindowID(30), wasMinimized: false)
        )
        core.handle(.desktopChanged)
        core.handle(.windowCreated(window(20, pid: 100)))
        // No focus report replay: the seed alone must land.
        #expect(
            core.state.workspaces["1"]?.focused == WindowID(20)
        )
        #expect(
            core.state.workspaces.lastFocused == WindowID(20)
        )
    }

    /// Scope guard for the fix: a genuinely NEW window (no
    /// remembered space) still takes its space's focus — spawn
    /// focus is untouched.
    @Test("A fresh spawn still takes focus")
    func freshSpawnStillTakesFocus() {
        let core = makeCore()
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        core.handle(.windowCreated(window(10, pid: 200)))
        core.handle(.windowFocused(WindowID(10)))
        core.handle(.windowCreated(window(11, pid: 200)))
        #expect(
            core.state.workspaces.lastFocused == WindowID(11)
        )
    }
}
