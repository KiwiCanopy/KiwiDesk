import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The New Screen Setup window and the heal's temporary seed
/// (#3802): the picture draws the seed on a screen the picked
/// profile leaves empty, a profile Space moved there replaces it,
/// and Use and Copy… add the drawn seed to the profile they store
/// while Later leaves it temporary. A number the picked profile
/// declares is that profile's, and the Standard draws no seed.
@Suite("Heal seed in New Screen Setup (#3802)", .serialized)
@MainActor
struct HealSeedNewScreenSetupTests {
    private let desk = HealSeedTemporaryTests()

    private var builtIn: Display { desk.builtIn }
    private var glasses: Display { desk.glasses }

    @Test("the picture draws the seed on the screen left empty")
    func pictureDrawsTheSeed() throws {
        let (core, seed) = try desk.soloWithGlasses()
        let order = core.newScreenSetupOrder(for: "Solo")
        let screens = core.newScreenSetupScreens(for: "Solo", in: order)
        let shown = try #require(screens.first { $0.id == glasses.id })
        #expect(shown.spaces.isEmpty)
        #expect(shown.seed == seed)
        #expect(screens.first { $0.id == builtIn.id }?.seed == nil)
    }

    @Test("a profile Space moved onto the seed's screen replaces it")
    func movedSpaceReplacesTheSeed() throws {
        let (core, seed) = try desk.soloWithGlasses()
        let order = core.newScreenSetupOrder(for: "Solo")
        var pins = core.newScreenSetupArrangement(for: "Solo", in: order)
        let number = try #require(order.number(of: glasses.fingerprint))
        let there = try #require(
            ScreenSlotKey(count: order.count, number: number)
        )
        let moved = try #require(pins.keys.min { $0.raw < $1.raw })
        pins[moved] = there
        let screens = core.newScreenSetupScreens(
            for: "Solo",
            in: order,
            arrangement: pins
        )
        #expect(screens.allSatisfy { $0.seed == nil })
        try core.useForNewScreens(
            named: "Solo",
            order: order,
            arrangement: pins,
            alwaysUse: false
        )
        let solo = try core.profiles.read(name: "Solo")
        #expect(!solo.declaredSpaces.contains(seed))
    }

    @Test("Use adds the drawn seed to the live profile, pinned there")
    func useDeclaresTheSeed() throws {
        let (core, seed) = try desk.soloWithGlasses()
        desk.give(core, window: 71, to: seed)
        let order = core.newScreenSetupOrder(for: "Solo")
        try core.useForNewScreens(
            named: "Solo",
            order: order,
            alwaysUse: false
        )
        let solo = try core.profiles.read(name: "Solo")
        #expect(solo.declaredSpaces.contains(seed))
        #expect(!core.isTemporary(seed))
        #expect(core.healedSpaces.isEmpty)
        #expect(core.spacePins[seed] == glasses.fingerprint)
        #expect(core.state.workspaces.space(of: WindowID(71)) == seed)
    }

    @Test("Use adds the seed though another profile keeps the setup (#4089)")
    func failedClaimStillDeclaresTheSeed() throws {
        let (core, seed) = try desk.soloWithGlasses()
        try core.profiles.write(
            Profile(
                name: "Other",
                monitorSets: [MonitorSet(monitors: core.liveFingerprints)],
                spaces: ["1"],
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        let path = try core.profiles.fileURL(name: "Other").path
        let lock = { (on: Bool) in
            try FileManager.default.setAttributes(
                [.immutable: on],
                ofItemAtPath: path
            )
        }
        try lock(true)
        defer { try? lock(false) }

        #expect(throws: ProfileClaimFailed.self) {
            try core.useForNewScreens(
                named: "Solo",
                order: core.newScreenSetupOrder(for: "Solo"),
                alwaysUse: false
            )
        }

        let solo = try core.profiles.read(name: "Solo")
        #expect(solo.declaredSpaces.contains(seed))
        #expect(core.spacePins[seed] == glasses.fingerprint)
    }

    @Test("Copy… adds the drawn seed to the copy it loads")
    func copyDeclaresTheSeed() throws {
        let (core, seed) = try desk.soloWithGlasses()
        desk.give(core, window: 72, to: seed)
        let order = core.newScreenSetupOrder(for: "Solo")
        let name = try core.copyForNewScreens(
            of: "Solo",
            named: "Glasses",
            order: order,
            alwaysUse: false
        )
        #expect(core.profiles.currentName == name)
        let copy = try core.profiles.read(name: name)
        #expect(copy.declaredSpaces.contains(seed))
        #expect(!core.isTemporary(seed))
        #expect(core.state.heldSpaces.isEmpty)
        #expect(core.state.workspaces.space(of: WindowID(72)) == seed)
        #expect(core.state.workspaces.display(of: seed) == glasses.id)
        let solo = try core.profiles.read(name: "Solo")
        #expect(!solo.declaredSpaces.contains(seed))
    }

    @Test("Later leaves the seed temporary and stores nothing")
    func laterKeepsItTemporary() throws {
        let (core, seed) = try desk.soloWithGlasses()
        let order = core.newScreenSetupOrder(for: "Solo")
        try core.laterForNewScreens(named: "Solo", order: order)
        #expect(core.isTemporary(seed))
        let solo = try core.profiles.read(name: "Solo")
        #expect(!solo.declaredSpaces.contains(seed))
        #expect(core.spacePins[seed] == glasses.fingerprint)
    }

    @Test("a seed whose number the picked profile declares is not drawn")
    func declaredNumberIsTheProfiles() throws {
        let (core, seed) = try desk.soloWithGlasses()
        var other = try core.profiles.read(name: "Solo")
        other.name = "Desk"
        let one = try #require(ScreenSlotKey(count: 1, number: 1))
        other.apply(
            .addSpace(
                seed,
                AddedSpace(after: nil, mode: .monocle, pin: one, icon: nil)
            ),
            monitors: [builtIn.fingerprint]
        )
        try core.profiles.write(other)
        let order = core.newScreenSetupOrder(for: "Desk")
        let screens = core.newScreenSetupScreens(for: "Desk", in: order)
        #expect(screens.allSatisfy { $0.seed == nil })
        let name = try core.copyForNewScreens(
            of: "Desk",
            named: "Desk Copy",
            order: order,
            alwaysUse: false
        )
        let copy = try core.profiles.read(name: name)
        #expect(copy.orderedSpaces.first == seed)
        #expect(copy.orderedSpaces == other.orderedSpaces)
    }

    @Test("the Standard fills every screen, so it draws no seed")
    func standardDrawsNoSeed() throws {
        let (core, _) = try desk.soloWithGlasses()
        let order = core.newScreenSetupOrder(for: nil)
        let screens = core.newScreenSetupScreens(for: nil, in: order)
        #expect(!screens.isEmpty)
        #expect(screens.allSatisfy { $0.seed == nil })
    }
}
