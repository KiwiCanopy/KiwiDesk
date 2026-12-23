import Foundation
import Testing

@testable import KiwiDeskCore

/// A window stays on its macOS Desktop unless a call names another
/// (#4233): `gather`, `move_here` and KiwiHub's Move here and Swap
/// here leave it there, cued. The bridge is present throughout, so
/// a move or a switch would be recorded. Topology: the #888 fixture,
/// Desktop 1 (id 10) shown and Desktop 2 (id 11) hidden.
///
/// `WMBridge.classResolverOverride` is process-global, so
/// serialized.
@Suite("A window stays on its Desktop (#4233)", .serialized)
@MainActor
struct WindowStaysOnDesktopTests {
    private static let bundle = "app.test.notes"
    private let pid: pid_t = 900_233
    private let away = WindowID(7)

    @MainActor
    private final class Recorder {
        var logs: [String] = []
        var opened: [String] = []
        var restored: [UInt32] = []
        func cued(_ refusal: WindowActionRefusal) -> Bool {
            logs.contains { $0.contains(refusal.logReason) }
        }
    }

    private func makeCore() -> (KiwiCore, Recorder) {
        DesktopVerbBridge.reset()
        WMBridge.classResolverOverride = { desktopVerbBridgeClasses[$0] }
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        let recorder = Recorder()
        core.onLog = { recorder.logs.append($0) }
        core.openOrFocus.runningAppPID = { [pid] _ in pid }
        core.openOrFocus.activate = { _ in }
        core.openOrFocus.deminiaturize = { recorder.restored.append($1.raw) }
        core.openOrFocus.openApp = { id, _ in
            recorder.opened.append(id)
            return true
        }
        core.eventLoop.shadows.focusedWindow = { _ in nil }
        for space: SpaceID in ["1", "2", "3"] {
            core.state.workspaces.ensureSpace(space)
        }
        core.state.workspaces.activate("1")
        return (core, recorder)
    }

    private func teardown() {
        WMBridge.classResolverOverride = nil
    }

