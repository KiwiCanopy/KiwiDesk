import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// With "Displays have separate Spaces" off one Desktop covers every
/// screen, and a switch brings back the Space each of them showed
/// there (#4423). Driven through `handleDesktopChange`.
@Suite("Every screen's Space on a shared Desktop (#4423)", .serialized)
@MainActor
struct SharedDesktopSpacesTests {
    static let first = DesktopKey.identity(DesktopIdentity(raw: "SHARED-10"))
    static let second = DesktopKey.identity(DesktopIdentity(raw: "SHARED-11"))

    /// Spaces 1, 2 and 5 on display A, the main one; 3, 4 and 7 on
    /// B. Desktop 10 shows 5 and 4, with the focus on A.
    private func makeCore(
        _ displays: [Display] = [
            authorityDisplay(1, "A"), authorityDisplay(2, "B", x: 100),
        ]
    ) -> KiwiCore {
        let core = makeAuthorityCore()
        connectAuthority(core, displays)
        pinTwoDisplays(core)
        for (space, display) in [
            (1, 1), (2, 1), (5, 1), (3, 2), (4, 2), (7, 2),
        ] {
            place(core, space, on: UInt32(display))
        }
        core.state.workspaces.activate(SpaceID(5))
        core.state.workspaces.show(SpaceID(4), on: DisplayID(2))
        core.lastDesktop = Self.first
        core.desktopMemory.lastDesktopSpace = 10
        core.desktopMemory.lastDisplaySpaces = ["Main": 10]
        return core
    }

    private func place(_ core: KiwiCore, _ space: Int, on display: UInt32) {
        core.state.workspaces.ensureSpace(SpaceID(space))
        core.state.workspaces.assign(SpaceID(space), to: DisplayID(display))
    }

    private func shown(_ core: KiwiCore, _ display: UInt32) -> SpaceID? {
        core.state.workspaces.activeSpace(on: DisplayID(display))
    }

    /// Desktops 10 and 11, and the full-screen Space 12, under the one
    /// id that names no screen.
    private func pin(_ core: KiwiCore, current: UInt64) {
        core.desktopMemory.topology.pinnedActiveSpace = current
        core.desktopMemory.topology.pinnedSpaces = [10, 11, 12].map {
            authoritySpace(
                $0,
                display: "Main",
                current: $0 == current,
                isUser: $0 != 12,
                identity: $0 == 12
                    ? nil : DesktopIdentity(raw: "SHARED-\($0)")
            )
        }
    }

    private func arrive(_ core: KiwiCore, on desktop: UInt64) {
        pin(core, current: desktop)
        core.handleDesktopChange()
    }

    @Test("each Desktop brings back both screens", arguments: [5, 4])
    func roundTrip(focused: Int) {
        let core = makeCore()
        core.state.workspaces.activate(SpaceID(focused))
        arrive(core, on: 11)
        core.state.workspaces.activate(SpaceID(2))
        core.state.workspaces.activate(SpaceID(7))
        arrive(core, on: 10)
        #expect(shown(core, 1) == SpaceID(5))
        #expect(shown(core, 2) == SpaceID(4))
        #expect(core.state.workspaces.activeSpace == SpaceID(5))
        arrive(core, on: 11)
        #expect(shown(core, 1) == SpaceID(2))
        #expect(shown(core, 2) == SpaceID(7))
    }

    @Test("a Desktop never visited takes a free Space on each screen")
    func firstVisitTakesAFreeSpace() {
        let core = makeCore()
        arrive(core, on: 11)
        #expect(shown(core, 1) == SpaceID(1))
        #expect(shown(core, 2) == SpaceID(3))
    }

    /// After an update every known Desktop holds the main screen's
    /// Space alone, and its windows sit in what the other one shows.
    @Test("a visited Desktop with nothing filed leaves the screen alone")
    func visitedWithoutEntryKeeps() {
        let core = makeCore()
        core.desktopMemory.virtualSpaces[Self.second] = SpaceID(2)
        arrive(core, on: 11)
        #expect(shown(core, 1) == SpaceID(2))
        #expect(shown(core, 2) == SpaceID(4))
    }

