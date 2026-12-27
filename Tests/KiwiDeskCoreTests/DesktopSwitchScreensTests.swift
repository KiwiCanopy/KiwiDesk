import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Desktop switch files and moves the Space of the screen it
/// happened on, wherever the focus is and whatever the main screen
/// shows (#4348). Driven through `handleDesktopChange`, since the
/// defects sat in which arm ran and what it handed on.
@Suite("Desktop switches per screen (#4348)", .serialized)
@MainActor
struct DesktopSwitchScreensTests {
    private static let second = DisplayID(2)

    /// Spaces 1, 2 and 5 on display A, the main one; 3 and 4 on B.
    private func makeCore() -> KiwiCore {
        let core = makeAuthorityCore()
        connectAuthority(
            core,
            [
                authorityDisplay(1, "A"),
                authorityDisplay(2, "B", x: 100),
            ]
        )
        pinTwoDisplays(core)
        for (space, display) in [(1, 1), (2, 1), (5, 1), (3, 2), (4, 2)] {
            place(core, space, on: UInt32(display))
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(3), on: Self.second)
        return core
    }

    private func place(_ core: KiwiCore, _ space: Int, on display: UInt32) {
        core.state.workspaces.ensureSpace(SpaceID(space))
        core.state.workspaces.assign(SpaceID(space), to: DisplayID(display))
    }

    private func shown(_ core: KiwiCore, _ display: UInt32) -> SpaceID? {
        core.state.workspaces.activeSpace(on: DisplayID(display))
    }

    /// The reading the next switch is judged against.
    private func file(
        _ core: KiwiCore,
        last: DesktopKey?,
        main: UInt64,
        spaces: [String: UInt64]
    ) {
        core.lastDesktop = last
        core.desktopMemory.lastDesktopSpace = main
        core.desktopMemory.lastDisplaySpaces = spaces
    }

    private func arrive(_ core: KiwiCore, _ topology: [NativeSpace]) {
        core.desktopMemory.topology.pinnedSpaces = topology
        core.handleDesktopChange()
    }

    @Test("the main screen's Space returns with the focus elsewhere")
    func mainReturnsWithFocusElsewhere() {
        let core = makeCore()
        core.state.workspaces.activate(SpaceID(5))
        core.state.workspaces.activate(SpaceID(3))
        file(
            core,
            last: .number(1),
            main: 10,
            spaces: ["UUID-A": 10, "UUID-B": 20]
        )
        arrive(core, authorityTopology(mainCurrent: 11, secondaryCurrent: 20))
        #expect(core.desktopMemory.virtualSpaces[.number(1)] == SpaceID(5))
        // The focus on B again, so the return departs the same way.
        core.state.workspaces.activate(SpaceID(3))
        arrive(core, authorityTopology(mainCurrent: 10, secondaryCurrent: 20))
        #expect(shown(core, 1) == SpaceID(5))
        #expect(shown(core, 2) == SpaceID(3))
    }

    /// "Displays have separate Spaces" off: every Desktop sits under
    /// one id that names no screen.
    private func shared(
        _ core: KiwiCore,
        current: UInt64
    ) -> [NativeSpace] {
        core.desktopMemory.topology.pinnedActiveSpace = current
        return [10, 11].map {
            authoritySpace(
                $0,
                display: "Main",
                current: $0 == current,
                identity: DesktopIdentity(raw: "SHARED-\($0)")
            )
        }
    }

    private static let sharedFirst = DesktopKey.identity(
        DesktopIdentity(raw: "SHARED-10")
    )

