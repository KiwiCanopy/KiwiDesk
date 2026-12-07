import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A heal seed is a temporary Space from birth (#3802): a pin reset
/// keeps its pin, no arrangement write takes it, an unplug holds it
/// while it has windows and the replug brings it back, an empty one
/// goes. The field report's desk: a one-screen profile and a screen
/// plugged in beside it, run on the profile with no setup stored.
@Suite("Heal seed is temporary (#3802)", .serialized)
@MainActor
struct HealSeedTemporaryTests {
    let builtIn = Display(
        id: DisplayID(1),
        name: "BUILTIN",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )
    let glasses = Display(
        id: DisplayID(4),
        name: "GLASSES",
        frame: CGRect(x: 1440, y: 0, width: 1920, height: 1080)
    )

    /// `Solo` on the built-in, its Spaces pinned there; then the
    /// glasses connect, nobody holding the pair, so `Solo` runs on
    /// them and the heal seeds the glasses.
    func soloWithGlasses() throws -> (KiwiCore, SpaceID) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3802-\(UUID().uuidString)")
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([builtIn]))
        core.execute("save_profile", args: [.string("Solo")])
        var solo = try core.profiles.read(name: "Solo")
        let one = try #require(ScreenSlotKey(count: 1, number: 1))
        for space in solo.spaces { solo.pin(space, to: one) }
        try core.profiles.write(solo)
        core.execute("load_profile", args: [.string("Solo")])
        core.handle(.displaysChanged([builtIn, glasses]))
        #expect(core.profiles.currentName == "Solo")
        let seed = try #require(core.healedSpaces[glasses.fingerprint])
        #expect(core.state.workspaces.spaces(on: glasses.id) == [seed])
        return (core, seed)
    }

    func give(_ core: KiwiCore, window id: UInt32, to space: SpaceID) {
        core.state.windows.upsert(
            ManagedWindow(id: WindowID(id), pid: 900_001, appName: "W")
        )
        core.state.workspaces.add(WindowID(id), to: space)
    }

    @Test("a seed is temporary, and no arrangement write takes it")
    func seedIsTemporary() throws {
        let (core, seed) = try soloWithGlasses()
        #expect(core.isTemporary(seed))
        #expect(core.liveOnlySpaces.contains { $0.id == seed })
        #expect(!core.capturedSpaces.contains { $0.id == seed })
        #expect(core.capturedPins(alsoOf: [])[seed] == nil)
    }

    @Test("a pin reset keeps the seed's pin")
    func pinResetKeepsThePin() throws {
        let (core, seed) = try soloWithGlasses()
        let solo = try core.profiles.read(name: "Solo")
        // A mode the heal never seeds: its reuse would reset it.
        let lead = try #require(core.state.workspaces[seed]?.mode)
        let chosen: LayoutMode = lead == .floating ? .monocle : .floating
        core.setSpaceMode(seed, chosen, keepingSizes: false)
        // A re-apply of the live profile resets the pins.
        core.apply(profile: solo, cause: .event)
        #expect(core.spacePins[seed] == glasses.fingerprint)
        #expect(core.state.workspaces.spaces(on: glasses.id) == [seed])
        #expect(core.state.workspaces[seed]?.mode == chosen)
    }

    @Test("an unplug holds a seed with windows; the replug returns it")
    func unplugHoldsAndReplugReturns() throws {
        let (core, seed) = try soloWithGlasses()
        give(core, window: 70, to: seed)
        // A temporary Space on the screen that stays is not held.
        let stays = SpaceID("97")
        core.state.workspaces.ensureSpace(stays)
        core.state.workspaces.assign(stays, to: builtIn.id)
        give(core, window: 69, to: stays)
        #expect(core.isTemporary(stays))
        core.handle(.displaysChanged([builtIn]))
        #expect(core.state.heldSpaces[stays] == nil)
        #expect(core.state.workspaces.display(of: stays) == builtIn.id)
        let held = try #require(
            core.state.heldSpaces.first { $0.value.name == seed }
        )
        #expect(held.value.isTemporary)
        #expect(!core.isTemporary(held.key))
        #expect(!core.capturedSpaces.contains { $0.id == held.key })
        core.handle(.displaysChanged([builtIn, glasses]))
        #expect(core.state.heldSpaces.isEmpty)
        let back = try #require(core.state.workspaces.space(of: WindowID(70)))
        #expect(core.isTemporary(back))
        #expect(core.state.workspaces.display(of: back) == glasses.id)
        #expect(core.state.workspaces.spaces(on: glasses.id) == [back])
    }

    @Test("an empty seed goes with its screen")
    func emptySeedGoes() throws {
        let (core, seed) = try soloWithGlasses()
        core.retile()
        core.handle(.displaysChanged([builtIn]))
        core.retile()
        #expect(core.state.workspaces[seed] == nil)
        #expect(!core.state.heldSpaces.values.contains { $0.name == seed })
    }
}
