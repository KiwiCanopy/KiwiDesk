import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Settings Save writes the draft before it is live (#4072), so
/// `draftCapture` must say what `liveCapture` reads once the same
/// draft is applied. Runs on the held-Space desk, docked.
@Suite("A draft's capture equals live's after its apply (#4072)")
@MainActor
struct DraftCaptureTests {
    private let desk = HeldSpaceDesk()

    /// The draft's capture, then live's once `config` is applied.
    private func captures(
        _ core: KiwiCore,
        _ config: GuiConfig
    ) -> (draft: ProfileCapture, live: ProfileCapture) {
        let draft = core.draftCapture(config)
        core.applyProfileScopedState(from: config)
        // Every draft mode is applied, so live's own answer is read,
        // for the Spaces the draft declares or live captures.
        let spaces = core.capturedSpaces.map(\.id) + config.spaces
        var modes: [SpaceID: LayoutMode] = [:]
        for id in spaces where core.state.heldSpaces[id] == nil {
            modes[id] = core.state.workspaces[id]?.mode
        }
        return (draft, core.liveCapture(modes: modes, name: "desk"))
    }

    @Test("an untouched draft")
    func untouched() throws {
        let core = try desk.docked()
        let (draft, live) = captures(core, core.guiConfigSeed())
        #expect(draft == live)
        #expect(draft.spaces == [1, 2, 3, 4].map { SpaceID($0) })
        #expect(draft.pins[SpaceID(3)] == desk.dell.fingerprint)
    }

    @Test("an edited draft: order, a new and a deleted Space, pins")
    func edited() throws {
        let core = try desk.docked()
        var config = core.guiConfigSeed()
        // 2 is deleted, 8 is new, the rest reordered.
        config.spaces = [4, 8, 1, 3].map { SpaceID($0) }
        config.spaceModes = [SpaceID(8): .stack, SpaceID(1): .monocle]
        config.spacePins[SpaceID(8)] = config.spacePins[SpaceID(3)]
        config.spacePins[SpaceID(4)] = nil
        config.fallbackSpace = SpaceID(1)
        config.settings.gapsGlobal.outer.top += 7

        let (draft, live) = captures(core, config)

        #expect(draft == live)
        #expect(draft.spaces == config.spaces)
        #expect(draft.modes[SpaceID(8)] == .stack)
        #expect(draft.pins[SpaceID(8)] == desk.dell.fingerprint)
        #expect(draft.pins[SpaceID(4)] == nil)
    }

    @Test("a temporary Space stays out, a Space only a pin names stays in")
    func besideTheList() throws {
        let core = try desk.docked()
        core.execute("create_space", args: [.string("9")])
        #expect(core.isTemporary(SpaceID(9)))
        var config = core.guiConfigSeed()
        config.spaces.removeAll { $0 == SpaceID(3) || $0 == SpaceID(9) }
        // A fallback the list lost is dropped, though a pin names it.
        config.fallbackSpace = SpaceID(3)
        #expect(config.spacePins[SpaceID(3)] != nil)

        let (draft, live) = captures(core, config)

        #expect(draft == live)
        #expect(draft.spaces.contains(SpaceID(3)))
        #expect(!draft.spaces.contains(SpaceID(9)))
        #expect(draft.fallbackSpace == nil)
    }

    @Test("a held Space the draft lists stays out; its lineups go along")
    func heldAndLineups() throws {
        let core = try desk.docked()
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(core.state.heldSpaces[SpaceID(5)] != nil)
        var config = core.guiConfigSeed()
        config.spaces.append(SpaceID(5))
        config.lineups = [
            try #require(
                Lineup(
                    name: "Work",
                    count: 1,
                    cells: [ScreenSlotKey(count: 1, number: 1)!: "1"]
                )
            )
        ]

        let (draft, live) = captures(core, config)

        #expect(draft == live)
        #expect(!draft.spaces.contains(SpaceID(5)))
        #expect(draft.lineups?.map(\.name) == ["Work"])
    }
}