    @Test("the same with every Desktop shared between the screens")
    func sharedDesktopReturnsWithFocusElsewhere() {
        let core = makeCore()
        core.state.workspaces.activate(SpaceID(5))
        core.state.workspaces.activate(SpaceID(3))
        file(core, last: Self.sharedFirst, main: 10, spaces: ["Main": 10])
        arrive(core, shared(core, current: 11))
        #expect(
            core.desktopMemory.virtualSpaces[Self.sharedFirst] == SpaceID(5)
        )
        core.state.workspaces.activate(SpaceID(3))
        arrive(core, shared(core, current: 10))
        #expect(shown(core, 1) == SpaceID(5))
    }

    /// Main's current Space is a full-screen app's.
    private func covered(secondary: UInt64) -> [NativeSpace] {
        authorityTopology(mainCurrent: 12, secondaryCurrent: secondary)
            + [
                authoritySpace(
                    12,
                    display: "UUID-A",
                    current: true,
                    isUser: false
                )
            ]
    }

    @Test("the second screen moves while the main one is in full screen")
    func secondMovesBesideFullScreen() {
        let core = makeCore()
        core.desktopMemory.virtualSpaces[.number(4)] = SpaceID(4)
        file(
            core,
            last: nil,
            main: 12,
            spaces: ["UUID-A": 12, "UUID-B": 20]
        )
        core.execute("save_profile", args: [.string("Bound")])
        core.execute("save_profile", args: [.string("Loaded")])
        core.desktopMemory.topology.pinnedSpaces = covered(secondary: 20)
        core.execute(
            "bind_profile_to_desktop",
            args: [.number(4), .string("Bound")]
        )
        arrive(core, covered(secondary: 21))
        #expect(shown(core, 2) == SpaceID(4))
        #expect(core.desktopMemory.virtualSpaces[.number(3)] == SpaceID(3))
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
        #expect(core.profiles.currentName == "Loaded")
    }

    @Test("moving the focused second screen beside full screen is announced")
    func movedActiveSpaceIsAnnounced() {
        let core = makeCore()
        core.state.workspaces.activate(SpaceID(3))
        core.desktopMemory.virtualSpaces[.number(4)] = SpaceID(4)
        file(
            core,
            last: nil,
            main: 12,
            spaces: ["UUID-A": 12, "UUID-B": 20]
        )
        let sent = core.spaceHistory.spaceChangesSent
        arrive(core, covered(secondary: 21))
        #expect(core.state.workspaces.activeSpace == SpaceID(4))
        #expect(core.spaceHistory.spaceChangesSent == sent + 1)
        // Nothing moved, so nothing is announced.
        arrive(core, covered(secondary: 21))
        #expect(core.spaceHistory.spaceChangesSent == sent + 1)
    }

    @Test(
        "a second screen moved beside full screen is laid out at once",
        .enabled(if: NSScreen.main != nil)
    )
    func movedScreenIsRetiled() {
        let core = makeCore()
        core.desktopMemory.virtualSpaces[.number(4)] = SpaceID(4)
        file(
            core,
            last: nil,
            main: 12,
            spaces: ["UUID-A": 12, "UUID-B": 20]
        )
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        let passes = { () -> Int in
            let counts = meter.snapshot(reset: false).counts
            return counts.retiles + counts.passesHeld
        }
        arrive(core, covered(secondary: 21))
        #expect(shown(core, 2) == SpaceID(4))
        let moved = passes()
        #expect(moved > 0)
        // The control: a repeated notification lays out nothing.
        arrive(core, covered(secondary: 21))
        #expect(passes() == moved)
    }

    /// Both screens switch in one reading, and the main one's
    /// arriving Desktop loads a profile without the Space B showed:
    /// B's departure is what it showed before that load.
    @Test("a profile load cannot change what the second screen left")
    func bothScreensSwitchAcrossAProfile() {
        let core = makeCore()
        // An unpinned Space follows main through the load (#3805).
        for space in ["3", "4"] {
            core.execute(
                "pin_space_to_display",
                args: [.string(space), .string("B")]
            )
        }
        core.state.workspaces.activate(SpaceID(1))
        core.execute("save_profile", args: [.string("Bound")])
        place(core, 6, on: 2)
        core.execute("save_profile", args: [.string("Loaded")])
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        core.execute(
            "bind_profile_to_desktop",
            args: [.number(2), .string("Bound")]
        )
        core.state.workspaces.show(SpaceID(6), on: Self.second)
        core.desktopMemory.virtualSpaces[.number(4)] = SpaceID(4)
        file(
            core,
            last: .number(1),
            main: 10,
            spaces: ["UUID-A": 10, "UUID-B": 20]
        )
        #expect(core.profiles.currentName == "Loaded")
        arrive(core, authorityTopology(mainCurrent: 11, secondaryCurrent: 21))
        #expect(core.profiles.currentName == "Bound")
        #expect(core.desktopMemory.virtualSpaces[.number(3)] == SpaceID(6))
        #expect(shown(core, 2) == SpaceID(4))
        // Main still ends active, on a Space of its own.
        #expect(core.state.workspaces.activeSpace == SpaceID(2))
    }

    /// No SkyLight: the main departure alone files, as before.
    @Test("without a Desktop reading no screen moves")
    func noReadingMovesNothing() {
        let core = makeCore()
        core.desktopMemory.virtualSpaces[.number(4)] = SpaceID(4)
        let before = core.desktopMemory.virtualSpaces
        file(
            core,
            last: .number(1),
            main: 10,
            spaces: ["UUID-A": 10, "UUID-B": 20]
        )
        arrive(core, [])
        #expect(shown(core, 1) == SpaceID(1))
        #expect(shown(core, 2) == SpaceID(3))
        #expect(
            core.desktopMemory.virtualSpaces
                == before.merging([.number(1): SpaceID(1)]) { $1 }
        )
    }

    /// A sticky window focused in its own Space on the second screen
    /// is not the main screen's to give the focus back to.
    @Test("a shared departure owes the other screen's sticky nothing")
    func sharedDepartureOwesNoVisitor() {
        for home in [SpaceID(3), SpaceID(2)] {
            let core = makeCore()
            let sticky = WindowID(1)
            core.state.apply(
                .windowCreated(
                    ManagedWindow(id: sticky, pid: 1, appName: "App")
                )
            )
            core.state.setSticky(sticky, .global)
            core.state.workspaces.activate(SpaceID(3))
            core.desktopMemory.lastHonoredOn[10] = sticky
            core.desktopMemory.honoredFocus[home] = [10: sticky]
            file(core, last: Self.sharedFirst, main: 10, spaces: ["Main": 10])
            arrive(core, shared(core, current: 11))
            // The control: a home that holds no focus is a visit.
            #expect(
                core.desktopMemory.stickyLeft[10]
                    == (home == SpaceID(3) ? nil : sticky)
            )
        }
    }

    /// A shared Desktop left on a split main screen: the right area
    /// holds 5, 6 and 7 and shows 7, the focus is on the left.
    @Test("a split main screen's other areas return with a shared Desktop")
    func sharedDesktopReturnsEveryArea() throws {
        let core = makeAuthorityCore()
        let wide = Display(
            id: Self.second,
            name: "B",
            frame: CGRect(x: 100, y: 0, width: 3440, height: 1440)
        )
        connectAuthority(core, [authorityDisplay(1, "A"), wide])
        pinTwoDisplays(core)
        core.desktopMemory.topology.pinnedMainUUID = "UUID-B"
        let split = try #require(
            ScreenSplit.whole(width: 3440, height: 1440)
                .splitting(0, .sideBySide)
        )
        core.tiler.settings.displayAreas.store(
            split,
            on: wide.fingerprint,
            order: core.liveScreenOrder
        )
        let areas = core.state.workspaces.placements(of: wide.id).map(\.id)
        try #require(areas.count == 2)
        place(core, 1, on: 1)
        for (space, area) in [(6, 0), (3, 0), (4, 1), (5, 1), (7, 1)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.show(SpaceID(7), on: areas[1])
        core.state.workspaces.activate(SpaceID(3))
        file(core, last: Self.sharedFirst, main: 10, spaces: ["Main": 10])
        arrive(core, shared(core, current: 11))
        arrive(core, shared(core, current: 10))
        #expect(core.state.workspaces.activeSpace(on: areas[1]) == SpaceID(7))
        #expect(core.state.workspaces.activeSpace(on: areas[0]) == SpaceID(3))
    }

    @Test("a shared full-screen Desktop answers for the main screen")
    func sharedFullScreenVerdict() {
        let core = makeCore()
        core.desktopMemory.topology.pinnedActiveSpace = 12
        core.desktopMemory.topology.pinnedSpaces = [
            authoritySpace(12, display: "Main", current: true, isUser: false)
        ]
        let snapshot = core.desktopMemory.topology.desktopSnapshot()
        #expect(!snapshot.currentSpaceIsUser(on: "UUID-A"))
    }
}
