import AppKit
import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// KiwiHub's ⌘↩, Core's half (#3704): the press asks
/// `newWindowRefusal`, and `openNewWindow` presses a running app's
/// New Window row, activating it only where it shows a window,
/// reopens it where the row is missing and it shows none, launches
/// one that is not running, and owes the launch follow. Main-actor
/// spend: one test core per test.
@Suite("KiwiHub opens a new window (#3704)", .serialized)
@MainActor
struct JumpNewWindowTests {
    static let notes = "app.test.notes"
    static let pid: pid_t = 900_011

    final class Recorder {
        var pressed: [pid_t] = []
        var activated: [pid_t] = []
        var opened: [(String, OpenAppMode)] = []
    }

    private func makeCore(
        visible: Int = 1,
        minimized: [WindowID] = [],
        pressAnswers: Bool = true,
        running: Bool = true
    ) -> (KiwiCore, Recorder) {
        let core = makeTestCore()
        let recorder = Recorder()
        core.eventLoop.processIdentity.appAt = { asked in
            RunningApp(
                pid: asked,
                activationPolicy: .regular,
                ref: AppRef(bundleID: Self.notes, name: "Notes")
            )
        }
        core.eventLoop.processIdentity.runs = { $0 == Self.pid }
        core.openOrFocus.runningAppPID = {
            running && $0 == Self.notes ? Self.pid : nil
        }
        core.openOrFocus.resolves = { $0 == Self.notes }
        core.openOrFocus.census = { _ in
            KiwiCore.AppWindowCensus(visible: visible, minimized: minimized)
        }
        core.openOrFocus.activate = { recorder.activated.append($0) }
        core.openOrFocus.openApp = { id, mode in
            recorder.opened.append((id, mode))
            return true
        }
        core.windowActions.newWindow = { pid, done in
            recorder.pressed.append(pid)
            done(pressAnswers)
        }
        core.state.workspaces.ensureSpace(SpaceID("1"))
        core.state.workspaces.activate("1")
        return (core, recorder)
    }

    @Test("a running app showing a window is activated and pressed")
    func pressesTheRow() {
        let (core, recorder) = makeCore()
        #expect(core.newWindowRefusal(.process(Self.pid)) == nil)
        #expect(core.openNewWindow(.process(Self.pid)))
        #expect(recorder.activated == [Self.pid])
        #expect(recorder.pressed == [Self.pid])
        #expect(recorder.opened.isEmpty)
        #expect(core.launchFollow.owed() == Self.notes)
    }

    @Test("one showing no window here is pressed unactivated, else reopened")
    func windowlessIsReopened() {
        let (core, recorder) = makeCore(visible: 0, pressAnswers: false)
        #expect(core.openNewWindow(.app("App.Test.Notes")))
        #expect(recorder.activated.isEmpty)
        #expect(recorder.pressed == [Self.pid])
        #expect(recorder.opened.map(\.0) == [Self.notes])
        #expect(recorder.opened.map(\.1) == [.reopen])
    }

    @Test("a minimized window counts as shown; an app row owes its follow")
    func minimizedShowsAndAppRowOwes() {
        let (core, recorder) = makeCore(visible: 0, minimized: [WindowID(5)])
        #expect(core.openNewWindow(.app("App.Test.Notes")))
        #expect(recorder.activated == [Self.pid])
        #expect(recorder.opened.isEmpty)
        #expect(core.launchFollow.owed() == Self.notes)
    }

    @Test("a refused target opens nothing, by the verb's own ask")
    func verbRefuses() {
        let (core, recorder) = makeCore()
        core.eventLoop.processIdentity.runs = { _ in false }
        #expect(!core.openNewWindow(.process(Self.pid)))
        #expect(recorder.pressed.isEmpty)
    }

    @Test("an app with no bundle id is keyed by its name")
    func nameKeysTheFollow() {
        let (core, recorder) = makeCore()
        core.eventLoop.processIdentity.appAt = { asked in
            RunningApp(
                pid: asked,
                activationPolicy: .regular,
                ref: AppRef(bundleID: nil, name: "Tool")
            )
        }
        #expect(core.openNewWindow(.process(Self.pid)))
        #expect(recorder.pressed == [Self.pid])
        #expect(core.launchFollow.owed() == "tool")
    }

    @Test("a press that opens nothing retires the follow")
    func failedPressRetires() {
        let (core, _) = makeCore(pressAnswers: false)
        core.openNewWindow(.process(Self.pid))
        #expect(core.launchFollow.owed() == nil)
    }

    @Test("an app that is not running is launched")
    func launches() {
        let (core, recorder) = makeCore(running: false)
        #expect(core.newWindowRefusal(.app(Self.notes)) == nil)
        #expect(core.openNewWindow(.app(Self.notes)))
        #expect(recorder.pressed.isEmpty)
        #expect(recorder.opened.map(\.1) == [.reopen])
        #expect(core.launchFollow.owed() == Self.notes)
    }

    @Test("a gone process, a missing app and KiwiDesk itself refuse")
    func refusals() {
        let (core, _) = makeCore(running: false)
        #expect(core.newWindowRefusal(.process(900_099)) == .notFound)
        #expect(core.newWindowRefusal(.app("app.test.gone")) == .notFound)
        #expect(core.newWindowRefusal(.process(getpid())) == .noNewWindow)
    }

    /// Display A unsplit with Space 1, focused; display B split,
    /// Space 3 left and Space 4 right (`JumpHereAreaTests`' desk).
    @Test("the here Space of the panel's area becomes active first")
    func entersHere() throws {
        let core = makeAuthorityCore()
        let wide = Display(
            id: DisplayID(2),
            name: "B",
            frame: CGRect(x: 100, y: 0, width: 3440, height: 1440)
        )
        let split = ScreenSplit.whole(width: 3440, height: 1440)
            .splitting(0, .sideBySide)
        core.state.workspaces.setAreaSplits(
            split.map { [wide.fingerprint: $0] } ?? [:]
        )
        connectAuthority(core, [authorityDisplay(1, "A"), wide])
        let areas = core.state.workspaces.placements(of: wide.id)
            .map(\.id)
        try #require(areas.count == 2)
        core.state.workspaces.ensureSpace(SpaceID(1))
        core.state.workspaces.assign(SpaceID(1), to: DisplayID(1))
        for (space, area) in [(3, 0), (4, 1)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        var pressed: [SpaceID?] = []
        core.openOrFocus.runningAppPID = { _ in Self.pid }
        core.openOrFocus.census = { _ in
            KiwiCore.AppWindowCensus(visible: 1, minimized: [])
        }
        core.openOrFocus.activate = { _ in }
        // The Space is active by the press, so the window arrives
        // there.
        core.windowActions.newWindow = { _, done in
            pressed.append(core.state.workspaces.activeSpace)
            done(true)
        }
        core.openNewWindow(.app(Self.notes), on: areas[1])
        #expect(pressed == [SpaceID(4)])
        // A ruled app goes to its rule's Space by the follow alone.
        core.state.workspaces.activate(SpaceID(1))
        core.state.appRules[Self.notes] = SpaceID(3)
        core.openNewWindow(.app(Self.notes), on: areas[1])
        #expect(pressed.last == SpaceID(1))
    }
}
