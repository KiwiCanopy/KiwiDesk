import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A held Space that took another number brings its row home whole
/// (#4422): the order, the Track columns and the hand-set shares,
/// behind whatever its origin number already holds.
@Suite("A renumbered held Space's row comes home (#4422)", .serialized)
@MainActor
struct HeldSpaceRowHomeTests {
    private let desk = HeldSpaceDesk()
    private let home = SpaceID(3)
    private let held = SpaceID(5)

    /// The DELL's 3 in `mode`, held as 5 on the built-in: columns
    /// [10] and [11, 14] in Track, 11's wider, 14 taller. The docked
    /// profile gives its 3 `homeMode`.
    private func undocked(
        _ mode: LayoutMode = .track,
        homeMode: LayoutMode = .track
    ) throws -> KiwiCore {
        let core = try desk.docked()
        // Wide enough that no retile shaves a width to fit (#944).
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 4000, height: 1600)
        }
        var profile = desk.profile(
            "desk",
            screens: [desk.builtIn.fingerprint, desk.dell.fingerprint],
            spaces: (1...4).map { SpaceID($0) },
            pins: [
                SpaceID(3): desk.dell.fingerprint,
                SpaceID(4): desk.dell.fingerprint,
            ]
        )
        profile.spaceModes[home] = homeMode
        try core.profiles.write(profile)
        core.state.windows.upsert(desk.window(14))
        core.state.workspaces.add(WindowID(14), to: home)
        core.state.workspaces.withSpace(home) {
            $0.mode = mode
            $0.stackWeights = [WindowID(14): 1.3]
            guard mode == .track else { return }
            $0.trackBreaks = [WindowID(11)]
            $0.trackWeights = [WindowID(11): 1.4]
        }
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces[held]?.name == home)
        try #require(desk.members(core, 5) == desk.ids([10, 11, 14]))
        return core
    }

    private func redock(_ core: KiwiCore) throws -> Space {
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        try #require(core.state.heldSpaces.isEmpty)
        try #require(core.state.workspaces[held] == nil)
        return try #require(core.state.workspaces[home])
    }

    private func open(_ core: KiwiCore, _ id: Int, in space: SpaceID) {
        core.state.windows.upsert(desk.window(id))
        core.state.workspaces.add(WindowID(UInt32(id)), to: space)
    }

    @Test("an empty origin gets the row as it was")
    func comesHomeWhole() throws {
        let core = try undocked()
        let row = try redock(core)
        #expect(row.mode == .track)
        #expect(row.windows == desk.ids([10, 11, 14]))
        #expect(row.trackBreaks == [WindowID(11)])
        #expect(row.trackWeights == [WindowID(11): 1.4])
        #expect(row.stackWeights == [WindowID(14): 1.3])
    }

    /// The order the user left in the held Space, not the record's.
    @Test("a window opened while held keeps its place")
    func laterWindowsComeAlong() throws {
        let core = try undocked()
        open(core, 16, in: held)
        core.state.workspaces.withSpace(held) {
            $0.move(WindowID(16), to: 1)
            $0.trackBreaks.insert(WindowID(16))
        }
        let row = try redock(core)
        #expect(row.windows == desk.ids([10, 16, 11, 14]))
        #expect(row.trackBreaks == [WindowID(16), WindowID(11)])
        #expect(row.trackWeights == [WindowID(11): 1.4])
    }

    /// The built-in's own 3 has columns [17] and [18].
    @Test("windows already there stay in front, in their own columns")
    func landsBehindTheResidents() throws {
        let core = try undocked()
        open(core, 17, in: home)
        open(core, 18, in: home)
        core.state.workspaces.withSpace(home) {
            $0.mode = .track
            $0.trackBreaks = [WindowID(18)]
            $0.trackWeights = [WindowID(18): 0.8]
            $0.stackWeights = [WindowID(17): 1.2]
        }
        let row = try redock(core)
        #expect(row.windows == desk.ids([17, 18, 10, 11, 14]))
        // 10 headed the row unmarked; behind 18 it needs its break.
        #expect(Set(desk.ids([18, 10, 11])) == row.trackBreaks)
        #expect(
            row.trackWeights == [WindowID(18): 0.8, WindowID(11): 1.4]
        )
        #expect(
            row.stackWeights == [WindowID(17): 1.2, WindowID(14): 1.3]
        )
    }

    /// A floating window at the row's front heads no column.
    @Test("the column break goes to the first tiled window")
    func floatHeadsNothing() throws {
        let core = try undocked()
        core.state.windows.setFloating(WindowID(10), true)
        core.state.workspaces.withSpace(held) {
            $0.trackBreaks = []
            $0.trackWeights = [:]
        }
        open(core, 17, in: home)
        let row = try redock(core)
        #expect(row.windows == desk.ids([17, 10, 11, 14]))
        #expect(!row.trackBreaks.contains(WindowID(10)))
        #expect(row.trackBreaks.contains(WindowID(11)))
    }

    /// The docked record names 13 in Space 1 (#1790).
    @Test("a window the profile keeps elsewhere leaves the row first")
    func recordStillWinsElsewhere() throws {
        let core = try undocked()
        core.state.workspaces.add(WindowID(13), to: held)
        let row = try redock(core)
        #expect(desk.members(core, 1) == desk.ids([13]))
        #expect(row.windows == desk.ids([10, 11, 14]))
        #expect(row.trackBreaks == [WindowID(11)])
        #expect(row.trackWeights == [WindowID(11): 1.4])
    }

    @Test("the returning profile's layout applies, sizing dropped")
    func takesTheHomeMode() throws {
        let core = try undocked(homeMode: .bsp)
        let row = try redock(core)
        #expect(row.mode == .bsp)
        #expect(row.windows == desk.ids([10, 11, 14]))
        #expect(row.trackBreaks.isEmpty)
        #expect(row.trackWeights.isEmpty)
        #expect(row.stackWeights.isEmpty)
    }

    @Test("a Stack's window weights come home")
    func stackWeights() throws {
        let core = try undocked(.stack, homeMode: .stack)
        let row = try redock(core)
        #expect(row.windows == desk.ids([10, 11, 14]))
        #expect(row.stackWeights == [WindowID(14): 1.3])
    }

    @Test("its focus comes home")
    func focusComesHome() throws {
        let core = try undocked()
        core.state.workspaces.withSpace(held) { $0.focused = WindowID(11) }
        #expect(try redock(core).focused == WindowID(11))
    }

    /// Going home spends an absent window's rank, so the window its
    /// column was lent to keeps the column for good.
    @Test("a hidden head's column stays with its holder")
    func hiddenHeadHandsOver() throws {
        let core = try undocked()
        core.handle(.windowHidden(WindowID(11)))
        try #require(
            core.state.workspaces[held]?.handedBreaks == [WindowID(14)]
        )
        let row = try redock(core)
        #expect(row.windows == desk.ids([10, 14]))
        #expect(row.trackBreaks == [WindowID(14)])
        #expect(row.handedBreaks.isEmpty)
        #expect(row.trackWeights == [WindowID(14): 1.4])
        #expect(
            core.state.rememberedSpaces[WindowID(11)]?.space == home
        )
    }

    /// Five holds of the one Space: a dictionary's order seldom
    /// passes. 6 is taken: it holds the DELL's 4.
    @Test("several rows come home in the bar's order")
    func severalRowsInBarOrder() throws {
        let core = try undocked()
        let origin = try #require(core.state.heldSpaces[held])
        for (space, id) in [(9, 21), (7, 22), (8, 23), (10, 24)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            open(core, id, in: SpaceID(space))
            core.state.heldSpaces[SpaceID(space)] = origin
        }
        let bar = core.state.workspaces.allSpaces.map(\.id)
            .filter { core.state.heldSpaces[$0]?.name == home }
            .flatMap { core.state.workspaces[$0]?.windows ?? [] }
        try #require(bar.count == 7)
        let row = try redock(core).windows
        #expect(row == bar)
    }
}
