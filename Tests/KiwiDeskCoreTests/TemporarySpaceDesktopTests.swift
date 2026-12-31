import Foundation
import Testing

@testable import KiwiDeskCore

/// A temporary T1 that a switch renames (#4530), against what each
/// Desktop remembers and the icon the Space carries.
@Suite("A renamed temporary Space across Desktops (#4530)", .serialized)
@MainActor
struct TemporarySpaceDesktopTests {
    private let desk = HeldSpaceDesk()
    private let first = DesktopKey.number(1)
    private let second = DesktopKey.number(2)
    private let third = DesktopKey.number(3)

    /// On `desk` with a temporary T1 behind 1 on the main screen,
    /// window 30 in it unless `empty`; "own" and "third" each have a
    /// T1 of their own.
    private func core(empty: Bool = false) throws -> KiwiCore {
        let core = try desk.docked()
        pinTwoDisplays(core)
        for name in ["own", "third"] {
            try core.profiles.write(
                desk.profile(
                    name,
                    screens: [
                        desk.builtIn.fingerprint, desk.dell.fingerprint,
                    ],
                    spaces: ["1", "T1", "mail"]
                )
            )
        }
        try #require(core.makeSpace(beside: "1") == "T1")
        guard !empty else { return core }
        core.state.windows.upsert(desk.window(30))
        core.state.workspaces.add(WindowID(30), to: "T1")
        return core
    }

    /// From Desktop 1, bound to `desk` and showing T1, to Desktop 2,
    /// bound to "own". No load, which would clear flips and sizes.
    private func switchToOwn(_ core: KiwiCore) throws {
        core.desktopBindings = [
            first: DesktopBinding(profile: "desk", desktop: 1),
            second: DesktopBinding(profile: "own", desktop: 2),
            third: DesktopBinding(profile: "third", desktop: 3),
        ]
        core.state.workspaces.activate("T1")
        core.lastDesktop = first
        core.desktopMemory.lastDesktopSpace = 10
        core.desktopMemory.lastDisplaySpaces = ["UUID-A": 10, "UUID-B": 20]
        core.desktopMemory.topology.pinnedSpaces =
            authorityTopology(mainCurrent: 11, secondaryCurrent: 20)
        core.handleDesktopChange()
        try #require(core.profiles.currentName == "own")
    }

    @Test("A Desktop bound to another profile keeps that profile's T1")
    func otherDesktopsKeepTheirT1() throws {
        let core = try core()
        core.desktopMemory.virtualSpaces[second] = "T1"
        core.desktopMemory.virtualSpaces[third] = "T1"
        core.desktopMemory.areaSpaces[second] = ["other": "T1"]
        try switchToOwn(core)
        #expect(core.state.workspaces.activeSpace == "T1")
        #expect(core.state.workspaces["T1"]?.windows == [])
        #expect(core.state.workspaces["T2"]?.windows == [WindowID(30)])
        // The Desktop left behind showed the Space that was renamed.
        #expect(core.desktopMemory.virtualSpaces[first] == "T2")
        #expect(core.desktopMemory.virtualSpaces[second] == "T1")
        #expect(core.desktopMemory.virtualSpaces[third] == "T1")
        #expect(core.desktopMemory.areaSpaces[second]?["other"] == "T1")
    }

    /// Empty, it is not renamed: "own"'s T1 takes its row over.
    @Test("An empty one leaves the namesake nothing")
    func emptyLeavesNothing() throws {
        let core = try core(empty: true)
        var sized = SessionRatios()
        sized.masterRatio = 0.7
        core.state.tilingToggles["T1"] = false
        core.desktopMemory.tilingToggles[30] = ["T1": false]
        core.desktopMemory.stackFlips[30] = ["T1": .left]
        core.desktopMemory.sessionRatios[30] = [
            .profile("desk"): ["T1": sized],
            .profile("own"): ["T1": sized],
        ]
        try switchToOwn(core)
        #expect(core.state.tilingToggles["T1"] == nil)
        #expect(core.desktopMemory.tilingToggles[30] == nil)
        #expect(core.desktopMemory.stackFlips[30] == nil)
        let sizes = core.desktopMemory.sessionRatios[30]
        #expect(sizes?[.profile("desk")]?["T1"] == nil)
        // Its own T1 comes back with the sizes it left with.
        #expect(sizes?[.profile("own")]?["T1"] == sized)
    }

    /// Pocketed out of a T1 that ends, it has no place to return to.
    @Test("A place in one that ends goes with it")
    func pocketPlaceEnds() throws {
        let core = try core()
        core.state.workspaces.activate("T1")
        core.state.workspaces.focus(WindowID(30), in: "T1")
        try #require(core.execute("pocket").isSuccess)
        try #require(core.state.pocket.first?.place?.space == "T1")
        core.execute("load_profile", args: [.string("own")])
        #expect(core.state.pocket.first?.window == WindowID(30))
        #expect(core.state.pocket.first?.place == nil)
    }

    @Test("Its icon goes with it")
    func iconFollows() throws {
        let core = try core()
        core.tiler.settings.spaceIcons["T1"] = "star"
        core.execute("load_profile", args: [.string("own")])
        #expect(core.state.heldSpaces["T2"]?.icon == "star")
    }
}
