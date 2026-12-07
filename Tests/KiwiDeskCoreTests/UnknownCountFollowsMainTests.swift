import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// At a screen count a profile does not know, its unpinned Spaces
/// stay unpinned and follow the main screen, and a pinned one keeps
/// its screen through the suggestion (#3803), a Space on an owed
/// Main list included, since a pin outranked the Main role (#3805).
@Suite("Unknown count keeps unpinned Spaces on main (#3803)", .serialized)
@MainActor
struct UnknownCountFollowsMainTests {
    private let lg = Display(
        id: DisplayID(2),
        name: "LG",
        frame: CGRect(x: 0, y: 0, width: 2560, height: 1440)
    )
    private let laptop = Display(
        id: DisplayID(1),
        name: "LAPTOP",
        frame: CGRect(x: 2560, y: 0, width: 1440, height: 900)
    )

    /// "Solo" saved on the LG alone: its first Space pinned to
    /// Screen 1, the rest unpinned. `owing` stamps the #3805 debt
    /// with the first Space on the Main list.
    private func solo(
        owing: Bool = false
    ) throws -> (KiwiCore, pinned: SpaceID, rest: [SpaceID]) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3803-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([lg]))
        core.execute("save_profile", args: [.string("Solo")])
        var profile = try core.profiles.read(name: "Solo")
        let spaces = profile.orderedSpaces
        try #require(spaces.count >= 2)
        profile.replacePins(
            with: ScreenPins([
                spaces[0]: ScreenSlotKey(count: 1, number: 1)!
            ])
        )
        if owing {
            profile.planOwed = [2]
            profile.planMainSpaces = [spaces[0]]
        }
        try core.profiles.write(profile)
        core.execute("load_profile", args: [.string("Solo")])
        return (core, spaces[0], Array(spaces.dropFirst()))
    }

    @Test("unpinned Spaces stay unpinned, a pin keeps its screen")
    func unpinnedFollowMain() throws {
        let (core, pinned, rest) = try solo()
        core.handle(.displaysChanged([lg, laptop]))
        #expect(core.profiles.currentName == "Solo")
        #expect(core.spacePins[pinned] == lg.fingerprint)
        for space in rest {
            #expect(core.spacePins[space] == nil, "\(space.raw)")
        }
    }

    @Test("a pinned Space on an owed Main list keeps its screen")
    func owedMainListPinIsKept() throws {
        let (core, pinned, rest) = try solo(owing: true)
        core.handle(.displaysChanged([lg, laptop]))
        #expect(core.spacePins[pinned] == lg.fingerprint)
        for space in rest {
            #expect(core.spacePins[space] == nil, "\(space.raw)")
        }
    }
}
