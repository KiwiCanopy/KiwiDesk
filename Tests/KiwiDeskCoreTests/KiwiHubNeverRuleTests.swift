import AppKit
import Testing

@testable import KiwiDeskCore

/// A window rule's `never` (#4539): the window is nowhere in Jump to
/// window, typing included, and nothing outside the list changes.
@Suite("A window rule's never in Jump to window (#4539)", .serialized)
@MainActor
struct KiwiHubNeverRuleTests {
    private static let bundle = "app.test.zen"
    private static let pid: pid_t = 900_001
    private static let bare = [Self.bundle: "never"]
    private static let titled = ["\(Self.bundle):Log": "never"]

    private func makeCore(
        _ rules: [String: String],
        hidden: Bool = false
    ) -> KiwiCore {
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        pinTwoDisplays(core)
        core.eventLoop.activationPolicy = { _ in .regular }
        core.eventLoop.runningApplications = {
            [
                RunningApp(
                    pid: Self.pid,
                    activationPolicy: .regular,
                    ref: AppRef(bundleID: Self.bundle, name: "Zen"),
                    isHidden: hidden
                )
            ]
        }
        core.jump.knownWindows = { nil }
        core.frontmostPIDProvider = { 1 }
        for space in ["1", "2"] as [SpaceID] {
            core.state.workspaces.ensureSpace(space)
        }
        core.state.workspaces.activate("1")
        core.setAppWide(persisting: false) {
            $0.kiwiHubWindowRules = KiwiHubWindowRules(stored: rules)
        }
        return core
    }

    private func track(
        _ core: KiwiCore,
        _ id: UInt32,
        pid: pid_t = Self.pid,
        bundle: String = Self.bundle,
        title: String = "Log 1",
        subrole: String = kAXStandardWindowSubrole,
        overlay: Bool = false
    ) {
        core.state.windows.upsert(
            ManagedWindow(
                id: WindowID(id),
                pid: pid,
                appName: "Zen",
                appBundleID: bundle,
                title: title,
                isFloating: overlay,
                isTransientOverlay: overlay,
                subrole: subrole
            )
        )
        core.state.workspaces.add(WindowID(id), to: "1")
        core.state.stampFocusRecency(WindowID(id))
    }

    private func ids(_ rows: [JumpEntry]) -> [JumpEntry.Target] {
        rows.map(\.target)
    }

    @Test("it has no row, tile or last use, and typing finds none")
    func nowhere() {
        for rules in [Self.bare, Self.titled] {
            let core = makeCore(rules)
            track(core, 2, pid: 900_002, bundle: "app.other")
            track(core, 1)
            let snapshot = core.jumpSnapshot()
            #expect(ids(snapshot.entries) == [.window(WindowID(2))])
            #expect(ids(snapshot.leftOut) == [.window(WindowID(1))])
            #expect(snapshot.apps.map(\.pid) == [900_002])
            #expect(snapshot.lastUsed == .window(WindowID(2)))
            let found = JumpSearch.matches(snapshot.entries, query: "log")
            #expect(found.map(\.entry.target) == [.window(WindowID(2))])
        }
    }

    @Test("a titled rule beats the bare one, both ways")
    func precedence() {
        for (app, title, listed) in [
            ("never", "list", true), ("list", "never", false),
        ] {
            let core = makeCore([
                Self.bundle: app, "\(Self.bundle):Log": title,
            ])
            track(core, 1)
            #expect(core.jumpEntries().isEmpty == !listed)
        }
    }

    @Test("minimized, away and extra windows are left out too")
    func everyBuilder() {
        let minimized = makeCore(Self.titled)
        track(minimized, 1)
        minimized.state.rememberMinimized(WindowID(1))
        minimized.state.windows.remove(WindowID(1))
        minimized.state.workspaces.remove(WindowID(1))
        let away = makeCore(Self.titled)
        away.state.awayWindows[WindowID(1)] = AwayWindow(
            id: WindowID(1),
            pid: Self.pid,
            appName: "Zen",
            appBundleID: Self.bundle,
            title: "Log 1",
            nativeSpace: 11
        )
        let extra = makeCore(Self.titled)
        track(extra, 1, overlay: true)
        for core in [minimized, away, extra] {
            let snapshot = core.jumpSnapshot()
            #expect(snapshot.entries.isEmpty)
            #expect(ids(snapshot.leftOut) == [.window(WindowID(1))])
        }
    }

    @Test("a hidden app's row follows the bare rule alone")
    func hiddenApp() {
        for (rules, count) in [(Self.bare, 0), (Self.titled, 1)] {
            let core = makeCore(rules, hidden: true)
            let snapshot = core.jumpSnapshot()
            #expect(snapshot.entries.count == count)
            // Nor does Applications offer to open the running app.
            #expect(snapshot.running.first?.listed == true)
        }
    }

    /// "Reopen" would be wrong for an app that has a window.
    @Test("an app whose windows are all left out has no app row")
    func applicationsRow() {
        let core = makeCore(Self.bare)
        #expect(core.jumpSnapshot().running.first?.listed == false)
        track(core, 1)
        #expect(core.jumpSnapshot().running.first?.listed == true)
    }

    @Test("a dialog on never is as one without a rule")
    func dialog() {
        for rules in [[:], Self.titled] {
            let core = makeCore(rules)
            track(core, 1, subrole: kAXDialogSubrole, overlay: true)
            let snapshot = core.jumpSnapshot()
            #expect(snapshot.entries.isEmpty && snapshot.leftOut.isEmpty)
            #expect(snapshot.running.first?.hasExtraWindow == false)
        }
    }

    @Test("the current window and its tile show all the same")
    func currentWindow() {
        let core = makeCore(Self.bare)
        track(core, 1)
        core.state.workspaces.focus(WindowID(1), in: "1")
        core.frontmostPIDProvider = { Self.pid }
        let snapshot = core.jumpSnapshot()
        #expect(snapshot.yours?.target == .window(WindowID(1)))
        #expect(snapshot.apps.map(\.pid) == [Self.pid])
        #expect(snapshot.leftOut.isEmpty)
    }

    @Test("the Spaces side and move_here answer as without it")
    func elsewhere() {
        for rules in [[:], Self.bare] {
            let core = makeCore(rules)
            track(core, 1)
            #expect(
                core.overviewMoveRefusal(WindowID(1), into: "2", follow: false)
                    == nil
            )
            #expect(
                core.moveHereRefusal(.window(WindowID(1))) == nil
            )
        }
    }
}
