import Foundation
import Testing

@testable import KiwiDeskCore

/// A held Space that takes a new number keeps its arrangement
/// (#4338): the order, the Track columns and every hand-set share
/// arrive whole, whichever renumber moved them.
@Suite("Held Space renumber keeps its columns (#4338)", .serialized)
@MainActor
struct HeldSpaceTrackTests {
    private let desk = HeldSpaceDesk()

    /// Docked, the DELL's 3 in Track with columns [10] and
    /// [11, 14], 11's column wider and 14 taller than their peers.
    private func docked() throws -> (KiwiCore, SpaceArrangement) {
        let core = try desk.docked()
        core.state.windows.upsert(desk.window(14))
        core.state.workspaces.add(WindowID(14), to: SpaceID(3))
        core.state.workspaces.withSpace(SpaceID(3)) {
            $0.mode = .track
            $0.trackBreaks = [WindowID(10), WindowID(11)]
            $0.handedBreaks = [WindowID(11)]
            $0.trackWeights = [WindowID(11): 1.4]
            $0.stackWeights = [WindowID(14): 1.3]
        }
        let before = try arrangement(core, 3)
        try #require(before.windows == desk.ids([10, 11, 14]))
        try #require(before.trackBreaks.contains(WindowID(11)))
        return (core, before)
    }

    private func arrangement(
        _ core: KiwiCore,
        _ space: Int
    ) throws -> SpaceArrangement {
        SpaceArrangement(
            try #require(core.state.workspaces[SpaceID(space)]),
            sessionSizes: .none
        )
    }

    @Test("a hold's renumber keeps the columns and the shares")
    func holdKeepsColumns() throws {
        let (core, before) = try docked()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces[SpaceID(5)]?.name == SpaceID(3))
        #expect(try arrangement(core, 5) == before)
    }

    @Test("a reclaim's renumber keeps them too")
    func reclaimKeepsColumns() throws {
        let (core, before) = try docked()
        core.handle(.displaysChanged([desk.builtIn]))
        core.apply(profile: desk.fiveSpaces(), cause: .event)
        let held = try #require(
            core.state.heldSpaces.first { $0.value.name == SpaceID(3) }?.key
        )
        try #require(held != SpaceID(5))
        #expect(try arrangement(core, Int(held.raw) ?? 0) == before)
    }

    /// The head's break and its column's width wait on the window
    /// behind it, and the head takes both back under the new number.
    @Test("a column's hidden head comes back to it")
    func hiddenHeadComesBack() throws {
        let (core, _) = try docked()
        let head = WindowID(11)
        core.state.workspaces.withSpace(SpaceID(3)) { $0.handedBreaks = [] }
        let before = try arrangement(core, 3)
        core.handle(.windowHidden(head))
        let left = try arrangement(core, 3)
        try #require(left.windows == desk.ids([10, 14]))
        try #require(left.handedBreaks == [WindowID(14)])
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces[SpaceID(5)]?.name == SpaceID(3))
        #expect(try arrangement(core, 5) == left)
        core.handle(.windowCreated(desk.window(11)))
        let back = try arrangement(core, 5)
        #expect(back.windows == before.windows)
        #expect(back.trackBreaks == before.trackBreaks)
        #expect(back.handedBreaks.isEmpty)
        #expect(back.trackWeights == before.trackWeights)
    }
}