    private func track(
        _ core: KiwiCore,
        _ id: UInt32,
        in space: SpaceID,
        title: String = ""
    ) {
        var window = ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Notes",
            appBundleID: Self.bundle
        )
        window.title = title
        core.state.apply(.windowCreated(window))
        core.state.workspaces.add(WindowID(id), to: space)
    }

    /// Window 7 up on Desktop 2.
    private func park(
        _ core: KiwiCore,
        title: String = "",
        filed: Bool = true
    ) {
        core.state.awayWindows[away] = AwayWindow(
            id: away,
            pid: pid,
            appName: "Notes",
            appBundleID: Self.bundle,
            title: title,
            nativeSpace: 11
        )
        if filed { core.state.rememberedSpaces[away] = .departed("2") }
        core.desktopMemory.readWindowSpace = { [away] in
            .hosted($0 == away ? 11 : 10)
        }
    }

    private func minimize(_ core: KiwiCore, _ id: UInt32) {
        var effects = AppliedEffects()
        core.state.applyWindowDestroyed(
            WindowID(id),
            wasMinimized: true,
            effects: &effects
        )
    }

    private func run(
        _ core: KiwiCore,
        _ verb: String,
        _ text: String? = nil
    ) -> Bool {
        core.execute(
            verb,
            args: [.string(Self.bundle)] + (text.map { [.string($0)] } ?? [])
        ).isSuccess
    }

    private func expectUntouched(_ core: KiwiCore, _ recorder: Recorder) {
        #expect(DesktopVerbBridge.moves.isEmpty)
        #expect(DesktopVerbBridge.switches.isEmpty)
        #expect(recorder.opened.isEmpty)
        #expect(core.jump.owed == nil)
        #expect(core.followFocus.owed() == nil)
    }

    // MARK: - gather

    @Test("gather names the Desktop when no window is left here")
    func gatherOnlyAway() {
        let (core, recorder) = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        park(core)
        #expect(!run(core, "gather"))
        #expect(recorder.cued(.cannotMoveHereOtherDesktop))
        #expect(core.state.rememberedSpaces[away] == .departed("2"))
        expectUntouched(core, recorder)
    }

    @Test("gather takes the windows here and leaves the away one")
    func gatherLeavesAway() {
        let (core, recorder) = makeCore()
        defer { teardown() }
        track(core, 1, in: "2")
        park(core)
        #expect(run(core, "gather"))
        #expect(core.state.workspaces.space(of: WindowID(1)) == "1")
        #expect(core.state.rememberedSpaces[away] == .departed("2"))
        #expect(!recorder.cued(.cannotMoveHereOtherDesktop))
        expectUntouched(core, recorder)
    }

    /// A slow app's window outlives its Desktop in the state.
    @Test("a window still tracked off its Desktop is left there")
    func trackedElsewhereStays() {
        for verb in ["gather", "move_here"] {
            let (core, recorder) = makeCore()
            defer { teardown() }
            track(core, 2, in: "2")
            core.windowIsOnShownDesktop = { _ in false }
            #expect(!run(core, verb), "\(verb)")
            #expect(recorder.cued(.cannotMoveHereOtherDesktop), "\(verb)")
            #expect(core.state.workspaces.space(of: WindowID(2)) == "2")
        }
    }

    // MARK: - move_here

    @Test("move_here names the Desktop, filed or not, and opens nothing")
    func moveHereOnlyAway() {
        for filed in [true, false] {
            let (core, recorder) = makeCore()
            defer { teardown() }
            park(core, filed: filed)
            #expect(!run(core, "move_here"), "filed \(filed)")
            #expect(recorder.cued(.cannotMoveHereOtherDesktop))
            expectUntouched(core, recorder)
        }
    }

    @Test("one window here and one away: the Desktop is the reason")
    func moveHereBesideOneHere() {
        let (core, recorder) = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        park(core)
        #expect(!run(core, "move_here"))
        #expect(recorder.cued(.cannotMoveHereOtherDesktop))
        #expect(!recorder.cued(.allHere(app: "")))
    }

    @Test("a window that can move outranks a more recent away one")
    func moveHereTakesTheMovable() {
        let (core, _) = makeCore()
        defer { teardown() }
        track(core, 1, in: "2")
        track(core, 7, in: "3")
        core.state.stampFocusRecency(WindowID(1))
        core.state.stampFocusRecency(away)
        core.state.apply(.windowDestroyed(away, wasMinimized: false))
        park(core)
        #expect(run(core, "move_here"))
        #expect(core.state.workspaces.space(of: WindowID(1)) == "1")
    }

    @Test("a text matching only the away window names its Desktop")
    func moveHereText() {
        let (core, recorder) = makeCore()
        defer { teardown() }
        track(core, 1, in: "2", title: "Drafts")
        park(core, title: "Inbox")
        #expect(!run(core, "move_here", "inbox"))
        #expect(recorder.cued(.cannotMoveHereOtherDesktop))
        #expect(core.state.workspaces.space(of: WindowID(1)) == "2")
        #expect(!run(core, "move_here", "trash"))
        #expect(recorder.cued(.noTitleMatch(app: "", text: "")))
    }

    // MARK: - Move here and Swap here

    /// Row and press name one Desktop.
    private func expectRefused(
        _ core: KiwiCore,
        _ recorder: Recorder,
        _ id: WindowID
    ) {
        let target = JumpEntry.Target.window(id)
        let row = core.jumpEntries().first { $0.target == target }
        #expect(row?.moveBlock == .otherDesktop(2))
        #expect(row?.movesHere == false)
        #expect(core.moveHereRefusal(target) == .otherDesktop(2))
        #expect(!core.moveHere(target))
        #expect(recorder.cued(.cannotMoveHereOtherDesktop))
        #expect(row?.swapBlock == .otherDesktop(2))
        #expect(core.swapRefusal(target) == .otherDesktop(2))
        core.swapHere(target)
        #expect(recorder.cued(.cannotSwapHiddenDesktop))
    }

    @Test("an away row and its presses name its Desktop")
    func awayRow() {
        let (core, recorder) = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        core.state.workspaces.focus(WindowID(1), in: "1")
        park(core)
        expectRefused(core, recorder, away)
        #expect(core.state.workspaces.space(of: WindowID(1)) == "1")
        expectUntouched(core, recorder)
    }

    /// Its un-minimize would open it on Desktop 2.
    @Test("a window minimized on another Desktop stays minimized")
    func minimizedElsewhere() {
        let (core, recorder) = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        track(core, 4, in: "2")
        core.state.workspaces.focus(WindowID(1), in: "1")
        minimize(core, 4)
        core.windowIsOnShownDesktop = { $0 != WindowID(4) }
        core.desktopMemory.readWindowSpace = {
            .hosted($0 == WindowID(4) ? 11 : 10)
        }
        expectRefused(core, recorder, WindowID(4))
        #expect(!run(core, "move_here"))
        #expect(recorder.restored.isEmpty)
        expectUntouched(core, recorder)
        // The control: hosted here, the same record is restored.
        core.windowIsOnShownDesktop = { _ in true }
        #expect(core.moveHere(.window(WindowID(4))))
        #expect(recorder.restored == [4])
    }

    @Test("a pocketed window on another Desktop is not taken out")
    func pocketedElsewhere() {
        let (core, recorder) = makeCore()
        defer { teardown() }
        track(core, 7, in: "2")
        core.state.markPocketWindow(away)
        core.state.pocketWindow(away)
        core.state.apply(.windowDestroyed(away, wasMinimized: false))
        park(core)
        #expect(!core.moveHere(.window(away)))
        #expect(recorder.cued(.cannotMoveHereOtherDesktop))
        #expect(core.state.isPocketed(away))
    }

    /// The list asks no compositor per row; the press does.
    @Test("a tracked window off its Desktop is refused at the press")
    func trackedElsewherePress() {
        let (core, recorder) = makeCore()
        defer { teardown() }
        track(core, 2, in: "2")
        core.windowIsOnShownDesktop = { _ in false }
        core.desktopMemory.readWindowSpace = { _ in .hosted(11) }
        let target = JumpEntry.Target.window(WindowID(2))
        #expect(core.moveHereRefusal(target) == .otherDesktop(2))
        #expect(!core.moveHere(target))
        #expect(recorder.cued(.cannotMoveHereOtherDesktop))
        #expect(core.state.workspaces.space(of: WindowID(2)) == "2")
        track(core, 1, in: "1")
        core.state.workspaces.focus(WindowID(1), in: "1")
        #expect(core.swapRefusal(target) == .otherDesktop(2))
        core.swapHere(target)
        #expect(recorder.cued(.cannotSwapHiddenDesktop))
        #expect(core.state.workspaces.space(of: WindowID(2)) == "2")
        #expect(core.state.workspaces.space(of: WindowID(1)) == "1")
    }

    /// The ledger keeps a closed window until its next look.
    @Test(
        "a window closed while away never stands in for its app",
        arguments: [SkyLight.SpaceID(11), 98]
    )
    func closedWhileAway(host: SkyLight.SpaceID) {
        let (core, _) = makeCore()
        defer { teardown() }
        core.desktopMemory.topology.pinnedSpaces?.append(
            authoritySpace(98, display: "UUID-A", isUser: false)
        )
        park(core)
        core.state.awayWindows[away]?.nativeSpace = host
        #expect(
            core.moveHerePick(bundleID: Self.bundle, into: "1", text: nil)
                != .noWindow
        )
        core.desktopMemory.readWindowSpace = { _ in .gone }
        #expect(
            core.moveHerePick(bundleID: Self.bundle, into: "1", text: nil)
                == .noWindow
        )
    }

    @Test("swap by id refuses an away window")
    func swapVerb() {
        let (core, recorder) = makeCore()
        defer { teardown() }
        track(core, 1, in: "1")
        park(core)
        #expect(
            !core.execute(
                "swap",
                args: [.number(Double(away.raw)), .number(1)]
            ).isSuccess
        )
        expectUntouched(core, recorder)
    }
}
