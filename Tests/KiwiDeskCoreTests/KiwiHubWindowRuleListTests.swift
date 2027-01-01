import AppKit
import Testing

@testable import KiwiDeskCore

/// What a window rule does to Jump to window's rows (#4526): every
/// builder of a row asks it, each with its own default.
@Suite("Window rules in Jump to window (#4526)", .serialized)
@MainActor
struct KiwiHubWindowRuleListTests {
    nonisolated private static let bundle = "app.test.zen"

    private func makeCore(_ rules: [String: String]) -> KiwiCore {
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        pinTwoDisplays(core)
        core.eventLoop.runningApplications = { [] }
        core.jump.knownWindows = { nil }
        core.state.workspaces.ensureSpace("1")
        core.state.workspaces.activate("1")
        core.setAppWide(persisting: false) {
            $0.kiwiHubWindowRules = KiwiHubWindowRules(stored: rules)
        }
        return core
    }

    private func track(
        _ core: KiwiCore,
        _ id: UInt32,
        pid: pid_t = 900_001,
        bundle: String? = Self.bundle,
        title: String,
        overlay: Bool = false,
        subrole: String = kAXStandardWindowSubrole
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
    }

    private func row(
        _ core: KiwiCore,
        _ id: UInt32 = 1
    ) -> JumpEntry? {
        core.jumpEntries().first { $0.target == .window(WindowID(id)) }
    }

    private func running(hidden: Bool) -> RunningApp {
        RunningApp(
            pid: 900_001,
            activationPolicy: .regular,
            ref: AppRef(bundleID: Self.bundle, name: "Zen"),
            isHidden: hidden
        )
    }

    @Test("a tracked window follows its rule, else its own default")
    func tracked() {
        for overlay in [false, true] {
            for (rule, isUnderMore) in [
                (nil, overlay), ("more", true), ("list", false),
                ("later", overlay),
            ] as [(String?, Bool)] {
                let core = makeCore(rule.map { [Self.bundle: $0] } ?? [:])
                track(core, 1, title: "Video", overlay: overlay)
                #expect(row(core)?.isUnderMore == isUnderMore)
                #expect(row(core)?.isExtra == overlay)
            }
        }
    }

    @Test("the rule reads the title, and a process name for no bundle id")
    func byTitleAndName() {
        let core = makeCore([
            "\(Self.bundle):Log": "more", "zen": "more",
        ])
        track(core, 1, title: "Log 1")
        track(core, 2, title: "Page")
        track(core, 3, bundle: nil, title: "Page")
        #expect(row(core, 1)?.isUnderMore == true)
        #expect(row(core, 2)?.isUnderMore == false)
        #expect(row(core, 3)?.isUnderMore == true)
    }

    /// It is under Minimized, as any window without a rule (#4525).
    @Test("a minimized extra window stays listed")
    func minimizedExtra() {
        for (rules, isUnderMore) in [
            ([:], false), ([Self.bundle: "more"], true),
        ] as [([String: String], Bool)] {
            let core = makeCore(rules)
            track(core, 1, title: "Video", overlay: true)
            core.state.rememberMinimized(WindowID(1))
            core.state.windows.remove(WindowID(1))
            core.state.workspaces.remove(WindowID(1))
            #expect(row(core)?.isExtra == true)
            #expect(row(core)?.isUnderMore == isUnderMore)
        }
    }

    @Test("a rule for the app shows no menu or popup")
    func popupsStayOut() {
        let core = makeCore([Self.bundle: "list"])
        track(core, 1, title: "Menu", overlay: true, subrole: "AXUnknown")
        track(core, 2, title: "", overlay: true)
        #expect(core.jumpEntries().isEmpty)
    }

