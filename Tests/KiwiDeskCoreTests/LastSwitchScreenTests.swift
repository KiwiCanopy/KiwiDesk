import Foundation
import Testing

@testable import KiwiDeskCore

/// The last switch through a screen's unplug and return, and through
/// a Desktop follow paid late (#3821 ruling 24). Replays the
/// held-Space desk: Spaces 1 and 2 on the built-in, 3 and 4 on the
/// DELL.
@Suite("Last switch through screen changes (#3821)", .serialized)
@MainActor
struct LastSwitchScreenTests {
    private let desk = HeldSpaceDesk()

    private func docked(visiting spaces: [String]) throws -> KiwiCore {
        let core = try desk.docked()
        for space in spaces {
            core.execute("focus_space", args: [.string(space)])
        }
        return core
    }

    private func before(_ core: KiwiCore) -> [SpaceID] {
        Array(core.spaceHistory.lastSwitch.before.values)
    }

    /// The unplug holds 3 under a new number and follows the focused
    /// window there, after the profile's own pass.
    @Test("an unplug's follow leaves the last switch")
    func unplugFollow() throws {
        let core = try docked(visiting: ["3", "1", "2"])
        try #require(before(core) == [SpaceID(1)])
        core.state.workspaces.activate(SpaceID(3))
        core.focusWindow(WindowID(10), refocusRetile: false, warp: false)
        core.handle(.displaysChanged([desk.builtIn]))
        let landed = try #require(
            core.state.workspaces.space(of: WindowID(10))
        )
        try #require(core.state.workspaces.activeSpace == landed)
        #expect(before(core) == [SpaceID(1)])
        #expect(core.execute(LineupDesk.verb).isSuccess)
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
    }

    @Test("a held Space goes home into the last switch")
    func replugReturns() throws {
        let core = try docked(visiting: ["4", "3"])
        try #require(before(core) == [SpaceID(4)])
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(before(core) != [SpaceID(4)], "never renumbered")
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        #expect(before(core) == [SpaceID(4)])
        #expect(core.execute(LineupDesk.verb).isSuccess)
        #expect(
            core.state.workspaces.activeSpace(on: desk.dell.id)
                == SpaceID(4)
        )
    }

    /// The settle follows no window here: the user switched since.
    @Test("a switch while the screens settle counts")
    func switchInsideTheSettle() async throws {
        let core = try docked(visiting: ["3", "1"])
        core.timings.monitorSettleDelay = .milliseconds(100)
        core.handle(.displaysChanged([desk.builtIn]))
        core.execute("focus_space", args: [.string("1")])
        core.execute("focus_space", args: [.string("2")])
        try #require(before(core) == [SpaceID(1)])
        await core.deferred.task(for: .monitorSettle)?.value
        #expect(before(core) == [SpaceID(1)])
    }

    @Test("a loaded profile leaves the last switch")
    func loadedProfile() throws {
        let core = try docked(visiting: ["1", "2"])
        let other = desk.profile(
            "other",
            screens: [desk.builtIn.fingerprint, desk.dell.fingerprint],
            spaces: [1, 2, 3, 4].map { SpaceID($0) },
            pins: [SpaceID(2): desk.dell.fingerprint]
        )
        try core.profiles.write(other)
        let shown = core.state.workspaces.shownByPlacement
        core.execute("load_profile", args: [.string("other")])
        try #require(core.profiles.currentName == "other")
        try #require(core.state.workspaces.shownByPlacement != shown)
        #expect(before(core) == [SpaceID(1)])
    }

    @Test("a follow onto another Desktop leaves the last switch")
    func desktopFollow() throws {
        let core = try docked(visiting: ["1", "2"])
        try #require(before(core) == [SpaceID(1)])
        core.state.workspaces.add(WindowID(11), to: SpaceID(1))
        core.followFocus.record(WindowID(11))
        core.payFollowedFocus(arrived: WindowID(11))
        try #require(core.state.workspaces.activeSpace == SpaceID(1))
        #expect(before(core) == [SpaceID(1)])
        #expect(core.spaceHistory.lastSwitch.focusBefore == SpaceID(1))
    }
}
