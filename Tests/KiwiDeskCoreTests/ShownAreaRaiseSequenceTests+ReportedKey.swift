import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A focus KiwiDesk puts back reads what macOS reported first
/// (#3857): a ⌘Tab onto the other area's window, its follow still
/// pending, survives an app reacting behind it. Each case runs with
/// and without the ⌘Tab, the second the shipped behaviour.
extension ShownAreaRaiseSequenceTests {
    /// The other area's window the ⌘Tab reaches, of an app of its own.
    static let picked = WindowID(13)
    static let background = "com.test.background"

    /// The fixture plus the window the ⌘Tab reaches, and, where
    /// `tabbed`, that report honored with its follow held.
    func makeTabbed(_ tabbed: Bool) throws -> KiwiCore {
        let (core, _) = try makeCore(stacking: [3, 13, 1])
        add(13, pid: 900_013, to: 3, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        guard tabbed else { return core }
        core.handle(.windowFocused(Self.picked))
        core.deferred.cancel(.focusFollow)
        try #require(core.newerKey == Self.picked)
        try #require(core.focusedWindowID == Self.tile)
        return core
    }

    @Test(
        "A placement bounce re-asserts the window macOS reported",
        arguments: [false, true]
    )
    func bounceKeepsTheReport(tabbed: Bool) throws {
        let core = try makeTabbed(tabbed)
        core.state.workspaces.withSpace(SpaceID(1)) {
            $0.mode = .scrolling
        }
        add(11, pid: 900_011, to: 1, in: core)
        core.tiler.placements.stamp(
            WindowID(11),
            target: CGRect(x: 600, y: 100, width: 400, height: 300)
        )
        core.handle(.windowFocused(WindowID(11)))
        #expect(core.focusedWindowID == Self.tile)
        let key = tabbed ? Self.picked : Self.tile
        #expect(core.state.workspaces.lastFocused == key)
        #expect(core.newerKey == (tabbed ? Self.picked : nil))
    }

    @Test(
        "A distrusted sibling re-asserts the window macOS reported",
        arguments: [false, true]
    )
    func siblingKeepsTheReport(tabbed: Bool) throws {
        let core = try makeTabbed(false)
        add(12, to: 2, in: core)
        core.stampSelfRaise(Self.tile, now: core.wallClock())
        if tabbed {
            core.handle(.windowFocused(Self.picked))
            core.deferred.cancel(.focusFollow)
            try #require(core.newerKey == Self.picked)
        }
        let spaceFocus = core.state.workspaces[SpaceID(2)]?.focused
        core.handle(.windowFocused(WindowID(12)))
        #expect(core.focusedWindowID == Self.tile)
        let key = tabbed ? Self.picked : Self.tile
        #expect(core.state.workspaces.lastFocused == key)
        if tabbed {
            #expect(core.state.workspaces[SpaceID(2)]?.focused == spaceFocus)
        }
    }

    /// The window of an app `open_in_background` opened, left area.
    func addBackground(_ core: KiwiCore) {
        core.state.windows.upsert(
            ManagedWindow(
                id: WindowID(14),
                pid: 900_014,
                appName: "Background",
                appBundleID: Self.background,
                frame: CGRect(x: 100, y: 100, width: 400, height: 300)
            )
        )
        core.state.workspaces.add(WindowID(14), to: SpaceID(1))
        core.launchFollow.holds.note(Self.background, at: core.wallClock())
    }

    func capture(_ core: KiwiCore) -> () -> [String] {
        final class Box { var lines: [String] = [] }
        let box = Box()
        core.onLog = { box.lines.append($0) }
        return { box.lines }
    }

    func handedBack(to id: WindowID) -> String {
        "open_in_background: \(Self.background) took the focus — "
            + "handed back to w\(id.raw)"
    }

    @Test(
        "A background report is handed back to the reported window",
        arguments: [false, true]
    )
    func backgroundReportKeepsTheReport(tabbed: Bool) throws {
        let core = try makeTabbed(tabbed)
        addBackground(core)
        let log = capture(core)
        core.handle(.windowFocused(WindowID(14)))
        let target = tabbed ? Self.picked : Self.tile
        #expect(log().contains(handedBack(to: target)))
    }

    @Test(
        "A background activation goes back to the reported window",
        arguments: [false, true]
    )
    func backgroundActivationKeepsTheReport(tabbed: Bool) throws {
        let core = try makeTabbed(tabbed)
        addBackground(core)
        let log = capture(core)
        core.noteAppActivation(
            AppActivation(
                pid: 900_014,
                bundleID: Self.background,
                launchedAt: nil
            ),
            now: core.wallClock()
        )
        let target = tabbed ? Self.picked : Self.tile
        #expect(log().contains(handedBack(to: target)))
    }

    /// A click on the reported window is no pick of the held app, so
    /// the hand-back still runs.
    @Test(
        "A click on the reported window still hands back",
        arguments: [false, true]
    )
    func clickOnTheReportHandsBack(tabbed: Bool) throws {
        let core = try makeTabbed(tabbed)
        addBackground(core)
        let log = capture(core)
        let target = tabbed ? Self.picked : Self.tile
        core.lastLeftClick = (core.wallClock(), .zero, target)
        core.noteAppActivation(
            AppActivation(
                pid: 900_014,
                bundleID: Self.background,
                launchedAt: nil
            ),
            now: core.wallClock()
        )
        #expect(log().contains(handedBack(to: target)))
    }

    /// The ⌘Tab back to the app the switch left reports its window,
    /// whose app is the one in front at the hand-off as well.
    @Test(
        "An empty switch keeps a window reported during its raises",
        arguments: [false, true]
    )
    func emptySwitchKeepsTheReport(reported: Bool) async throws {
        let (core, _) = try makeCore(stacking: [3, 30, 1])
        var yields = 0
        core.desktopYield.focus = {
            yields += 1
            return nil
        }
        core.execute("focus_space", args: [.string("2")])
        if reported {
            core.handle(.windowFocused(Self.tile))
            core.deferred.cancel(.focusFollow)
            try #require(core.newerKey == Self.tile)
        }
        try await settle(core)
        #expect(yields == (reported ? 0 : 1))
    }
}

/// The ⌘Tab back can land after the hand-off was paid, while the
/// desktop's hand-over is still under way (#3857).
extension ShownAreaRaiseSequenceTests {
    @Test(
        "A report during the desktop hand-over stands it down",
        arguments: [false, true]
    )
    func handOverYieldsToTheReport(reported: Bool) throws {
        let (core, _) = try makeCore(stacking: [3, 30, 1])
        core.desktopYield.focus = { nil }
        core.execute("focus_space", args: [.string("2")])
        let anchor = core.focusedWindowID
        let record = core.newerRecord
        try #require(record == nil)
        if reported {
            core.handle(.windowFocused(Self.tile))
            core.deferred.cancel(.focusFollow)
            try #require(core.newerKey == Self.tile)
        }
        let stands = core.desktopYieldStands(anchor: anchor, record: record)
        #expect(stands == !reported)
    }
}

/// The live hooks, run through the hand-over itself, with the ⌘Tab
/// back reported in the gap after Finder's window let go (#3857).
extension ShownAreaRaiseSequenceTests {
    @Test(
        "The live hand-over stops at a report in its gap",
        arguments: [false, true]
    )
    func liveHandOverStopsAtTheReport(reported: Bool) async throws {
        let (core, _) = try makeCore(stacking: [3, 30, 1])
        core.desktopYield.focus = { nil }
        core.execute("focus_space", args: [.string("2")])
        let finder: pid_t = 900_102
        var steps: [String] = []
        var key = DesktopKeyHandOver.Key.window(7)
        let machine = DesktopKeyHandOver.Machine(
            key: { _ in key },
            release: { steps.append("release \($0)") },
            take: { steps.append($0.map { "back \($0)" } ?? "take") },
            bringForward: {
                steps.append("front")
                key = .desktop
            },
            activate: { true },
            front: { 900_101 },
            sleep: { _ in
                guard reported, steps == ["release 7"] else { return }
                core.handle(.windowFocused(Self.tile))
                core.deferred.cancel(.focusFollow)
            }
        )
        let handOver = DesktopKeyHandOver()
        handOver.run(
            app: finder,
            machine: machine,
            hooks: core.desktopHandOverHooks(app: finder)
        )
        await handOver.task?.value
        #expect(steps.contains("front") == !reported)
    }
}

/// The two edges of the newer key's reach (#3857).
extension ShownAreaRaiseSequenceTests {
    /// A record a counted key write outdated is no report, so a
    /// hand-over begun on it still stands.
    @Test("A record gone stale keeps the hand-over standing")
    func staleKeyKeepsTheHandOver() throws {
        let core = try makeTabbed(true)
        let anchor = core.focusedWindowID
        let record = core.newerRecord
        core.state.workspaces.activate(SpaceID(1))
        try #require(core.newerKey == nil)
        try #require(core.focusedWindowID == anchor)
        #expect(core.desktopYieldStands(anchor: anchor, record: record))
    }

