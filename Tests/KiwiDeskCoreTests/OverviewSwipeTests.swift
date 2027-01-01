import Foundation
import Testing

@testable import KiwiDeskCore

/// The two swipes of the Space overview and KiwiHub's Spaces side
/// (#4528): while one is up, the other's swipe closes it and opens
/// nothing. A key opens as ever.
@Suite("The overview swipes (#4528)", .serialized)
@MainActor
struct OverviewSwipeTests {
    @MainActor
    private final class Desk {
        let core = makeTestCore()
        var overviewUp = false
        var hubUp = false
        var opened: [String] = []

        init() throws {
            let lua = try #require(LuaInterpreter())
            core.registerLuaAPI(on: lua)
            core.keys.lua = lua
            core.uiBridge.onKiwihubShow = { [unowned self] in
                opened.append($0.rawValue)
            }
            core.uiBridge.onSpaceOverviewShow = { [unowned self] in
                opened.append("overview")
            }
            core.mouse.gestures.closeSpaceOverview = { [unowned self] in
                defer { overviewUp = false }
                return overviewUp
            }
            core.mouse.gestures.closeKiwiHub = { [unowned self] in
                defer { hubUp = false }
                return hubUp
            }
        }

        func swipe(_ lua: String) { core.runGestureLua(lua, "test") }
    }

    @Test("a swipe closes the other one, the next one opens")
    func swipes() throws {
        let desk = try Desk()
        desk.overviewUp = true
        desk.swipe(KiwiHubSide.spaces.lua)
        #expect(!desk.overviewUp)
        #expect(desk.opened.isEmpty)
        desk.swipe(KiwiHubSide.spaces.lua)
        #expect(desk.opened == ["spaces"])
        desk.hubUp = true
        desk.swipe(KiwiCore.spaceOverviewLua)
        #expect(!desk.hubUp)
        #expect(desk.opened == ["spaces"])
        desk.swipe(KiwiCore.spaceOverviewLua)
        #expect(desk.opened == ["spaces", "overview"])
    }

    @Test("the swipe closes the overview with the Spaces side off too")
    func sideOff() throws {
        let desk = try Desk()
        desk.core.execute(
            "kiwihub.set_side",
            args: [.string("spaces"), .bool(false)]
        )
        #expect(!desk.core.kiwiHubSides.contains(.spaces))
        desk.overviewUp = true
        desk.swipe(KiwiHubSide.spaces.lua)
        #expect(!desk.overviewUp)
        #expect(desk.opened.isEmpty)
    }

    @Test("another side opens over the overview, and a key always does")
    func opens() throws {
        let desk = try Desk()
        desk.overviewUp = true
        desk.hubUp = true
        desk.swipe(KiwiHubSide.windows.lua)
        desk.swipe("no_such_function()")
        desk.core.execute("kiwihub.show", args: [.string("spaces")])
        desk.core.execute("space_overview.show")
        #expect(desk.opened == ["windows", "spaces", "overview"])
        #expect(desk.overviewUp)
        #expect(desk.hubUp)
    }
}
