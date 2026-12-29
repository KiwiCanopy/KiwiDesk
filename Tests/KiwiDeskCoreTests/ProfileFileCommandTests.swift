import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The profile file verbs (#4360): rename, copy, claim and the
/// Starter's restore, each past Settings' own door.
@Suite("Profile file verbs (#4360)", .serialized)
@MainActor
struct ProfileFileCommandTests {
    private func makeCore() -> KiwiCore {
        makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-4360-\(UUID().uuidString)")
        )
    }

    private func connect(_ core: KiwiCore, _ names: [String]) {
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        for (index, name) in names.enumerated() {
            core.state.workspaces.upsertDisplay(
                Display(
                    id: DisplayID(UInt32(index + 1)),
                    name: name,
                    frame: CGRect(
                        x: CGFloat(index) * 100,
                        y: 0,
                        width: 100,
                        height: 100
                    )
                )
            )
        }
    }

    private func run(
        _ core: KiwiCore,
        _ command: String,
        _ args: String...
    ) -> CommandResponse {
        core.execute(command, args: args.map { .string($0) })
    }

    /// "Desk" holds A (connected), "Den" holds B.
    private func twoProfiles() throws -> KiwiCore {
        let core = makeCore()
        connect(core, ["B"])
        try core.persistProfile(named: "Den", modes: nil)
        connect(core, ["A"])
        try core.persistProfile(named: "Desk", modes: nil)
        return core
    }

    private func sets(_ core: KiwiCore, _ name: String) throws -> [[String]] {
        try core.profiles.read(name: name).monitorSets.map(\.monitors)
    }

    @Test("a rename moves the file and tells Settings; a taken name refuses")
    func rename() throws {
        let core = try twoProfiles()
        var told: [ProfilesChange] = []
        core.settingsLink.onProfilesChanged = { told.append($0) }
        #expect(!run(core, "rename_profile", "Desk", "Den").isSuccess)
        #expect(!run(core, "rename_profile", "Desk").isSuccess)
        #expect(!run(core, "rename_profile", "Desk", " ").isSuccess)
        #expect(told.isEmpty)
        #expect(run(core, "rename_profile", "Desk", " Studio ") == .ok())
        #expect(core.profiles.list() == ["Den", "Studio"])
        #expect(core.profiles.currentName == "Studio")
        #expect(told == [.renamed(from: "Desk", to: "Studio")])
    }

    /// The disk finds the file whatever its letter case.
    @Test("a name in another letter case is the stored profile's")
    func anotherLetterCase() throws {
        let core = try twoProfiles()
        var told: [ProfilesChange] = []
        core.settingsLink.onProfilesChanged = { told.append($0) }
        #expect(run(core, "rename_profile", "dESK", "Studio") == .ok())
        #expect(core.profiles.currentName == "Studio")
        #expect(told == [.renamed(from: "Desk", to: "Studio")])
    }

    @Test("a copy is a dormant profile of its own; a taken name refuses")
    func copy() throws {
        let core = try twoProfiles()
        let before = try core.profiles.read(name: "Den")
        #expect(!run(core, "copy_profile", "Den", "dESK").isSuccess)
        #expect(!run(core, "copy_profile", "None", "New").isSuccess)
        #expect(core.profiles.list() == ["Den", "Desk"])
        #expect(run(core, "copy_profile", "Den", "Den 2") == .ok())
        let copy = try core.profiles.read(name: "Den 2")
        #expect(copy.id != before.id)
        #expect(copy.monitorSets.isEmpty)
        #expect(copy.spaces == before.spaces)
        #expect(copy.settings == before.settings)
        #expect(try sets(core, "Den") == [["B:100x100"]])
        #expect(core.profiles.currentName == "Desk")
    }

    @Test("a claim moves a stored setup and names who lost it")
    func claim() throws {
        let core = try twoProfiles()
        var told: [ProfilesChange] = []
        core.settingsLink.onProfilesChanged = { told.append($0) }
        let reply = run(core, "claim_monitor_set", "dESK", "B:100x100")
        #expect(told == [.claimed])
        #expect(reply.isSuccess)
        #expect(
            reply.data?.objectValue?["taken_from"] == .array([.string("Den")])
        )
        #expect(try sets(core, "Den").isEmpty)
        #expect(
            try sets(core, "Desk").sorted { $0[0] < $1[0] }
                == [["A:100x100"], ["B:100x100"]]
        )
    }

    /// The claimant's file has changed all the same.
    @Test("a claim another profile's file stops still tells Settings")
    func stoppedClaimTells() throws {
        let core = try twoProfiles()
        var told: [ProfilesChange] = []
        core.settingsLink.onProfilesChanged = { told.append($0) }
        try locked("Den", core) {
            let reply = run(core, "claim_monitor_set", "Desk", "B:100x100")
            #expect(reply.error?.hasPrefix("claimed: ") == true)
        }
        #expect(told == [.claimed])
    }

    /// `body` while the file of `name` refuses every write.
    private func locked(
        _ name: String,
        _ core: KiwiCore,
        _ body: () -> Void
    ) throws {
        let path = try core.profiles.fileURL(name: name).path
        let lock = { (on: Bool) in
            try FileManager.default.setAttributes(
                [.immutable: on],
                ofItemAtPath: path
            )
        }
        try lock(true)
        defer { try? lock(false) }
        body()
    }

    @Test("a setup nobody holds, or none, is refused and writes nothing")
    func claimRefusals() throws {
        let core = try twoProfiles()
        let reply = run(core, "claim_monitor_set", "Desk", "Typo:1x1")
        #expect(!reply.isSuccess)
        #expect(reply.data?.objectValue?["reason"] == .string("unknown_setup"))
        #expect(!run(core, "claim_monitor_set", "Desk").isSuccess)
        #expect(!run(core, "claim_monitor_set", "None", "A:100x100").isSuccess)
        #expect(try sets(core, "Desk") == [["A:100x100"]])
    }

    /// The reason the verb is destructive: the round trip leaves
    /// "Desk" knowing a count it did not.
    @Test("claiming back does not undo a claim of another count")
    func claimIsNotUndone() throws {
        let core = makeCore()
        connect(core, ["B", "C"])
        try core.persistProfile(named: "Pair", modes: nil)
        connect(core, ["A"])
        try core.persistProfile(named: "Desk", modes: nil)
        let pair = ["B:100x100", "C:100x100"]
        _ = run(core, "claim_monitor_set", "Desk", pair[0], pair[1])
        _ = run(core, "claim_monitor_set", "Pair", pair[0], pair[1])
        #expect(try sets(core, "Pair") == [pair])
        #expect(try core.profiles.read(name: "Desk").knows(count: 2))
    }

    @Test("the restore rebuilds the Starter and tells Settings")
    func restoreStarter() throws {
        let core = makeCore()
        try core.guiConfigStore.save(GuiConfig())
        let screen = Display(
            id: DisplayID(1),
            name: "BUILTIN",
            frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
        )
        core.handle(.displaysChanged([screen]))
        core.seedFirstRunStarterProfile()
        let name = try #require(core.profiles.currentName)
        var edited = try core.profiles.read(name: name)
        let spaces = edited.spaces
        edited.spaces.append(SpaceID("extra"))
        try core.profiles.write(edited)
        var reread = 0
        core.settingsLink.onProfilesChanged = { _ in reread += 1 }
        let reply = run(core, "restore_starter")
        #expect(reply.data?.objectValue?["profile"] == .string(name))
        #expect(try core.profiles.read(name: name).spaces == spaces)
        #expect(reread == 1)
        // Rebuilt all the same where another file keeps the screens.
        var other = try core.profiles.read(name: name)
        other.name = "Other"
        other.isStarterSetup = false
        try core.profiles.write(other)
        try locked("Other", core) {
            let stopped = run(core, "restore_starter")
            #expect(stopped.error?.hasPrefix("restored: ") == true)
        }
        #expect(reread == 2)
    }

    @Test("with no Starter the restore refuses, and Lua has no such verb")
    func restoreRefusals() throws {
        let core = try twoProfiles()
        #expect(!run(core, "restore_starter").isSuccess)
        #expect(core.profiles.list() == ["Den", "Desk"])
        #expect(
            APIReference.entry(named: "restore_starter")?.channel == .cli
        )
    }
}
