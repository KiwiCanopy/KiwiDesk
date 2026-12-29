import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The fallback Space, lineups, pins and screen numbers in the change
/// report (#4480): the first two are kept, the others are
/// `save_profile`'s and read as stored once it ran.
@Suite("Keep the arrangement (#4480)", .serialized)
@MainActor
struct KeepArrangementTests {
    private static let fallback = "/arrangement/fallback_space"
    private static let work = "/arrangement/lineups/Desk"
    private static let pin = "/arrangement/pins/1"
    private static let order = "/arrangement/screen_order"

    private func core() throws -> KiwiCore {
        let core = try KeepFixture.core()
        var profile = KeepFixture.profile("Work", look: nil)
        profile.spaces = ["1", "2"]
        profile.spaceModes["2"] = .bsp
        try core.profiles.save(profile)
        KeepFixture.load("Work", core)
        return core
    }

    private func define(
        _ core: KiwiCore,
        space: String = "1"
    ) -> TouchedLeaf? {
        let report = KeepFixture.report(
            core,
            "define_lineup",
            [.string("Desk"), .object(["1/1": .string(space)])]
        )
        #expect(report.isSuccess, "\(report)")
        return KeepFixture.leaf(report, Self.work)
    }

    private func keep(_ core: KiwiCore, _ id: String) throws {
        let answer = core.execute(
            KiwiCore.keepSettingsCommand,
            args: [.string(id)]
        )
        let kept = answer.data?.objectValue?["kept"]?.arrayValue ?? []
        try #require(kept.count == 1, "\(answer)")
    }

    private func save(_ core: KiwiCore) {
        #expect(
            core.execute("save_profile", args: [.string("Work")]).isSuccess
        )
    }

    private func stored(_ core: KiwiCore) throws -> Profile {
        try core.profiles.read(name: "Work")
    }

    private func verdict(_ core: KiwiCore, _ id: String) -> TouchedLeaf? {
        core.answer(.reporting("get_state", watch: [id])).changes?.watched
            .first
    }

    @Test("a kept lineup is in the file, and a later save leaves it")
    func lineupIsKept() throws {
        let core = try core()
        let leaf = try #require(define(core))
        #expect(leaf.owner == .profile)
        #expect(leaf.notKeepable == nil)
        #expect(!leaf.stored)
        // The save writes the stored lineups alone (#3821).
        save(core)
        #expect(try stored(core).lineups == nil)
        try keep(core, leaf.id)
        #expect(try stored(core).lineups?.map(\.name) == ["Desk"])
        #expect(core.lineups.defined.isEmpty)
        save(core)
        #expect(try stored(core).lineups?.map(\.name) == ["Desk"])
    }

    @Test("a kept deletion is in the file, and a later save leaves it")
    func deletionIsKept() throws {
        let core = try core()
        try keep(core, try #require(define(core)).id)
        let report = KeepFixture.report(
            core,
            "delete_lineup",
            [.string("Desk")]
        )
        let leaf = try #require(KeepFixture.leaf(report, Self.work))
        #expect(leaf.value == nil)
        #expect(leaf.notKeepable == nil)
        #expect(!leaf.stored)
        try keep(core, leaf.id)
        #expect(try stored(core).lineups == nil)
        #expect(core.lineups.deleted.isEmpty)
        save(core)
        #expect(try stored(core).lineups == nil)
    }

    @Test("a lineup changed in one cell is one leaf, kept in its place")
    func lineupIsOneLeaf() throws {
        let core = try core()
        try keep(core, try #require(define(core)).id)
        let changed = try #require(define(core, space: "2"))
        #expect(changed.id == Self.work)
        try keep(core, changed.id)
        #expect(
            try stored(core).lineups?.first?.cells.values.map(\.raw) == ["2"]
        )
    }

    @Test("a kept fallback Space, and its clearing, are in the file")
    func fallbackIsKept() throws {
        let core = try core()
        for space in ["2", ""] {
            let report = KeepFixture.report(
                core,
                "set_fallback_space",
                [.string(space)]
            )
            let leaf = try #require(KeepFixture.leaf(report, Self.fallback))
            #expect(!leaf.stored)
            try keep(core, leaf.id)
            #expect(
                try stored(core).fallbackSpace?.raw
                    == (space.isEmpty ? nil : space)
            )
        }
    }

    @Test("one naming a Space outside the profile waits for it")
    func temporarySpaceRefuses() throws {
        let core = try core()
        core.state.workspaces.ensureSpace("9")
        #expect(define(core, space: "9")?.notKeepable == .temporarySpace)
        let report = KeepFixture.report(
            core,
            "set_fallback_space",
            [.string("9")]
        )
        #expect(
            KeepFixture.leaf(report, Self.fallback)?.notKeepable
                == .temporarySpace
        )
    }

    @Test("a pin is left to the save, and stored once it ran")
    func pinIsSaved() throws {
        let core = try core()
        let report = KeepFixture.report(
            core,
            "pin_space_to_display",
            [.string("1"), .number(1)]
        )
        let leaf = try #require(KeepFixture.leaf(report, Self.pin))
        #expect(leaf.owner == .profile)
        #expect(leaf.notKeepable == .savedWithProfile)
        #expect(leaf.value == .string("1/1"))
        save(core)
        let after = try #require(verdict(core, leaf.id))
        #expect(after.stored)
        #expect(after.notKeepable == nil)
        #expect(after.value == leaf.value)
    }

    /// The save ends the session's renumber: the value must stay, or
    /// the AI app is told that something else replaced it.
    @Test("a screen number is left to the save, and keeps its value")
    func screenOrderIsSaved() throws {
        let core = try core()
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(2),
                name: "B",
                frame: CGRect(x: 100, y: 0, width: 100, height: 100)
            )
        )
        let report = KeepFixture.report(
            core,
            KiwiCore.renumberScreenCommand,
            [.number(1), .number(2)]
        )
        let leaf = try #require(KeepFixture.leaf(report, Self.order))
        #expect(leaf.notKeepable == .savedWithProfile)
        save(core)
        #expect(core.sessionScreenOrder == nil)
        let after = try #require(verdict(core, leaf.id))
        #expect(after.stored)
        #expect(after.value == leaf.value)
    }

    @Test("a value taken back is stored, not unknown")
    func absentOnBothSides() throws {
        let core = try core()
        for id in [Self.fallback, Self.work, Self.pin] {
            let leaf = try #require(verdict(core, id))
            #expect(leaf.stored, "\(id): \(leaf)")
            #expect(leaf.notKeepable == nil)
        }
        for id in ["/arrangement", "/arrangement/pins", Self.work + "/icon"] {
            #expect(verdict(core, id)?.notKeepable == .unknown, "\(id)")
        }
    }

    @Test("a deleted Space's pin and cell are no change of theirs")
    func deletedSpaceNamesNothing() throws {
        let core = try core()
        try keep(core, try #require(define(core, space: "2")).id)
        _ = core.execute(
            "pin_space_to_display",
            args: [.string("2"), .number(1)]
        )
        _ = core.execute("set_fallback_space", args: [.string("2")])
        let report = KeepFixture.report(core, "delete_space", [.string("2")])
        try #require(report.isSuccess, "\(report)")
        #expect(KeepFixture.leaf(report, "/arrangement") == nil)
    }

    @Test("Lua owns it where init.lua owns the config")
    func luaOwned() throws {
        let core = try KeepFixture.core(gui: false)
        core.state.workspaces.ensureSpace("1")
        #expect(define(core)?.notKeepable == .luaOwned)
    }

    /// #3615's rows: a fallback Space the load replaced is one, a pin
    /// is none, since its slot is read in the order live then.
    @Test("a load's override names the fallback Space, never a pin")
    func overrideRows() throws {
        let core = try core()
        let before = core.keepDocument
        core.fallbackSpace = "2"
        let pinned = core.execute(
            "pin_space_to_display",
            args: [.string("1"), .number(1)]
        )
        #expect(pinned.isSuccess)
        let luaSet = core.keepDocument
        core.fallbackSpace = nil
        core.spacePins = [:]
        let rows = core.luaOverriddenIssues(before, luaSet, reapplied: true)
        #expect(
            rows == [
                ConfigIssue(
                    source: "Work.json",
                    kind: .luaOverridden(setting: "fallback_space")
                )
            ]
        )
    }
}

