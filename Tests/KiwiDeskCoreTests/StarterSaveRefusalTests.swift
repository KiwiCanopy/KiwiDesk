import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A user save never writes the Starter, at any door, and a save
/// as new is the user's own even while the rescaled Starter runs
/// (#3644 ▸ newcomers ruling 5).
@Suite("Starter save refusal (#3644)", .serialized)
@MainActor
struct StarterSaveRefusalTests {
    private let builtIn = Display(
        id: DisplayID(1),
        name: "BUILTIN",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )
    private let external = Display(
        id: DisplayID(2),
        name: "EXTERNAL",
        frame: CGRect(x: 1440, y: 0, width: 2560, height: 1440)
    )

    /// A GUI-managed core seeded onto the Starter on one screen;
    /// returns it with the Starter's file name.
    private func seeded() throws -> (KiwiCore, String) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-3644-refusal-\(UUID().uuidString)"
                )
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([builtIn]))
        core.seedFirstRunStarterProfile()
        let name = try #require(core.profiles.currentName)
        #expect(try core.profiles.read(name: name).isStarterSetup)
        return (core, name)
    }

    private func savedAt(_ core: KiwiCore, _ name: String) throws -> Date? {
        try core.profiles.read(name: name).savedAt
    }

    @Test("save_profile onto the Starter is refused")
    func commandRefuses() throws {
        let (core, starter) = try seeded()
        let before = try savedAt(core, starter)
        let answer = core.execute("save_profile", args: [.string(starter)])
        #expect(!answer.isSuccess)
        #expect(try savedAt(core, starter) == before)
        // The control: the same verb saves a profile of the user's.
        let own = core.execute("save_profile", args: [.string("Mine")])
        #expect(own.isSuccess)
    }

    @Test("the Settings door onto the Starter is refused")
    func settingsDoorRefuses() throws {
        let (core, starter) = try seeded()
        #expect(throws: ProfileSaveError.self) {
            try core.persistProfile(named: starter, modes: [:])
        }
        #expect(core.profiles.currentName == starter)
    }

    @Test("KiwiHub's save onto the Starter is refused")
    func kiwiHubRefuses() throws {
        let (core, starter) = try seeded()
        #expect(!core.saveProfileAsUser(starter))
        #expect(core.saveProfileAsUser("Mine"))
    }

    @Test("Keep onto the Starter is refused and not offered")
    func keepRefuses() throws {
        let (core, starter) = try seeded()
        let space = try #require(core.state.workspaces.allSpaces.first)
        let before = try core.profiles.read(name: starter)
        let mode: LayoutMode =
            before.spaceModes[space.id] == .grid ? .bsp : .grid
        core.execute(
            "set_mode",
            args: [.string(space.id.raw), .string(mode.rawValue)]
        )
        #expect(throws: ProfileSaveError.self) { try core.keepLayouts() }
        let stored = try core.profiles.read(name: starter)
        #expect(stored.spaceModes[space.id] != mode)
        let picker = try #require(core.layoutPickerState(for: space.id))
        #expect(picker.profile == nil)
    }

    /// Settings passes modes, so this is the draft-commit shape of a
    /// Save as New: it creates and adopts the user's own profile.
    @Test("a Save as New from the Starter switches to the user's own")
    func saveAsNewSwitches() throws {
        let (core, starter) = try seeded()
        try core.persistProfile(named: "My Setup", modes: [:])
        #expect(core.profiles.currentName == "My Setup")
        #expect(!core.profiles.activeIsStarterSetup)
        #expect(!(try core.profiles.read(name: "My Setup").isStarterSetup))
        #expect(try core.profiles.read(name: starter).isStarterSetup)
    }

    /// The old stamp read `currentStandard`, which the rescale sets.
    @Test("a Save as New while the rescaled Starter runs is the user's")
    func rescaledSaveIsOwn() throws {
        let (core, _) = try seeded()
        core.handle(.displaysChanged([builtIn, external]))
        #expect(core.profiles.currentStandard == StarterSetup.name)
        core.execute("save_profile", args: [.string("Mine")])
        #expect(!(try core.profiles.read(name: "Mine").isStarterSetup))
        #expect(core.profiles.hasOwnProfile)
    }

    /// The control on the stamp: the Standard's apply of the Starter
    /// stamps it, a preset's does not.
    @Test("only the Starter's apply stamps the identity")
    func applyStandardStamps() throws {
        let (core, starter) = try seeded()
        #expect(try core.profiles.read(name: starter).isStarterSetup)
        let preset = try #require(
            StandardProfiles.workflows.first { $0.screenCount == 1 }
        )
        let name = try core.applyStandard(preset)
        #expect(!(try core.profiles.read(name: name).isStarterSetup))
    }
}
