import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The report the desktop's app makes once KiwiDesk handed it the key
/// is KiwiDesk's own doing (#3861): no follow, no last focus, no
/// event. A click, a late report and a hand-over that stood down are
/// honored.
@Suite("The desktop yield's echo (#3861)", .serialized)
@MainActor
struct DesktopYieldEchoTests {
    static let app: pid_t = 900_001
    static let finder: pid_t = 900_002
    static let tile = WindowID(1)
    static let finderWindow = WindowID(3)

    final class Box {
        var now = Date(timeIntervalSinceReferenceDate: 1000)
        var yields = 0
        var focusChanges = 0
    }

    /// Space 1 holds the focused tile, 2 and 4 are empty, 3 holds the
    /// desktop app's window: in the other area where `split`, hidden
    /// on the same screen where not.
    func makeCore(
        split: Bool = false,
        standsDown: Bool = false
    ) throws -> (KiwiCore, Box) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-yield-\(UUID().uuidString)")
        )
        let box = Box()
        let size = CGSize(width: 3440, height: 1440)
        let display = Display(
            id: DisplayID(7),
            name: "Wide",
            frame: CGRect(origin: .zero, size: size)
        )
        if split {
            let halves = try #require(
                ScreenSplit.whole(width: 3440, height: 1440)
                    .splitting(0, .sideBySide)
            )
            core.state.workspaces.setAreaSplits([display.fingerprint: halves])
        }
        core.state.workspaces.upsertDisplay(display)
        let areas = core.state.workspaces.placements(of: display.id).map(\.id)
        try #require(areas.count == (split ? 2 : 1))
        for (space, area) in [(1, 0), (2, 0), (3, 1), (4, 1)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(
                SpaceID(space),
                to: areas[split ? area : 0]
            )
        }
        core.state.workspaces.activate(SpaceID(1))
        if split { core.state.workspaces.show(SpaceID(3), on: areas[1]) }
        add(3, pid: Self.finder, to: 3, in: core)
        add(1, pid: Self.app, to: 1, in: core)
        core.state.workspaces.focus(Self.finderWindow, in: SpaceID(3))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.wallClock = { box.now }
        core.frontmostPIDProvider = { Self.app }
        core.desktopYield.focus = {
            box.yields += 1
            return standsDown ? nil : Self.finder
        }
        core.bus.addSink { event, _ in
            if event == .focusChange { box.focusChanges += 1 }
        }
        return (core, box)
    }

    private func add(
        _ id: UInt32,
        pid: pid_t,
        to space: Int,
        in core: KiwiCore
    ) {
        core.state.windows.upsert(
            ManagedWindow(
                id: WindowID(id),
                pid: pid,
                appName: "App\(pid)",
                frame: CGRect(x: 100, y: 100, width: 400, height: 300)
            )
        )
        core.state.workspaces.add(WindowID(id), to: SpaceID(space))
    }

    /// An observer for the tile's app, which the #292 preflight asks.
    private func passPreflight(_ core: KiwiCore) throws {
        core.eventLoop.observers[Self.app] = try #require(
            AXApplicationObserver(pid: getpid())
        )
    }

    func report(_ id: WindowID, in core: KiwiCore, _ box: Box) {
        box.focusChanges = 0
        core.handle(.windowFocused(id))
    }

    func expectDropped(
        _ core: KiwiCore,
        _ box: Box,
        active: Int = 2,
        last: WindowID = tile,
        _ location: SourceLocation = #_sourceLocation
    ) {
        #expect(
            core.state.workspaces.activeSpace == SpaceID(active),
            sourceLocation: location
        )
        #expect(
            core.state.workspaces.lastFocused == last,
            sourceLocation: location
        )
        #expect(
            core.deferred.task(for: .focusFollow) == nil,
            sourceLocation: location
        )
        #expect(box.focusChanges == 0, sourceLocation: location)
    }

    func expectHonored(
        _ core: KiwiCore,
        _ box: Box,
        _ location: SourceLocation = #_sourceLocation
    ) {
        #expect(
            core.state.workspaces.lastFocused == Self.finderWindow,
            sourceLocation: location
        )
        #expect(
            core.deferred.task(for: .focusFollow) != nil,
            sourceLocation: location
        )
        #expect(box.focusChanges == 1, sourceLocation: location)
    }

    /// The issue's own row: both areas switch, the focused one onto an
    /// empty Space, the other hiding the window that reports.
    @Test("A row of areas stays as switched")
    func rowOfAreasStays() throws {
        let (core, box) = try makeCore(split: true)
        core.execute("focus_spaces", args: [.string("2"), .string("4")])
        try #require(box.yields == 1)
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box)
        #expect(core.state.workspaces.visibleSpaces == [2, 4])
    }

    @Test("A window in the area beside it takes no focus")
    func shownAreaStays() throws {
        let (core, box) = try makeCore(split: true)
        core.execute("focus_space", args: [.string("2")])
        try #require(box.yields == 1)
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box)
    }

    @Test("An unsplit screen's empty Space stays")
    func unsplitStays() throws {
        let (core, box) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        try #require(box.yields == 1)
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box)
    }

    /// A lazy app reports twice, so the first drop ends nothing.
    @Test("The duplicate report is dropped too")
    func duplicateIsDropped() throws {
        let (core, box) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        report(Self.finderWindow, in: core, box)
        box.now += 0.4
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box)
    }

    @Test("A report behind the next switch takes nothing")
    func behindTheNextSwitch() throws {
        let (core, box) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        core.execute("focus_space", args: [.string("1")])
        box.now += 0.3
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box, active: 1)
        #expect(core.focusedWindowID == Self.tile)
    }

    @Test("A move that empties the Space owes the same drop")
    func moveDoor() throws {
        let (core, box) = try makeCore()
        try passPreflight(core)
        core.execute("move_to_space", args: [.string("4")])
        try #require(box.yields == 1)
        report(Self.finderWindow, in: core, box)
        expectDropped(core, box, active: 1)
    }

    @Test("Pocketing the last window owes the same drop")
    func pocketDoor() async throws {
        let (core, box) = try makeCore()
        try passPreflight(core)
        core.execute("toggle_pocket_window")
        core.execute("pocket")
        for _ in 0..<400 where box.yields == 0 {
            try await Task.sleep(for: .milliseconds(5))
        }
        try #require(box.yields == 1)
        let last = core.state.workspaces.lastFocused
        report(Self.finderWindow, in: core, box)
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
        #expect(core.state.workspaces.lastFocused == last)
        #expect(core.deferred.task(for: .focusFollow) == nil)
        #expect(box.focusChanges == 0)
    }

    @Test("A click on the window is honored")
    func clickIsHonored() throws {
        let (core, box) = try makeCore(split: true)
        core.execute("focus_space", args: [.string("2")])
        core.lastLeftClick = (box.now, .zero, Self.finderWindow)
        report(Self.finderWindow, in: core, box)
        expectHonored(core, box)
    }

    @Test(
        "A late report is the user's",
        arguments: [(0.9, false), (1.1, true)]
    )
    func lateReport(after delay: TimeInterval, honored: Bool) throws {
        let (core, box) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        box.now += delay
        report(Self.finderWindow, in: core, box)
        if honored {
            expectHonored(core, box)
        } else {
            expectDropped(core, box)
        }
    }

    @Test("A hand-over that stood down owes nothing")
    func stoodDownOwesNothing() throws {
        let (core, box) = try makeCore(standsDown: true)
        core.execute("focus_space", args: [.string("2")])
        try #require(box.yields == 1)
        report(Self.finderWindow, in: core, box)
        expectHonored(core, box)
    }

    @Test("A focus KiwiDesk gave the window since is honored")
    func ownFocusIsHonored() throws {
        let (core, box) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        box.now += 0.1
        core.stampSelfRaise(Self.finderWindow, now: box.now)
        report(Self.finderWindow, in: core, box)
        #expect(core.state.workspaces.lastFocused == Self.finderWindow)
        #expect(box.focusChanges == 1)
    }

    @Test("The desktop app's window on the Space in front is honored")
    func windowHereIsHonored() throws {
        let (core, box) = try makeCore()
        core.execute("focus_space", args: [.string("2")])
        add(5, pid: Self.finder, to: 2, in: core)
        report(WindowID(5), in: core, box)
        #expect(core.focusedWindowID == WindowID(5))
        #expect(box.focusChanges == 1)
    }

    @Test("Another app's report is honored")
    func otherAppIsHonored() throws {
        let (core, box) = try makeCore()
        add(6, pid: 900_003, to: 4, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.execute("focus_space", args: [.string("2")])
        report(WindowID(6), in: core, box)
        #expect(core.state.workspaces.lastFocused == WindowID(6))
        #expect(core.deferred.task(for: .focusFollow) != nil)
    }
}