/// A kept arrangement value in a Settings draft that renamed or
/// deleted what it names (#4480).
@Suite("Kept arrangement in a draft (#4480)")
struct KeptArrangementDraftTests {
    private func leaves() throws -> KeptLeaves {
        let one = try #require(ScreenSlotKey(count: 1, number: 1))
        let lineup = try #require(
            Lineup(name: "Desk", count: 1, cells: [one: "1"])
        )
        return KeptLeaves(fallback: .init("1"), lineups: ["Desk": lineup])
    }

    @Test("the draft's names stand")
    func renamed() throws {
        var draft = GuiConfig()
        draft.spaces = ["mail"]
        draft.apply(
            LiveProfileEdit.kept(try leaves()).inNames(
                spaces: ["1": "mail"],
                lineups: ["Desk": "Post"]
            )
        )
        #expect(draft.fallbackSpace == "mail")
        #expect(draft.lineups.map(\.name) == ["Post"])
        #expect(draft.lineups.first?.cells.values.map(\.raw) == ["mail"])
    }

    @Test("a Space the draft deleted stays out")
    func deleted() throws {
        var draft = GuiConfig()
        draft.spaces = ["2"]
        draft.apply(.kept(try leaves()))
        #expect(draft.fallbackSpace == nil)
        #expect(draft.lineups.first?.cells.isEmpty == true)
    }

    @Test("a kept deletion takes the draft's lineup out")
    func deletion() throws {
        var draft = GuiConfig()
        draft.spaces = ["1"]
        draft.apply(.kept(try leaves()))
        try #require(draft.lineups.count == 1)
        draft.apply(.kept(KeptLeaves(lineups: ["Desk": nil])))
        #expect(draft.lineups.isEmpty)
    }
}