    /// The other Desktop's second-screen Space is in use, though no
    /// split stores its slot.
    @Test("a first visit avoids what another Desktop shows on a screen")
    func firstVisitAvoidsFiled() {
        let core = makeCore()
        arrive(core, on: 11)
        core.state.workspaces.activate(SpaceID(7))
        let snapshot = core.desktopMemory.topology.desktopSnapshot()
        let taken = core.spacesShownElsewhere(
            excluding: Self.second,
            in: snapshot
        )
        #expect(taken.contains(SpaceID(4)))
        #expect(!taken.contains(SpaceID(3)))
    }

    /// Undocked, the other screen's Space is remembered still.
    @Test("a first visit avoids what an absent screen remembers")
    func firstVisitAvoidsAnAbsentScreen() {
        let core = makeAuthorityCore()
        connectAuthority(core, [authorityDisplay(1, "A")])
        pinTwoDisplays(core)
        for space in [4, 5, 6] { place(core, space, on: 1) }
        core.state.workspaces.activate(SpaceID(5))
        core.lastDesktop = Self.first
        core.desktopMemory.lastDesktopSpace = 10
        core.desktopMemory.lastDisplaySpaces = ["Main": 10]
        core.desktopMemory.areaSpaces[Self.first] = ["2/2": SpaceID(4)]
        arrive(core, on: 11)
        #expect(shown(core, 1) == SpaceID(6))
    }

    /// An unplug files the slots of a Desktop never left before.
    @Test("the main screen reads its slot where no cursor is filed")
    func mainReadsItsSlotWithoutACursor() {
        let core = makeCore()
        core.desktopMemory.areaSpaces[Self.second] = [
            "2/1": SpaceID(2), "2/2": SpaceID(7),
        ]
        arrive(core, on: 11)
        #expect(shown(core, 1) == SpaceID(2))
        #expect(shown(core, 2) == SpaceID(7))
    }

    /// Separate Spaces never refile a whole screen's slot, so one left
    /// by a former split would take its Space for good.
    @Test("a whole screen's slot is not in use with separate Spaces")
    func separateSpacesIgnoreABareSlot() {
        let core = makeCore()
        let snapshot = authoritySnapshot(core)
        core.desktopMemory.areaSpaces[.number(4)] = ["2/2": SpaceID(7)]
        let taken = core.spacesShownElsewhere(
            excluding: .number(3),
            in: snapshot
        )
        #expect(!taken.contains(SpaceID(7)))
    }

