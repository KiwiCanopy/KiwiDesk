import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Space in a split screen's second area is on a connected screen
/// (#4337): its pin is an area key, which the hold compares by the
/// screen it names. One screen in two areas; profiles `a` and `b`
/// both split it alike, declare 1 and 2 and pin 2 to area 1.
@Suite("Held Space in a split screen's area (#4337)", .serialized)
@MainActor
struct HeldSpaceAreaTests {
    private let desk = HeldSpaceDesk()
    private let wide = Display(
        id: DisplayID(900_337),
        name: "Wide",
        frame: CGRect(x: 0, y: 0, width: 3440, height: 1440)
    )
    private let declared = SpaceID(2)
    private let temporary = SpaceID(9)
    private var area: String {
        ScreenAreaKey(fingerprint: wide.fingerprint, areaID: 1).description
    }

    private func profile(_ name: String) throws -> Profile {
        var profile = desk.profile(
            name,
            screens: [wide.fingerprint],
            spaces: [SpaceID(1), declared],
            pins: [declared: area]
        )
        let split = try #require(
            ScreenSplit.whole(width: 3440, height: 1440)
                .splitting(0, .sideBySide)
        )
        profile.settings.displayAreas["1/1"] = ScreenShares(
            split,
            width: 3440,
            height: 1440
        )
        return profile
    }

    /// `a` live on the split screen, both areas in place.
    private func split() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-4337-\(UUID().uuidString)")
        )
        try core.profiles.write(try profile("a"))
        try core.profiles.write(try profile("b"))
        core.handle(.displaysChanged([wide]))
        core.execute("load_profile", args: [.string("a")])
        try #require(core.profiles.currentName == "a")
        try #require(core.state.workspaces.placements(of: wide.id).count == 2)
        try #require(core.spacePins[declared] == area)
        try #require(shownArea(core, declared) == area)
        return core
    }

    private func shownArea(_ core: KiwiCore, _ space: SpaceID) -> String? {
        core.state.workspaces.placement(of: space)
            .flatMap { core.state.workspaces[placement: $0]?.key.description }
    }

    private func add(_ id: Int, to space: SpaceID, _ core: KiwiCore) {
        core.state.windows.upsert(desk.window(id))
        core.state.workspaces.add(WindowID(UInt32(id)), to: space)
    }

    /// Temporary 9 with window 90, laid out in the second area.
    private func addTemporary(_ core: KiwiCore, pinned: Bool) throws {
        core.state.workspaces.ensureSpace(temporary)
        if pinned { core.spacePins[temporary] = area }
        let placement = try #require(
            core.state.workspaces.placement(
                keyed: ScreenAreaKey(parsing: area),
                on: wide.id
            )
        )
        core.state.workspaces.assign(temporary, to: placement)
        add(90, to: temporary, core)
        try #require(core.isTemporary(temporary))
    }

    @Test("a report of the same screen holds nothing")
    func sameScreenHoldsNothing() throws {
        let core = try split()
        try addTemporary(core, pinned: true)
        core.handle(.displaysChanged([wide]))
        #expect(core.state.heldSpaces.isEmpty)
        #expect(core.isTemporary(temporary))
    }

    @Test("a temporary Space comes back to its area")
    func temporaryComesBack() throws {
        let core = try split()
        try addTemporary(core, pinned: true)
        core.execute("load_profile", args: [.string("b")])
        try #require(core.state.heldSpaces[temporary]?.screen == area)
        core.execute("load_profile", args: [.string("a")])
        #expect(core.state.heldSpaces.isEmpty)
        #expect(core.isTemporary(temporary))
        #expect(core.spacePins[temporary] == area)
        #expect(shownArea(core, temporary) == area)
    }

    @Test("a Space both profiles declare there is not held")
    func declaredStays() throws {
        let core = try split()
        add(20, to: declared, core)
        core.execute("load_profile", args: [.string("b")])
        #expect(core.state.heldSpaces.isEmpty)
        #expect(desk.members(core, 2) == desk.ids([20]))
    }

    /// Moved there by hand, it has no pin to read the area from.
    @Test("an unpinned Space comes back to the area it was in")
    func unpinnedComesBack() throws {
        let core = try split()
        try addTemporary(core, pinned: false)
        core.execute("load_profile", args: [.string("b")])
        #expect(core.state.heldSpaces[temporary]?.screen == area)
        core.execute("load_profile", args: [.string("a")])
        #expect(shownArea(core, temporary) == area)
    }

    @Test("a report reads each Space's area")
    func reportReadsTheArea() throws {
        let core = try split()
        let reading = core.settlingReading(for: .displaysChanged([wide]))
        #expect(reading.screens[declared] == area)
        #expect(reading.screens[SpaceID(1)] == wide.fingerprint)
    }

    /// The reading's area is on a connected screen, so its focus
    /// owes no unplug follow.
    @Test("a focus in the area owes no follow")
    func areaFocusOwesNothing() throws {
        let core = try split()
        add(20, to: declared, core)
        core.state.workspaces.activate(SpaceID(1))
        let owed = UnplugFocus(
            window: WindowID(20),
            screen: area,
            at: .now,
            wallAt: Date()
        )
        #expect(!core.payUnplugFocus(owed))
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
    }

    /// `b`'s merge is not `a`'s, whose split still has the area.
    @Test("a merge under the other profile leaves the way home")
    func mergeElsewhereKeepsHome() throws {
        let core = try split()
        try addTemporary(core, pinned: true)
        core.execute("load_profile", args: [.string("b")])
        try #require(core.state.heldSpaces[temporary] != nil)
        core.execute("set_display_areas", args: [.string(wide.fingerprint)])
        try #require(core.state.workspaces.placements(of: wide.id).count == 1)
        core.execute("load_profile", args: [.string("a")])
        #expect(shownArea(core, temporary) == area)
    }
}
