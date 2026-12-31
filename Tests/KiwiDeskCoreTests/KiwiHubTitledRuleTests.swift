import AppKit
import Testing

@testable import KiwiDeskCore

/// A window rule with a title also reaches a dialog, panel or popup
/// (#4539), whose row allows the jump alone; nothing outside the
/// Windows side changes.
@Suite("Titled window rules reach dialogs and popups (#4539)", .serialized)
@MainActor
struct KiwiHubTitledRuleTests {
    private static let bundle = "app.test.zen"
    private static let pid: pid_t = 900_001
    private let dialog = JumpEntry.Target.window(WindowID(1))

    private func makeCore(
        _ rules: [String: String],
        extra: String? = nil
    ) -> KiwiCore {
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        pinTwoDisplays(core)
        core.eventLoop.runningApplications = { [] }
        core.jump.knownWindows = { nil }
        for space in ["1", "2"] as [SpaceID] {
            core.state.workspaces.ensureSpace(space)
        }
        core.state.workspaces.activate("1")
        core.setAppWide(persisting: false) {
            $0.kiwiHubWindowRules = KiwiHubWindowRules(
                stored: rules,
                extra: extra
            )
        }
        return core
    }

    private func track(
        _ core: KiwiCore,
        _ id: UInt32,
        title: String,
        in space: SpaceID = "1",
        subrole: String = kAXDialogSubrole
    ) {
        let overlay = subrole != kAXStandardWindowSubrole
        core.state.windows.upsert(
            ManagedWindow(
                id: WindowID(id),
                pid: Self.pid,
                appName: "Zen",
                appBundleID: Self.bundle,
                title: title,
                isFloating: overlay,
                isTransientOverlay: overlay,
                subrole: subrole
            )
        )
        core.state.workspaces.add(WindowID(id), to: space)
    }

    private func row(_ core: KiwiCore) -> JumpEntry? {
        core.jumpEntries().first { $0.target == dialog }
    }

    @Test("a titled rule admits each kind, on its own word")
    func admits() {
        for subrole in [
            kAXDialogSubrole, kAXFloatingWindowSubrole, "AXUnknown",
        ] {
            for word in KiwiHubWindowRule.allCases {
                let core = makeCore(["\(Self.bundle):Sharing": word.rawValue])
                track(core, 1, title: "Sharing now", subrole: subrole)
                let row = row(core)
                #expect(row?.needsQuery == (word == .search))
                #expect(row?.isExtra == true)
            }
        }
    }

    @Test("a bare rule, the extra windows' and a later word admit none")
    func othersAdmitNone() {
        for (rules, extra) in [
            ([Self.bundle: "list"], "list"),
            (["\(Self.bundle):Other": "list"], nil),
            (["\(Self.bundle):Sharing": "later"], "list"),
            (["app.test.else:Sharing": "list"], nil),
        ] as [([String: String], String?)] {
            let core = makeCore(rules, extra: extra)
            track(core, 1, title: "Sharing now")
            #expect(row(core) == nil, "\(rules)")
        }
    }

    @Test("its row allows the jump alone, drawn and at the press")
    func jumpOnly() throws {
        let core = makeCore(["\(Self.bundle):Sharing": "list"])
        track(core, 1, title: "Sharing now", in: "2")
        track(core, 2, title: "Page", subrole: kAXStandardWindowSubrole)
        core.state.workspaces.focus(WindowID(2), in: "1")
        let row = try #require(row(core))
        #expect(row.moveBlock == .extraWindow)
        #expect(row.swapBlock == .floating)
        #expect(!row.movesHere)
        #expect(core.listMoveHereRefusal(row.target) == .extraWindow)
        #expect(core.listSwapRefusal(row.target) == .floating)
        // The window beside it keeps its own answers.
        let page = try #require(
            core.jumpEntries().first { $0.target != dialog }
        )
        #expect(core.listMoveHereRefusal(page.target) == nil)
        #expect(page.moveBlock == nil)
        #expect(!page.isExtra)
    }

    /// The Spaces side and the verbs ask the target, never the row.
    @Test("a rule changes no answer outside the Windows side")
    func otherSidesStand() {
        for rules in [[:], ["\(Self.bundle):Sharing": "list"]] {
            let core = makeCore(rules)
            track(core, 1, title: "Sharing now", in: "2")
            #expect(core.moveHereRefusal(dialog) == nil)
            #expect(
                core.overviewMoveRefusal(WindowID(1), into: "1", follow: false)
                    == nil
            )
        }
    }

    @Test("it is never last used, and its app keeps its other row")
    func neverLastUsed() {
        let core = makeCore(["\(Self.bundle):Sharing": "list"])
        core.eventLoop.runningApplications = {
            [
                RunningApp(
                    pid: Self.pid,
                    activationPolicy: .regular,
                    ref: AppRef(bundleID: Self.bundle, name: "Zen"),
                    isHidden: false
                )
            ]
        }
        core.openOrFocus.runningAppPID = { _ in Self.pid }
        let app = JumpActTarget.app(Self.bundle)
        #expect(core.jumpActRefusal(.hide, on: app) == .noWindows)
        track(core, 1, title: "Sharing now")
        core.state.stampFocusRecency(WindowID(1))
        core.frontmostPIDProvider = { 1 }
        let snapshot = core.jumpSnapshot()
        #expect(snapshot.lastUsed == nil)
        #expect(snapshot.apps.map(\.pid) == [Self.pid])
        #expect(snapshot.running.first?.listed == false)
        #expect(snapshot.running.first?.hasExtraWindow == true)
        #expect(core.jumpActRefusal(.hide, on: app) == nil)
    }

    @Test("a minimized panel stays listed and movable as before")
    func minimizedStands() {
        let core = makeCore(["\(Self.bundle):Sharing": "list"])
        track(core, 1, title: "Sharing now")
        core.state.rememberMinimized(WindowID(1))
        core.state.windows.remove(WindowID(1))
        core.state.workspaces.remove(WindowID(1))
        let row = row(core)
        #expect(row?.status == .minimized)
        #expect(row?.isExtra == false)
        #expect(row?.moveBlock == nil)
        #expect(core.jumpHolds(dialog))
    }

    @Test("a window is held while any store the list reads has it")
    func holds() {
        let core = makeCore([:])
        #expect(!core.jumpHolds(dialog))
        #expect(core.jumpHolds(.hiddenApp(1)))
        track(core, 1, title: "Sharing now")
        #expect(core.jumpHolds(dialog))
        core.state.windows.remove(WindowID(1))
        #expect(!core.jumpHolds(dialog))
        // A minimize record outlives a close, so the list's check holds.
        core.state.rememberMinimized(WindowID(1))
        track(core, 1, title: "Sharing now")
        core.state.rememberMinimized(WindowID(1))
        core.state.windows.remove(WindowID(1))
        #expect(core.jumpHolds(dialog))
        core.jump.knownWindows = { [] }
        #expect(!core.jumpHolds(dialog))
        core.state.awayWindows[WindowID(1)] = AwayWindow(
            id: WindowID(1),
            pid: Self.pid,
            appName: "Zen",
            appBundleID: Self.bundle,
            title: "Page",
            nativeSpace: 11
        )
        #expect(core.jumpHolds(dialog))
        // A pocketed window whose app hides stays in its slot alone.
        core.state.awayWindows[WindowID(1)] = nil
        track(core, 1, title: "Page", subrole: kAXStandardWindowSubrole)
        core.state.markPocketWindow(WindowID(1))
        core.state.pocketWindow(WindowID(1))
        core.state.windows.remove(WindowID(1))
        #expect(core.jumpHolds(dialog))
    }
}