    @Test("a window on another Desktop follows its rule by title")
    func away() {
        for (rules, isUnderMore) in [
            ([:], false), ([Self.bundle: "more"], true),
            (["\(Self.bundle):Log": "more"], true),
            (["\(Self.bundle):Page": "more"], false),
        ] as [([String: String], Bool)] {
            let core = makeCore(rules)
            core.state.awayWindows[WindowID(1)] = AwayWindow(
                id: WindowID(1),
                pid: 900_001,
                appName: "Zen",
                appBundleID: Self.bundle,
                title: "Log 1",
                nativeSpace: 11
            )
            #expect(row(core)?.isUnderMore == isUnderMore)
        }
    }

    @Test("a minimized window follows its rule by title")
    func minimized() {
        for (rules, isUnderMore) in [
            ([:], false), (["\(Self.bundle):Log": "more"], true),
            (["\(Self.bundle):Page": "more"], false),
        ] as [([String: String], Bool)] {
            let core = makeCore(rules)
            track(core, 1, title: "Log 1")
            core.state.rememberMinimized(WindowID(1))
            core.state.windows.remove(WindowID(1))
            core.state.workspaces.remove(WindowID(1))
            #expect(row(core)?.status == .minimized)
            #expect(row(core)?.isUnderMore == isUnderMore)
        }
    }

    @Test("a hidden app's row follows the bare rule alone")
    func hiddenApp() {
        for (rules, isUnderMore) in [
            ([:], false), ([Self.bundle: "more"], true),
            (["\(Self.bundle):Log": "more"], false),
        ] as [([String: String], Bool)] {
            let core = makeCore(rules)
            core.eventLoop.activationPolicy = { _ in .regular }
            core.eventLoop.runningApplications = {
                [running(hidden: true)]
            }
            let entry = core.jumpEntries().first { $0.isHiddenApp }
            #expect(entry?.isUnderMore == isUnderMore)
        }
    }

    /// ui-designer, 2026-12-31.
    @Test("an app under More windows has no tile and no Applications row")
    func appUnderMore() {
        let core = makeCore([Self.bundle: "more"])
        core.eventLoop.runningApplications = { [running(hidden: false)] }
        core.frontmostPIDProvider = { 1 }
        track(core, 1, title: "Page")
        track(core, 2, pid: 900_002, bundle: "app.other", title: "Page")
        core.state.stampFocusRecency(WindowID(2))
        core.state.stampFocusRecency(WindowID(1))
        let snapshot = core.jumpSnapshot()
        #expect(snapshot.apps.map(\.pid) == [900_002])
        #expect(snapshot.lastUsed == .window(WindowID(2)))
        #expect(snapshot.running.first?.listed == true)
        // Found in its usual section, the more recent one first.
        let found = JumpSearch.matches(snapshot.entries, query: "zen")
        #expect(
            found.map(\.entry.target)
                == [.window(WindowID(1)), .window(WindowID(2))]
        )
    }

    /// ui-designer, 2026-12-31.
    @Test("an extra window on list has a tile and is never last used")
    func extraOnList() {
        let core = makeCore([Self.bundle: "list"])
        core.frontmostPIDProvider = { 1 }
        track(core, 1, title: "Video", overlay: true)
        track(core, 2, pid: 900_002, bundle: "app.other", title: "Page")
        core.state.stampFocusRecency(WindowID(2))
        core.state.stampFocusRecency(WindowID(1))
        let snapshot = core.jumpSnapshot()
        #expect(Set(snapshot.apps.map(\.pid)) == [900_001, 900_002])
        #expect(snapshot.lastUsed == .window(WindowID(2)))
        // After the open windows, however recent.
        let atRest = JumpSearch.matches(snapshot.entries, query: "")
        #expect(
            atRest.map(\.entry.target)
                == [.window(WindowID(2)), .window(WindowID(1))]
        )
    }

    @Test("the current window shows whatever its rule")
    func currentWindowStays() {
        let core = makeCore([Self.bundle: "more"])
        track(core, 1, title: "Page")
        core.state.workspaces.focus(WindowID(1), in: "1")
        core.frontmostPIDProvider = { 900_001 }
        let snapshot = core.jumpSnapshot()
        #expect(snapshot.yours?.target == .window(WindowID(1)))
        #expect(snapshot.apps.map(\.pid) == [900_001])
    }
}
