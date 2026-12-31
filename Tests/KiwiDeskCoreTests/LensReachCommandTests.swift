import Foundation
import Testing

@testable import KiwiDeskCore

/// `set_reach /lenses/<name>` (#4542): the profiles a KiwiVision lens
/// applies to, picked as the checklist in Settings picks them.
@Suite("set_reach for a lens (#4542)", .serialized)
@MainActor
struct LensReachCommandTests {
    private static let id = "/lenses/Writing"

    private func lens(_ name: String) -> VisionLens {
        var lens = VisionLens(name: name)
        lens.apps = ["test.kiwi.notes"]
        return lens
    }

    /// Writing and Mail are stored; Home and Third stand beside the
    /// live Work, or beside no live profile.
    private func core(live: Bool = true) throws -> KiwiCore {
        let core = try KeepFixture.core(gui: live)
        core.eventLoop.ownKeyWindow = { nil }
        if !live {
            try core.guiConfigStore.save(GuiConfig())
            try core.profiles.write(KeepFixture.profile("Work"))
        }
        for name in ["Home", "Third"] {
            try core.profiles.write(KeepFixture.profile(name))
        }
        core.setAppWide(persisting: true) {
            $0.visionLenses = [lens("Writing"), lens("Mail")]
        }
        try #require(core.kiwiVisionLensesInGuiJSON?.count == 2)
        try #require((core.profiles.currentName == "Work") == live)
        return core
    }

    private func reach(_ core: KiwiCore, _ words: String...)
        -> CommandResponse
    {
        core.execute("set_reach", args: words.map(JSONValue.string))
    }

    private func names(_ row: [String: JSONValue]?, _ key: String)
        -> [String]?
    {
        row?[key]?.arrayValue?.compactMap(\.stringValue)
    }

    private func marks(_ core: KiwiCore, _ profile: String) throws
        -> [String: Bool]?
    {
        try core.profiles.read(name: profile).lensReach
    }

    /// The entry `kiwivision.current` gives `lens`.
    private func current(_ core: KiwiCore, _ lens: String)
        -> [String: JSONValue]?
    {
        core.execute("kiwivision.current").data?.objectValue?["lenses"]?
            .arrayValue?.compactMap(\.objectValue)
            .first {
                $0["lens"]?.objectValue?["name"] == .string(lens)
            }
    }

    // MARK: - The pick

    @Test("a list is every profile the lens applies to")
    func list() throws {
        let core = try core()
        let answer = reach(core, "/lenses/writing", "Work", "Home")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(try marks(core, "Third") == ["writing": false])
        #expect(try marks(core, "Work") == nil)
        #expect(try marks(core, "Home") == nil)
        let row = answer.data?.objectValue
        #expect(row?["reach"] == .string("profiles"))
        #expect(names(row, "profiles") == ["Home", "Work"])
        #expect(names(row, "differing") == [])
        #expect(names(row, "rule_profiles") == ["Third"])
        #expect(names(row, "removed_elsewhere") == [])
        // The other lens is untouched.
        #expect(names(current(core, "Mail"), "profiles")?.count == 3)
    }