    /// A re-pick of the stale record's own window is a new report,
    /// so it stands the hand-over down.
    @Test(
        "A re-pick after a stale record stands the hand-over down",
        arguments: [false, true]
    )
    func rePickStandsTheHandOverDown(rePicked: Bool) throws {
        let core = try makeTabbed(true)
        let anchor = core.focusedWindowID
        let record = core.newerRecord
        core.state.workspaces.activate(SpaceID(1))
        try #require(core.newerKey == nil)
        if rePicked {
            core.handle(.windowFocused(Self.picked))
            core.deferred.cancel(.focusFollow)
            try #require(core.newerKey == Self.picked)
        }
        try #require(core.focusedWindowID == anchor)
        let stands = core.desktopYieldStands(anchor: anchor, record: record)
        #expect(stands == !rePicked)
    }

    /// A newer key off every shown Desktop is never re-asserted, so
    /// the anchor stands in for it.
    @Test(
        "A newer key whose raise switches Desktops yields the anchor",
        arguments: [false, true]
    )
    func crossingKeyYieldsTheAnchor(offScreen: Bool) throws {
        let core = try makeTabbed(true)
        core.windowIsOnScreen = { $0 == Self.picked ? !offScreen : true }
        #expect(
            core.restoreTarget(Self.tile, undoing: WindowID(11))
                == (offScreen ? Self.tile : Self.picked)
        )
        // The activation door names no report it undoes.
        #expect(
            core.restoreTarget(Self.tile)
                == (offScreen ? Self.tile : Self.picked)
        )
    }
}
