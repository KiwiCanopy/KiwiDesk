import Foundation
import Testing

@testable import KiwiDeskCore

/// What a socket request reports it changed (#1685 ▸ Ruling 4):
/// the leaves a diff names, each with where a keep would write it
/// or why none can, and an epoch a load moves.
@Suite("Change reports", .serialized)
@MainActor
struct ChangeReportTests {
    @Test("a request that does not ask carries no report")
    func unaskedCarriesNothing() throws {
        let core = try KeepFixture.core()
        let response = core.answer(
            CommandRequest(command: "border.set_width", args: [.number(9)])
        )
        #expect(response.isSuccess)
        #expect(response.changes == nil)
    }

    @Test("an own profile's leaf is kept into the profile")
    func ownLeafIsProfiles() throws {
        let core = try KeepFixture.core()
        try core.profiles.save(KeepFixture.profile("Odd"))
        KeepFixture.load("Odd", core)
        let response = KeepFixture.report(
            core,
            "border.set_width",
            [.number(9)]
        )
        let leaf = KeepFixture.leaf(response, "/settings/border/width")
        #expect(leaf?.owner == .profile)
        #expect(leaf?.notKeepable == nil)
        #expect(leaf?.value == .number(9))
        #expect(response.changes?.profile == "Odd")
    }

    @Test("a follower's look leaf is kept into the shared look")
    func followerLookLeafIsShared() throws {
        let core = try KeepFixture.core()
        let response = KeepFixture.report(
            core,
            "border.set_width",
            [.number(9)]
        )
        let leaf = KeepFixture.leaf(response, "/settings/border/width")
        #expect(leaf?.owner == .sharedLook)
    }

    @Test("a Lua-owned config keeps nothing")
    func luaOwnedKeepsNothing() throws {
        let core = try KeepFixture.core(gui: false)
        let response = KeepFixture.report(
            core,
            "border.set_width",
            [.number(9)]
        )
        let leaf = KeepFixture.leaf(response, "/settings/border/width")
        #expect(leaf?.owner == .initLua)
        #expect(leaf?.notKeepable == .luaOwned)
        // An app-wide value too: init.lua is that config's store.
        let sound = KeepFixture.report(
            core,
            "set_refusal_sound",
            [.bool(!core.appWide.refusalSound)]
        )
        let appWide = KeepFixture.leaf(sound, "/app_wide/refusal/sound")
        #expect(appWide?.owner == .initLua)
        #expect(appWide?.notKeepable == .luaOwned)
    }

    @Test("with no saved profile live, nothing is keepable")
    func noProfileKeepsNothing() throws {
        let core = try KeepFixture.core()
        core.profiles.resetAdoption()
        #expect(core.profiles.currentName == nil)
        let response = KeepFixture.report(
            core,
            "border.set_width",
            [.number(9)]
        )
        let leaf = KeepFixture.leaf(response, "/settings/border/width")
        #expect(leaf?.notKeepable == .noProfile)
    }

    @Test("a declared Space's layout is keepable; another is not")
    func spaceModes() throws {
        let core = try KeepFixture.core()
        let declared = KeepFixture.report(
            core,
            "set_mode",
            [.string("1"), .string("monocle")]
        )
        let one = KeepFixture.leaf(declared, "/space_modes/1")
        #expect(one?.owner == .profile)
        #expect(one?.notKeepable == nil)
        // Making a Space is no change of its layout.
        let made = KeepFixture.report(
            core,
            "set_mode",
            [.string("9"), .string("bsp")]
        )
        #expect(KeepFixture.leaf(made, "/space_modes/9") == nil)
        let other = KeepFixture.report(
            core,
            "set_mode",
            [.string("9"), .string("monocle")]
        )
        let nine = KeepFixture.leaf(other, "/space_modes/9")
        #expect(nine?.notKeepable == .temporarySpace)
    }

    @Test("an app-wide value is named with its own owner")
    func appWideIsNamed() throws {
        let core = try KeepFixture.core()
        let response = KeepFixture.report(
            core,
            "set_refusal_sound",
            [.bool(!core.appWide.refusalSound)]
        )
        let leaf = KeepFixture.leaf(response, "/app_wide/refusal/sound")
        #expect(leaf?.owner == .appWide)
        #expect(leaf?.notKeepable == nil)
        #expect(leaf?.stored == false)
    }

    @Test("a watched leaf is judged stored once live matches")
    func watchedIsJudged() throws {
        let core = try KeepFixture.core()
        try core.profiles.save(KeepFixture.profile("Odd"))
        KeepFixture.load("Odd", core)
        let id = "/settings/border/width"
        let stored = core.tiler.settings.borderStyle.width
        _ = KeepFixture.report(core, "border.set_width", [.number(9)])
        let pending = core.answer(.reporting("version", watch: [id]))
        #expect(pending.changes?.watched.first?.stored == false)
        #expect(pending.changes?.watched.first?.value == .number(9))
        _ = core.execute("border.set_width", args: [.number(stored)])
        let back = core.answer(.reporting("version", watch: [id]))
        #expect(back.changes?.watched.first?.stored == true)
    }

    @Test("a load reports what it changed, as stored")
    func loadReportsStored() throws {
        let core = try KeepFixture.core()
        try core.profiles.save(KeepFixture.profile("Odd"))
        KeepFixture.load("Odd", core)
        core.tiler.settings.borderStyle.width = 11
        let load = KeepFixture.report(core, "load_profile", [.string("Odd")])
        #expect(load.isSuccess)
        let width = KeepFixture.leaf(load, "/settings/border/width")
        #expect(width?.stored == true)
    }

    /// The profile leaves the icon out, so once cleared neither side
    /// holds it (#4482).
    @Test("a value set and cleared again is stored, not unknown")
    func clearedIsStored() throws {
        let core = try KeepFixture.core()
        let verb = "set_space_icon"
        let id = "/settings/space/icon/1"
        let set = KeepFixture.report(
            core,
            verb,
            [.string("1"), .string("star")]
        )
        #expect(KeepFixture.leaf(set, id)?.stored == false)
        let clear = KeepFixture.report(
            core,
            verb,
            [.string("1"), .string("")]
        )
        let leaf = try #require(KeepFixture.leaf(clear, id))
        #expect(leaf.notKeepable == nil)
        #expect(leaf.owner != .none)
        #expect(leaf.stored)
        let later = core.answer(.reporting("version", watch: [id]))
        #expect(later.changes?.watched.first?.stored == true)
        #expect(later.changes?.watched.first?.notKeepable == nil)
        // An id typed into a keep proves nothing.
        let path = try #require(KeepPointer.path(id))
        let typed = core.keepJudge(judging: [path]).verdict(of: path)
        #expect(typed?.notKeepable == .unknown)
    }

    @Test("a watched layout of a Space that is gone is settled")
    func goneSpaceLayoutIsStored() throws {
        let core = try KeepFixture.core()
        let gone = core.answer(
            .reporting("version", watch: ["/space_modes/9"])
        )
        #expect(gone.changes?.watched.first?.notKeepable == nil)
        #expect(gone.changes?.watched.first?.stored == true)
    }

    @Test("a shared value neither side holds is stored once reported")
    func clearedSharedIsStored() throws {
        let core = try KeepFixture.core()
        let path = ["shared", "gesture", "default", "tap5:control"]
        var judge = core.keepJudge(judging: [path])
        #expect(judge.verdict(of: path)?.notKeepable == .unknown)
        judge.pathsAreReported = true
        #expect(judge.verdict(of: path)?.stored == true)
    }
}
