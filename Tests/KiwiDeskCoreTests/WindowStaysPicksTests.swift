import Foundation
import Testing

@testable import KiwiDeskCore

/// Which window `move_here` picks, and which count as elsewhere for
/// `gather`, among windows on other Desktops, full-screen Spaces and
/// here (#4233). Desktop 1 (id 10) is shown, Desktop 2 (id 11) is
/// not, and 98 is a full-screen Space.
@Suite("Picks beside windows on other Desktops (#4233)", .serialized)
@MainActor
struct WindowStaysPicksTests {
    private static let bundle = "app.test.notes"
    private let pid: pid_t = 900_234
    private let away = WindowID(7)

    private func makeCore() -> KiwiCore {
        let core = makeTestCore()
        core.desktopMemory.topology.pinnedSpaces =
            authorityTopology(mainCurrent: 10, secondaryCurrent: 20)
            + [authoritySpace(98, display: "UUID-A", isUser: false)]
        core.desktopMemory.topology.pinnedActiveSpace = 10
        pinTwoDisplays(core)
        core.openOrFocus.runningAppPID = { [pid] _ in pid }
        core.openOrFocus.activate = { _ in }
        core.eventLoop.shadows.focusedWindow = { _ in nil }
        for space: SpaceID in ["1", "2", "3"] {
            core.state.workspaces.ensureSpace(space)
        }
        core.state.workspaces.activate("1")
        return core
    }

    private func track(
        _ core: KiwiCore,
        _ id: UInt32,
        in space: SpaceID,
        with change: (inout ManagedWindow) -> Void = { _ in }
    ) {
        var window = ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "Notes",
            appBundleID: Self.bundle
        )
        change(&window)
        core.state.apply(.windowCreated(window))
        core.state.workspaces.add(WindowID(id), to: space)
        core.state.stampFocusRecency(WindowID(id))
    }

    private func file(
        _ core: KiwiCore,
        _ id: WindowID,
        on host: SkyLight.SpaceID,
        title: String = ""
    ) {
        core.state.awayWindows[id] = AwayWindow(
            id: id,
            pid: pid,
            appName: "Notes",
            appBundleID: Self.bundle,
            title: title,
            nativeSpace: host
        )
        core.desktopMemory.readWindowSpace = { _ in .hosted(host) }
    }

    private func minimize(_ core: KiwiCore, _ id: UInt32) {
        var effects = AppliedEffects()
        core.state.applyWindowDestroyed(
            WindowID(id),
            wasMinimized: true,
            effects: &effects
        )
    }

    private func pick(
        _ core: KiwiCore,
        _ text: String? = nil
    ) -> KiwiCore.MoveHerePick {
        core.moveHerePick(bundleID: Self.bundle, into: "1", text: text)
    }

    /// A slow app's window is tracked a beat past its Desktop.
    @Test("a tracked window off its Desktop never outranks one that moves")
    func movableOverTrackedAway() {
        let core = makeCore()
        track(core, 1, in: "2")
        track(core, 2, in: "3")
        core.windowIsOnShownDesktop = { $0 != WindowID(2) }
        #expect(pick(core) == .window(WindowID(1)))
    }

    @Test("a window minimized elsewhere never outranks one minimized here")
    func minimizedHereOverElsewhere() {
        let core = makeCore()
        track(core, 3, in: "2")
        track(core, 4, in: "2")
        minimize(core, 3)
        minimize(core, 4)
        core.windowIsOnShownDesktop = { $0 != WindowID(4) }
        #expect(pick(core) == .window(WindowID(3)))
    }

    @Test("a window minimized elsewhere counts as on another Desktop")
    func minimizedElsewhereCounts() {
        let core = makeCore()
        track(core, 1, in: "1")
        track(core, 4, in: "2")
        minimize(core, 4)
        core.windowIsOnShownDesktop = { $0 != WindowID(4) }
        #expect(pick(core) == .otherDesktop)
    }

    @Test("an away full-screen window is named, where the text matches")
    func awayFullScreen() {
        let core = makeCore()
        file(core, away, on: 98, title: "Inbox")
        #expect(pick(core) == .unmovable(away))
        #expect(pick(core, "inbox") == .unmovable(away))
        #expect(pick(core, "trash") == .noMatch(text: "trash"))
        file(core, WindowID(8), on: 11)
        #expect(pick(core) == .unmovable(away))
    }

    /// `gather` names a Desktop for these alone.
    @Test("full-screen and overlay windows do not count as elsewhere")
    func elsewhereLeavesOut() {
        let core = makeCore()
        core.windowIsOnShownDesktop = { _ in false }
        file(core, away, on: 98)
        track(core, 2, in: "2") { $0.isFullscreen = true }
        track(core, 3, in: "2") { $0.isTransientOverlay = true }
        #expect(core.windowsElsewhere(bundleID: Self.bundle).isEmpty)
        // The control: an ordinary one of each kind counts.
        file(core, away, on: 11)
        track(core, 4, in: "2")
        #expect(
            core.windowsElsewhere(bundleID: Self.bundle)
                == [away, WindowID(4)]
        )
    }

    /// Back on its Desktop, a slow app's window is filed for a beat.
    @Test("a filed window is refused though its Desktop is shown")
    func filedAnswersUntilTracked() {
        let core = makeCore()
        file(core, away, on: 11)
        core.windowIsOnShownDesktop = { _ in true }
        #expect(core.moveHereRefusal(.window(away)) == .otherDesktop(2))
    }

    @Test("a window minimized elsewhere names its Desktop before your slot")
    func desktopBeforeYourSlot() {
        let core = makeCore()
        track(core, 4, in: "2")
        minimize(core, 4)
        core.windowIsOnShownDesktop = { _ in false }
        core.desktopMemory.readWindowSpace = { _ in .hosted(11) }
        #expect(core.swapRefusal(.window(WindowID(4))) == .otherDesktop(2))
        // The control: here, the missing slot is the reason.
        core.windowIsOnShownDesktop = { _ in true }
        #expect(core.swapRefusal(.window(WindowID(4))) == .nothingHere)
    }

    /// Its other windows are in no list until it is shown again.
    @Test("a hidden app is unhidden though one window is away")
    func hiddenAppBesideAway() {
        let core = makeCore()
        var activated: [pid_t] = []
        core.openOrFocus.activate = { activated.append($0) }
        file(core, away, on: 11)
        core.eventLoop.appIsHidden = { _ in true }
        let response = core.execute(
            "move_here",
            args: [.string(Self.bundle)]
        )
        #expect(response.isSuccess)
        #expect(activated == [pid])
        #expect(core.jump.owedApp?.pid == pid)
    }
}
