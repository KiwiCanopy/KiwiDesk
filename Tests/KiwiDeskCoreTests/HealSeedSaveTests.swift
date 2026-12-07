import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A whole-live save takes a heal seed only when it creates a
/// profile (#3807): `save_profile` over the live or any other
/// existing profile leaves the seed temporary, its pin unstored,
/// while an ordinary temporary Space is still captured (#1790).
/// The desk is #3802's: a one-screen profile with a second screen
/// plugged in beside it.
@Suite("A save takes a heal seed only into a new profile (#3807)")
@MainActor
struct HealSeedSaveTests {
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
    /// A temporary Space beside the seed, made on the fly.
    let scratch = SpaceID("97")

    /// `Solo` live on the built-in and the glasses, the heal's seed
    /// on the glasses, and `scratch` on the built-in with a window.
    func soloWithGlasses() throws -> (KiwiCore, SpaceID) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-3807-\(UUID().uuidString)")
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
        #expect(core.isTemporary(seed))
        core.state.workspaces.ensureSpace(scratch)
        core.state.workspaces.assign(scratch, to: builtIn.id)
        core.state.windows.upsert(
            ManagedWindow(id: WindowID(71), pid: 900_001, appName: "W")
        )
        core.state.workspaces.add(WindowID(71), to: scratch)
        #expect(core.isTemporary(scratch))
        return (core, seed)
    }

    /// Whether `profile` stores `id` or a pin for it at any count.
    func stores(_ id: SpaceID, in profile: Profile) -> Bool {
        profile.spaces.contains(id)
            || [1, 2].contains {
                profile.spaceMonitorMap.view(count: $0)[id] != nil
            }
    }

    @Test("a save over the live profile leaves the seed temporary")
    func saveOverLiveLeavesTheSeed() throws {
        let (core, seed) = try soloWithGlasses()
        // APFS opens `Solo.json` for any casing of the name.
        #expect(core.profiles.hasFile(named: "SOLO"))
        #expect(!core.profiles.hasFile(named: "Fresh"))
        #expect(
            core.execute("save_profile", args: [.string("Solo")])
                .isSuccess
        )
        let solo = try core.profiles.read(name: "Solo")
        #expect(!stores(seed, in: solo))
        #expect(core.isTemporary(seed))
        #expect(core.spacePins[seed] == glasses.fingerprint)
        // Another temporary Space keeps #1790's capture.
        #expect(solo.spaces.contains(scratch))
        #expect(!core.isTemporary(scratch))
    }

    @Test("a save over another existing profile leaves it too")
    func saveOverOtherLeavesTheSeed() throws {
        let (core, seed) = try soloWithGlasses()
        var other = try core.profiles.read(name: "Solo")
        other.name = "Other"
        try core.profiles.write(other)
        #expect(
            core.execute("save_profile", args: [.string("Other")])
                .isSuccess
        )
        let saved = try core.profiles.read(name: "Other")
        #expect(!stores(seed, in: saved))
        #expect(core.isTemporary(seed))
        #expect(saved.spaces.contains(scratch))
    }

    @Test("a save over an unreadable file is no create")
    func saveOverUnreadableLeavesTheSeed() throws {
        let (core, seed) = try soloWithGlasses()
        let url = try core.profiles.fileURL(name: "Broken")
        try Data("{".utf8).write(to: url)
        #expect((try? core.profiles.read(name: "Broken")) == nil)
        #expect(
            core.execute("save_profile", args: [.string("Broken")])
                .isSuccess
        )
        let saved = try core.profiles.read(name: "Broken")
        #expect(!stores(seed, in: saved))
        #expect(core.isTemporary(seed))
    }

    @Test("a save that creates a profile takes the seed and its pin")
    func saveAsNewTakesTheSeed() throws {
        let (core, seed) = try soloWithGlasses()
        #expect(
            core.execute("save_profile", args: [.string("Fresh")])
                .isSuccess
        )
        let fresh = try core.profiles.read(name: "Fresh")
        #expect(fresh.spaces.contains(seed))
        #expect(fresh.spaceMonitorMap.view(count: 2)[seed] != nil)
        #expect(!core.isTemporary(seed))
        #expect(fresh.spaces.contains(scratch))
    }

    @Test("a seed the user pinned elsewhere is theirs, and saved")
    func repinnedSeedIsSaved() throws {
        let (core, seed) = try soloWithGlasses()
        core.spacePins[seed] = builtIn.fingerprint
        #expect(core.isTemporary(seed))
        #expect(
            core.execute("save_profile", args: [.string("Solo")])
                .isSuccess
        )
        #expect(try core.profiles.read(name: "Solo").spaces.contains(seed))
    }

    @Test("a seed moved off its screen by hand is theirs, and saved")
    func movedSeedIsSaved() throws {
        let (core, seed) = try soloWithGlasses()
        #expect(core.spacePins[seed] == glasses.fingerprint)
        core.state.workspaces.assign(seed, to: builtIn.id)
        #expect(core.isTemporary(seed))
        #expect(
            core.execute("save_profile", args: [.string("Solo")])
                .isSuccess
        )
        #expect(try core.profiles.read(name: "Solo").spaces.contains(seed))
    }

    @Test("a New Space never takes a gone seed's number")
    func mintSkipsTheLedger() throws {
        let (core, _) = try soloWithGlasses()
        let next = core.mintedSpaceNumber()
        #expect(core.state.workspaces[next] == nil)
        // The seed that held `next` is gone; the ledger still names it.
        core.healedSpaces["gone-screen"] = next
        #expect(core.mintedSpaceNumber() != next)
    }

    @Test("a Space that takes an ended seed's number is no seed")
    func endedSeedLeavesTheLedger() throws {
        let (core, seed) = try soloWithGlasses()
        core.forwardWindows(of: seed, to: scratch)
        #expect(!core.healedSpaces.values.contains(seed))
        // `focus_space` and its kin re-create the number unpinned.
        core.state.workspaces.ensureSpace(seed)
        core.state.workspaces.assign(seed, to: builtIn.id)
        core.spacePins[seed] = nil
        #expect(core.isTemporary(seed))
        #expect(
            core.execute("save_profile", args: [.string("Solo")])
                .isSuccess
        )
        #expect(try core.profiles.read(name: "Solo").spaces.contains(seed))
    }

    @Test("a declared Space is no standing seed, ledger or not")
    func declaredSeedIsNotStanding() throws {
        let (core, seed) = try soloWithGlasses()
        #expect((try? core.addToProfile(seed).get()) != nil)
        #expect(!core.isTemporary(seed))
        // A door that declares it but forgets to retire the entry.
        core.healedSpaces[glasses.fingerprint] = seed
        #expect(!core.standingHealSeeds.contains(seed))
        #expect(core.liveSeed(on: glasses, declared: []) == nil)
    }
}
