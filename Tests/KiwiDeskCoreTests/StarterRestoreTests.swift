import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Restoring the Starter in place (#3754): the first-launch
/// generator written over the Starter's own file, its id and stamp
/// kept, so what names it keeps naming it.
@Suite("Starter restore (#3754)", .serialized)
@MainActor
struct StarterRestoreTests {
    private let builtIn = Display(
        id: DisplayID(1),
        name: "BUILTIN",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )

    /// A GUI-managed core seeded onto the Starter on one screen;
    /// returns it with the Starter's file name.
    private func seeded() throws -> (KiwiCore, String) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-3754-restore-\(UUID().uuidString)"
                )
        )
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([builtIn]))
        core.seedFirstRunStarterProfile()
        let name = try #require(core.profiles.currentName)
        #expect(try core.profiles.read(name: name).isStarterSetup)
        return (core, name)
    }

    /// The Starter file with its Spaces' modes flipped and a count
    /// it never saw, written as a hand edit would leave it.
    private func handEdit(_ core: KiwiCore, _ name: String) throws {
        var edited = try core.profiles.read(name: name)
        for id in edited.spaceModes.keys {
            edited.spaceModes[id] =
                edited.spaceModes[id] == .grid ? .bsp : .grid
        }
        edited.spaces.append(SpaceID(99))
        edited.admit(count: 3)
        _ = try core.profiles.write(edited)
    }

    /// What the restore and the seed decide, the id and the save
    /// date set aside.
    private func shape(_ profile: Profile) -> [String] {
        [
            "\(profile.name)",
            "\(profile.isStarterSetup)",
            "\(profile.spaces)",
            "\(profile.spaceModes.sorted { $0.key.raw < $1.key.raw })",
            "\(profile.spaceMonitorMap)",
            "\(profile.fallbackSpace as Any)",
            "\(profile.monitorSets)",
        ]
    }

    @Test("the restore writes the seed's own Starter over the edits")
    func rewritesToGeneratorOutput() throws {
        let (core, starter) = try seeded()
        let fresh = try core.profiles.read(name: starter)
        try handEdit(core, starter)
        try core.restoreStarter(named: starter)
        let restored = try core.profiles.read(name: starter)
        #expect(shape(restored) == shape(fresh))
        #expect(restored.settings == fresh.settings)
        #expect(core.profiles.currentName == starter)
    }

    @Test("the restored file keeps its id, stamp and known counts")
    func keepsIdentity() throws {
        let (core, starter) = try seeded()
        let before = try core.profiles.read(name: starter)
        try handEdit(core, starter)
        try core.restoreStarter(named: starter)
        let after = try core.profiles.read(name: starter)
        #expect(after.id == before.id)
        #expect(after.isStarterSetup)
        #expect(after.knows(count: 3))
        #expect(
            core.profiles.list().filter {
                (try? core.profiles.read(name: $0))?.isStarterSetup == true
            } == [starter]
        )
    }

    @Test("a binding and this Mac's default still name the Starter")
    func referencesStillResolve() throws {
        let (core, starter) = try seeded()
        let id = try core.profiles.read(name: starter).id
        try core.setDefaultProfile(starter, count: 1)
        try handEdit(core, starter)
        try core.restoreStarter(named: starter)
        let entry = DesktopBinding.Entry(id: id, name: "label", count: 1)
        #expect(core.bindingResolution(of: entry) == .profile(starter))
        #expect(core.profiles.defaultProfile(count: 1)?.name == starter)
        #expect(core.profiles.lastProfile(count: 1)?.name == starter)
    }

    @Test("a profile of the user's own is refused and left as it was")
    func ownProfileIsRefused() throws {
        let (core, _) = try seeded()
        #expect(
            core.execute("save_profile", args: [.string("Mine")])
                .isSuccess
        )
        let path = core.profiles.directory
            .appendingPathComponent("Mine.json")
        let bytes = try Data(contentsOf: path)
        #expect(throws: StarterRestoreRefusal(name: "Mine")) {
            try core.restoreStarter(named: "Mine")
        }
        #expect(try Data(contentsOf: path) == bytes)
        #expect(throws: StarterRestoreRefusal(name: "Gone")) {
            try core.restoreStarter(named: "Gone")
        }
    }

    @Test("restoring from a profile of the user's own loads the Starter")
    func restoreLoadsTheStarter() throws {
        let (core, starter) = try seeded()
        #expect(
            core.execute("save_profile", args: [.string("Mine")])
                .isSuccess
        )
        #expect(core.profiles.currentName == "Mine")
        let mine = try core.profiles.read(name: "Mine")
        try core.restoreStarter(named: starter)
        #expect(core.profiles.currentName == starter)
        let after = try core.profiles.read(name: "Mine")
        #expect(after.spaces == mine.spaces)
        #expect(after.spaceModes == mine.spaceModes)
        #expect(after.id == mine.id)
    }

    @Test("the old file's session leftovers do not cross the restore")
    func sessionLeftoversAreForgotten() throws {
        let (core, starter) = try seeded()
        var captured = AppWideSettings()
        captured.refusalSound = !captured.refusalSound
        core.appWideLedger.owed = [starter: captured]
        try core.restoreStarter(named: starter)
        // The crossing ended on the settled values, never the old
        // file's capture, as a fresh seed's would.
        #expect(core.appWideLedger.owed == nil)
        #expect(core.appWideLedger.live.refusalSound != captured.refusalSound)
        // The apply filed the old file's arrangement; it is gone.
        #expect(
            !core.state.profilePartitioning.hasRecord(for: .profile(starter))
        )
    }

    @Test("the Starter Standard's sizes on another Desktop go too")
    func standardSessionIsForgotten() throws {
        let (core, starter) = try seeded()
        // A Desktop no screen shows, so the apply's own clear of the
        // shown Desktops cannot reach it.
        let away: SkyLight.SpaceID = 990_001
        var sizes = SessionRatios()
        sizes.masterRatio = 0.3
        let standard = HeldOrigin.Arrangement.standard(StarterSetup.name)
        core.desktopMemory.sessionRatios[away] = [
            standard: [SpaceID(1): sizes]
        ]
        try core.restoreStarter(named: starter)
        #expect(core.desktopMemory.sessionRatios[away]?[standard] == nil)
    }

    @Test("a restore finishes though another profile keeps the screens")
    func failedClaimStillRestores() throws {
        let (core, starter) = try seeded()
        var other = try core.profiles.read(name: starter)
        other.name = "Other"
        other.isStarterSetup = false
        try core.profiles.write(other)
        core.recordLastUsed(named: "Other", count: 1)
        core.appWideLedger.owed = [starter: AppWideSettings()]
        var captured: [String] = []
        core.profiles.onCapturedLive = { name, _ in captured.append(name) }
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
            try core.restoreStarter(named: starter)
        }

        #expect(core.profiles.currentName == starter)
        #expect(core.profiles.lastProfile(count: 1)?.name == starter)
        #expect(captured == [starter])
        #expect(core.appWideLedger.owed == nil)
    }

    @Test("a Starter file that will not read fails, never as a refusal")
    func unreadableFileFails() throws {
        let (core, _) = try seeded()
        let path = core.profiles.directory
            .appendingPathComponent("Broken.json")
        let bytes = Data("{ not json".utf8)
        try bytes.write(to: path)
        #expect(core.profiles.list().contains("Broken"))
        var thrown: Error?
        do { try core.restoreStarter(named: "Broken") } catch {
            thrown = error
        }
        #expect(thrown != nil)
        #expect(!(thrown is StarterRestoreRefusal))
        #expect(try Data(contentsOf: path) == bytes)
    }
}
