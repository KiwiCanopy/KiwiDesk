import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

private let bounds = CGRect(x: 0, y: 25, width: 1600, height: 1000)
private let space = SpaceID("1")
private let display = DisplayID(1)

/// A Space of `count` tiled windows in `mode` on display 1, the
/// first focused, every bar Hidden.
@MainActor
private func makeCore(
    _ mode: String = "bsp",
    count: Int = 3
) -> KiwiCore {
    let core = makeTestCore()
    core.tiler.visibleBounds = { _ in bounds }
    for raw in 1...count {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(UInt32(raw)),
                    pid: 900_031,
                    appName: "App \(raw)"
                )
            )
        )
    }
    core.execute("set_mode", args: [.string("1"), .string(mode)])
    core.state.workspaces.assign(space, to: display)
    core.state.workspaces.focus(WindowID(1), in: space)
    core.tiler.settings = core.tiler.settings.hidingEveryBar()
    return core
}

/// The live tiles' issued frames, as the retile would send them.
@MainActor
private func liveFrames(_ core: KiwiCore) throws -> [WindowID: CGRect] {
    let screen = try #require(TilingEngine.screen(for: space, in: core.state))
    let stored = try #require(core.state.workspaces[space])
    return core.tiler.placedFrames(of: stored, on: screen, state: core.state)
        .frames
}

/// `settings` with the gaps a look of `value` points paints.
private func wearingGaps(
    _ value: CGFloat,
    over settings: TilingSettings
) -> TilingSettings {
    var source = settings
    source.gapsGlobal = .uniform(value)
    return wearing(ShelfLook.current(named: "Wide", in: source), settings)
}

/// `settings` with `look` painted on, as a card draws it.
private func wearing(
    _ look: ShelfLook,
    _ settings: TilingSettings
) -> TilingSettings {
    var painted = settings
    look.apply(to: &painted)
    return painted
}

/// The desk wearing the live settings: the Current card's.
@MainActor
private func liveDesk(_ core: KiwiCore) throws -> LookCardDesk {
    try #require(core.lookCardDesk(wearing: core.tiler.settings))
}

private func frames(_ desk: LookCardDesk) -> [WindowID: CGRect] {
    Dictionary(uniqueKeysWithValues: desk.windows.map { ($0.id, $0.frame) })
}

/// A look picker card draws the focused Space as the engine would
/// place it wearing that card's look (#3719): the Current card is
/// the live placement, a Space's own gaps outrank the look's, bars
/// that reserve an edge shrink the region, and a parked window is
/// left out. Each case runs its control first.
@Suite("Look picker card desk (#3719)", .serialized)
@MainActor
struct LookCardDeskTests {
    @Test("The Current card is the live placement")
    func currentIsLive() throws {
        let core = makeCore()
        let desk = try liveDesk(core)
        let live = try liveFrames(core)
        #expect(live.count == 3)
        #expect(frames(desk) == live)
        #expect(desk.windows.last?.id == WindowID(1))
        #expect(desk.windows.last?.focused == true)
        #expect(desk.windows.map(\.appName).contains("App 2"))
    }

    /// A maximized window fills its screen while its slot stays a
    /// third of it: the card draws where the window is sent.
    @Test("The Current card takes the issued frames, not the slots")
    func issuedNotSlots() throws {
        let core = makeCore()
        core.execute("toggle_maximized")
        let live = try liveFrames(core)
        let slots = core.tiler.calculatedFrames(
            state: core.state,
            recording: false
        )
        // Control: the maximize moves the window off its slot.
        #expect(live[WindowID(1)] != nil)
        #expect(live[WindowID(1)] != slots[WindowID(1)])
        #expect(frames(try liveDesk(core))[WindowID(1)] == live[WindowID(1)])
    }

    /// A card is a what-if pass: wearing another look never writes
    /// the live settings, whose hooks would retile the desk.
    @Test("A card never writes the live settings")
    func liveSettingsStay() throws {
        let core = makeCore()
        let before = core.tiler.settings
        var writes = 0
        core.onSettingsChange = { _ in writes += 1 }
        let worn = wearingGaps(40, over: before)
        // Control: the look moves the tiles, so the pass wore it.
        let wide = try #require(core.lookCardDesk(wearing: worn))
        #expect(frames(wide) != frames(try liveDesk(core)))
        #expect(writes == 0)
        #expect(core.tiler.settings == before)
    }

    @Test("A Space with its own gaps ignores the look's")
    func ownGapsWin() throws {
        let core = makeCore()
        let worn = wearingGaps(40, over: core.tiler.settings)
        let plain = frames(
            try liveDesk(core)
        )
        // Control: without its own gaps, the look's gaps move tiles.
        let wide = try #require(core.lookCardDesk(wearing: worn))
        #expect(frames(wide) != plain)
        core.tiler.settings.gapsOverride[space] = Gaps()
        let own = try #require(
            core.lookCardDesk(
                wearing: wearingGaps(40, over: core.tiler.settings)
            )
        )
        #expect(frames(own) == plain)
    }

    /// A bar's Show is the user's, never a look's, so the look
    /// reaches the region through the strip it draws.
    @Test("Bars that reserve an edge shrink the region")
    func barsShrinkTheRegion() throws {
        let core = makeCore()
        // Control: no bar shows, so the region is the whole area.
        #expect(try liveDesk(core).region == bounds)
        core.tiler.settings.spaceBarStyle.visibility = .always
        let thin = try liveDesk(core).region
        #expect(thin.height < bounds.height)
        var thick = core.tiler.settings
        thick.kiwishelf.thickness += 20
        let look = ShelfLook.current(named: "Thick", in: thick)
        let desk = try #require(
            core.lookCardDesk(wearing: wearing(look, core.tiler.settings))
        )
        #expect(desk.region.height < thin.height)
        #expect(bounds.contains(desk.region))
        #expect(desk.windows.count == 3)
        for window in desk.windows {
            #expect(desk.region.contains(window.frame))
        }
    }

    @Test("Monocle draws its one shown window")
    func monocleParksTheRest() throws {
        let core = makeCore("monocle")
        let live = try liveFrames(core)
        // Control: the layout places every member.
        #expect(live.count == 3)
        let desk = try liveDesk(core)
        #expect(desk.windows.map(\.id) == [WindowID(1)])
    }

    @Test("A run's hidden windows are left out")
    func runParksTheHidden() throws {
        let core = makeCore("stack", count: 9)
        core.tiler.settings.minWindowSizes = MinWindowSizes(all: 400)
        let screen = try #require(
            TilingEngine.screen(for: space, in: core.state)
        )
        let stored = try #require(core.state.workspaces[space])
        let laid = core.tiler.placedFrames(
            of: stored,
            on: screen,
            state: core.state
        )
        // Control: the run hides some members, which still get a
        // frame — at the park.
        #expect(!laid.parked.isEmpty)
        #expect(laid.parked.allSatisfy { laid.frames[$0] != nil })
        let desk = try liveDesk(core)
        let drawn = Set(desk.windows.map(\.id))
        #expect(drawn.isDisjoint(with: laid.parked))
        #expect(drawn.count == 9 - laid.parked.count)
    }
}