    @Test("a split second screen brings back each area")
    func splitSecondScreen() throws {
        let wide = Display(
            id: DisplayID(2),
            name: "B",
            frame: CGRect(x: 100, y: 0, width: 3440, height: 1440)
        )
        let core = makeCore([authorityDisplay(1, "A"), wide])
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
        for (space, area) in [(3, 0), (4, 0), (7, 1), (8, 1)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        let shown = {
            areas.map { core.state.workspaces.activeSpace(on: $0) }
        }
        core.state.workspaces.show(SpaceID(4), on: areas[0])
        core.state.workspaces.show(SpaceID(8), on: areas[1])
        arrive(core, on: 11)
        #expect(shown() == [SpaceID(3), SpaceID(7)])
        arrive(core, on: 10)
        #expect(shown() == [SpaceID(4), SpaceID(8)])
        #expect(core.state.workspaces.activeSpace == SpaceID(5))
    }

    /// Two screens of one model answer to one fingerprint, and each
    /// keeps its own Space.
    @Test("identical screens keep their own Spaces apart")
    func twins() {
        let core = makeCore([
            authorityDisplay(1, "A"), authorityDisplay(2, "T", x: 100),
            authorityDisplay(3, "T", x: 200),
        ])
        core.desktopMemory.readDisplayUUID = { "UUID-\($0.raw)" }
        core.desktopMemory.topology.pinnedMainUUID = "UUID-1"
        for space in [8, 9] { place(core, space, on: 3) }
        core.state.workspaces.show(SpaceID(9), on: DisplayID(3))
        arrive(core, on: 11)
        #expect(shown(core, 2) == SpaceID(3))
        #expect(shown(core, 3) == SpaceID(8))
        arrive(core, on: 10)
        #expect(shown(core, 2) == SpaceID(4))
        #expect(shown(core, 3) == SpaceID(9))
    }

    @Test("a full-screen Space in between changes no screen")
    func fullScreenBetween() {
        let core = makeCore()
        arrive(core, on: 12)
        #expect(shown(core, 2) == SpaceID(4))
        let filed = core.desktopMemory.areaSpaces[Self.first]
        #expect(filed?.count == 2)
        arrive(core, on: 10)
        #expect(shown(core, 1) == SpaceID(5))
        #expect(shown(core, 2) == SpaceID(4))
        #expect(core.desktopMemory.areaSpaces[Self.first] == filed)
    }

    /// The other screen became the main one, whose Space of that
    /// Desktop is filed under its slot, not the Desktop's cursor.
    @Test("each screen keeps its Space when the main screen changes")
    func mainScreenChanges() {
        let core = makeCore()
        arrive(core, on: 11)
        core.desktopMemory.topology.pinnedMainUUID = "UUID-B"
        arrive(core, on: 10)
        #expect(shown(core, 1) == SpaceID(5))
        #expect(shown(core, 2) == SpaceID(4))
        #expect(core.state.workspaces.activeSpace == SpaceID(4))
    }

    /// On the built-in screen alone, split in two: the switch files
    /// that setup's slots and leaves the two-screen ones.
    @Test("a switch with one screen keeps the two-screen memory")
    func undockedKeepsDocked() throws {
        let wide = Display(
            id: DisplayID(1),
            name: "A",
            frame: CGRect(x: 0, y: 0, width: 3440, height: 1440)
        )
        let core = makeAuthorityCore()
        connectAuthority(core, [wide])
        pinTwoDisplays(core)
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
        for (space, area) in [(1, 0), (2, 1)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        core.lastDesktop = Self.first
        core.desktopMemory.lastDesktopSpace = 10
        core.desktopMemory.lastDisplaySpaces = ["Main": 10]
        core.desktopMemory.areaSpaces[Self.first] = [
            "2/1": SpaceID(5), "2/2": SpaceID(4), "1/1#1": SpaceID(1),
        ]
        arrive(core, on: 11)
        #expect(
            core.desktopMemory.areaSpaces[Self.first] == [
                "2/1": SpaceID(5), "2/2": SpaceID(4),
                "1/1": SpaceID(1), "1/1#1": SpaceID(2),
            ]
        )
    }

    /// The arriving Desktop loads a profile without the Space B
    /// showed: its departure is what it showed before that load.
    @Test("a profile load cannot change what a screen left")
    func acrossAProfile() {
        let core = makeCore()
        for space in ["3", "4", "7"] {
            core.execute(
                "pin_space_to_display",
                args: [.string(space), .string("B")]
            )
        }
        core.execute("save_profile", args: [.string("Bound")])
        place(core, 6, on: 2)
        core.execute("save_profile", args: [.string("Loaded")])
        pin(core, current: 10)
        core.execute(
            "bind_profile_to_desktop",
            args: [.number(2), .string("Bound")]
        )
        core.state.workspaces.activate(SpaceID(5))
        core.state.workspaces.show(SpaceID(6), on: DisplayID(2))
        core.desktopMemory.virtualSpaces[Self.second] = SpaceID(2)
        core.desktopMemory.areaSpaces[Self.second] = ["2/2": SpaceID(4)]
        #expect(core.profiles.currentName == "Loaded")
        arrive(core, on: 11)
        #expect(core.profiles.currentName == "Bound")
        #expect(
            core.desktopMemory.areaSpaces[Self.first]?["2/2"] == SpaceID(6)
        )
        #expect(shown(core, 2) == SpaceID(4))
    }
}