    @Test("leaving out the live profile turns the lens off, and says why")
    func liveLeftOut() throws {
        let core = try core()
        core.setKiwiVision(.lens("Writing"))
        try #require(core.kiwiVisionActive == .lens("Writing"))
        var heard: [VisionChangeCause?] = []
        core.vision.onChange = { _, cause in heard.append(cause) }
        #expect(reach(core, Self.id, "Home").isSuccess)
        #expect(core.kiwiVisionActive == .off)
        #expect(heard == [.outOfReach(lens: "Writing", profile: "Work")])
        // Adding it back is no press.
        #expect(reach(core, Self.id, "Home", "Work").isSuccess)
        #expect(core.kiwiVisionActive == .off)
        #expect(
            core.execute(
                "kiwivision.toggle",
                args: [.string("Writing")]
            ).isSuccess
        )
    }

    @Test("none leaves every profile out, shared takes every one back")
    func words() throws {
        let core = try core()
        let none = reach(core, Self.id, "none")
        #expect(none.isSuccess, "\(none.error ?? "")")
        #expect(names(none.data?.objectValue, "profiles") == [])
        for name in ["Work", "Home", "Third"] {
            #expect(try marks(core, name) == ["writing": false], "\(name)")
        }
        let shared = reach(core, Self.id, "shared")
        #expect(shared.data?.objectValue?["reach"] == .string("shared"))
        for name in ["Work", "Home", "Third"] {
            #expect(try marks(core, name) == nil, "\(name)")
        }
        // Read from the result, not from the word.
        let named = reach(core, Self.id, "Work", "Home", "Third")
        #expect(named.data?.objectValue?["reach"] == .string("shared"))
        #expect(names(named.data?.objectValue, "rule_profiles") == [])
    }

    @Test("it needs no saved profile live")
    func noLiveProfile() throws {
        let core = try core(live: false)
        #expect(reach(core, Self.id, "Home").isSuccess)
        #expect(try marks(core, "Work") == ["writing": false])
        #expect(try marks(core, "Home") == nil)
    }

    /// The write reads no running value back.
    @Test("an unkept change of a setting neither refuses nor goes")
    func unkeptStays() throws {
        let core = try core()
        #expect(
            core.execute(
                "set_mode_cycle",
                args: [.string("bsp"), .string("stack")]
            ).isSuccess
        )
        let running = core.modeCycle.profileOverride
        try #require(running != nil)
        #expect(reach(core, Self.id, "Home").isSuccess)
        #expect(core.modeCycle.profileOverride == running)
        #expect(try core.profiles.read(name: "Work").modeCycle == nil)
    }

    // MARK: - The id

    @Test("kiwivision.current gives a stored lens its id and profiles")
    func currentGivesTheID() throws {
        let core = try core()
        #expect(reach(core, "/lenses/Mail", "Third").isSuccess)
        // Edited since: still the stored one, by name.
        core.setAppWide(persisting: false) {
            $0.visionLenses[1].apps = ["test.kiwi.other"]
            $0.visionLenses.append(lens("Scratch"))
        }
        let mail = current(core, "Mail")
        #expect(mail?["saved"] == .bool(false))
        #expect(mail?["id"] == .string("/lenses/Mail"))
        #expect(names(mail, "profiles") == ["Third"])
        let scratch = current(core, "Scratch")
        #expect(scratch != nil)
        #expect(scratch?["id"] == nil)
        #expect(scratch?["profiles"] == nil)
    }

    @Test("an id with a slash in the name comes back as it is taken")
    func escapedName() throws {
        let core = try core()
        core.setAppWide(persisting: true) {
            $0.visionLenses = [lens("Mail/Chat")]
        }
        let id = try #require(current(core, "Mail/Chat")?["id"]?.stringValue)
        #expect(id == "/lenses/Mail~1Chat")
        #expect(reach(core, id, "Home").isSuccess)
        #expect(try marks(core, "Work") == ["mail/chat": false])
    }

    /// `ActiveProfile` reads such a mark as "left out".
    @Test("a mark written in another letter case is the lens's own")
    func handWrittenMark() throws {
        let core = try core()
        var home = try core.profiles.read(name: "Home")
        home.lensReach = ["WRITING": false]
        try core.profiles.write(home)
        // A `true` leaves nothing out, so taking it off is no change.
        var third = try core.profiles.read(name: "Third")
        third.lensReach = ["writing": true]
        try core.profiles.write(third)
        #expect(
            names(current(core, "Writing"), "profiles") == ["Third", "Work"]
        )
        let answer = reach(core, Self.id, "shared")
        #expect(names(answer.data?.objectValue, "rule_profiles") == ["Home"])
        #expect(try marks(core, "Home") == nil)
    }

    // MARK: - Refusals

    @Test("a refused call writes nothing")
    func refusals() throws {
        let core = try core()
        core.setAppWide(persisting: false) {
            $0.visionLenses.append(lens("Scratch"))
        }
        let refused: [([String], String)] = [
            ([Self.id], "expected an id"),
            ([Self.id, "Nobody"], "unknown profile: Nobody"),
            ([Self.id, "Home", "none"], "unknown profile: none"),
            ([Self.id, "none", "Home"], "none alone"),
            ([Self.id, "shared", "Home"], "shared alone"),
            (["/lenses/Nope", "Home"], "unknown lens: Nope"),
            (["/lenses/Scratch", "Home"], "keep_settings"),
            (["/lenses", "Home"], "unknown id"),
            (["/lenses/Writing/dim", "Home"], "unknown id"),
        ]
        for (words, reason) in refused {
            let answer = core.execute(
                "set_reach",
                args: words.map(JSONValue.string)
            )
            #expect(
                answer.error?.contains(reason) == true,
                "\(words): \(answer.error ?? "succeeded")"
            )
        }
        core.settingsLink.isDraftDirty = { true }
        #expect(
            reach(core, Self.id, "Home") == .fail(KiwiCore.unsavedDraft)
        )
        for name in ["Work", "Home", "Third"] {
            #expect(try marks(core, name) == nil, "\(name)")
        }
    }

    @Test("a profile named after a word keeps that word its own")
    func profileNamedAsAWord() throws {
        for word in ["none", "shared"] {
            let core = try core()
            try core.profiles.write(KeepFixture.profile(word))
            let refused = reach(core, Self.id, word)
            #expect(refused.error?.contains("named \(word)") == true)
            #expect(try marks(core, "Home") == nil)
            #expect(reach(core, Self.id, "Home", word).isSuccess)
            #expect(try marks(core, word) == nil)
            #expect(try marks(core, "Work") == ["writing": false])
        }
    }

    @Test("a lens deleted live but still saved is taken")
    func deletedLive() throws {
        let core = try core()
        #expect(
            core.execute(
                "kiwivision.delete_lens",
                args: [.string("Writing")]
            ).isSuccess
        )
        try #require(current(core, "Writing") == nil)
        #expect(reach(core, Self.id, "Home").isSuccess)
        #expect(try marks(core, "Work") == ["writing": false])
    }

    @Test("a file a newer KiwiDesk wrote refuses")
    func newerFiles() throws {
        for core in try KeepFixture.newerFiles({ try core() }) {
            let answer = reach(core, Self.id, "Third")
            #expect(answer.error?.contains("newer KiwiDesk") == true)
            #expect(try marks(core, "Work") == nil)
        }
    }

    @Test("a setup init.lua owns, or without a profile, refuses")
    func noStore() throws {
        let owned = try KeepFixture.core(gui: false)
        owned.setAppWide(persisting: false) {
            $0.visionLenses = [lens("Writing")]
        }
        #expect(
            reach(owned, Self.id, "shared").error?.contains("init.lua")
                == true
        )
        let bare = try KeepFixture.core(gui: false)
        try bare.guiConfigStore.save(GuiConfig())
        bare.setAppWide(persisting: true) {
            $0.visionLenses = [lens("Writing")]
        }
        #expect(
            reach(bare, Self.id, "shared") == .fail("no profile is saved")
        )
    }
}
