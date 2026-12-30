import Foundation
import Testing

@testable import KiwiDeskCore

/// `look.set_shared` and `look.apply`'s `keep_colors` (#4368).
@Suite("look.set_shared and keep_colors (#4368)")
@MainActor
struct LookSharedCommandTests {
    private let odd = "#0A0B0C"

    /// "Work" live on the shared look, "Odd" keeping its own.
    private func core(gui: Bool = true) throws -> KiwiCore {
        let core = try KeepFixture.core(gui: gui)
        var profile = KeepFixture.profile("Odd", look: .own)
        profile.settings.kiwishelf.fillColor = odd
        try core.profiles.save(profile)
        if gui { KeepFixture.load("Work", core) }
        return core
    }

    private func set(
        _ core: KiwiCore,
        _ args: JSONValue...
    ) -> CommandResponse {
        core.execute(KiwiCore.setLookSharedCommand, args: args)
    }

    @Test("sharing takes the shared look and tells Settings")
    func sharesTheSharedLook() throws {
        let core = try core()
        var heard: [ProfilesChange] = []
        core.settingsLink.onProfilesChanged = { heard.append($0) }
        #expect(set(core, .string("Odd"), .bool(true)).isSuccess)
        #expect(core.lookReach()["Odd"] == true)
        #expect(core.sharedLook?.colors["kiwishelf.fill_color"] != odd)
        #expect(heard == [.listed])
        // Already so: nothing is written or told again.
        #expect(set(core, .string("Odd"), .bool(true)).isSuccess)
        #expect(heard == [.listed])
    }

    @Test("keep profile makes its look every follower's")
    func sharesTheProfilesLook() throws {
        let core = try core()
        let reply = set(
            core,
            .string("Odd"),
            .bool(true),
            .string("profile")
        )
        #expect(reply.isSuccess, "\(reply.error ?? "")")
        #expect(core.lookReach()["Odd"] == true)
        #expect(core.sharedLook?.colors["kiwishelf.fill_color"] == odd)
        // Work follows it, on screen too.
        #expect(core.tiler.settings.kiwishelf.fillColor == odd)
    }

    @Test("off keeps the look the profile wears as its own")
    func ownsItsLook() throws {
        let core = try core()
        let fill = core.tiler.settings.kiwishelf.fillColor
        #expect(set(core, .string("Work"), .bool(false)).isSuccess)
        let work = try core.profiles.read(name: "Work")
        #expect(work.look == .own)
        #expect(work.settings.kiwishelf.fillColor == fill)
    }

    @Test("unsaved edits, unkept changes and init.lua hold the switch")
    func held() throws {
        let core = try core()
        core.settingsLink.isDraftDirty = { true }
        #expect(
            set(core, .string("Odd"), .bool(true)).error
                == KiwiCore.unsavedDraft
        )
        core.settingsLink.isDraftDirty = { false }
        #expect(
            core.execute("border.set_width", args: [.number(9)]).isSuccess
        )
        #expect(
            set(core, .string("Odd"), .bool(true)).error?
                .contains("keep_settings") == true
        )
        #expect(core.lookReach()["Odd"] == false)
        let lua = try self.core(gui: false)
        #expect(
            set(lua, .string("Odd"), .bool(true)).error
                == "init.lua owns the settings; edit it instead"
        )
    }

    @Test("a call that names no switch is refused")
    func refusals() throws {
        let core = try core()
        #expect(
            set(core, .string("Gone"), .bool(true)).error
                == "unknown profile: Gone"
        )
        #expect(set(core, .string("Odd")).error == "expected boolean")
        #expect(
            set(core, .string("Odd"), .bool(true), .string("mine")).error
                == "expected shared|profile"
        )
        #expect(
            !set(core, .string("Work"), .bool(false), .string("shared"))
                .isSuccess
        )
        #expect(core.lookReach() == ["Work": true, "Odd": false])
    }

    @Test("a look worn with keep_colors changes no colour")
    func keepsColors() throws {
        let core = try core()
        core.tiler.settings.kiwishelf.fillColor = odd
        let colors = ColorPaletteKeys.extract(from: core.tiler.settings)
        let look = try #require(
            core.bundledLooks.first {
                $0.name != LookCatalog.defaultName
                    && !$0.isApplied(to: core.tiler.settings)
            }
        )
        #expect(
            core.execute(
                "look.apply",
                args: [.string(look.name), .string("maybe")]
            ).error == "expected boolean"
        )
        #expect(
            core.execute(
                "look.apply",
                args: [.string(look.name), .bool(true)]
            ).isSuccess
        )
        #expect(
            ColorPaletteKeys.extract(from: core.tiler.settings) == colors
        )
        #expect(core.tiler.settings.lookOrigin?.name == look.name)
        #expect(
            core.execute("look.apply", args: [.string(look.name)])
                .isSuccess
        )
        #expect(
            ColorPaletteKeys.extract(from: core.tiler.settings) != colors
        )
    }

    /// A `look.set_*` line does nothing in `init.lua`, so it takes the
    /// settings from no one.
    @Test("the two verbs own no config")
    func ownsNoConfig() {
        for verb in ["look.set_wallpaper", "look.set_shared"] {
            #expect(!ManagedConfig.lineHasSettingVerb("\(verb)('A')"))
            #expect(APIReference.entry(named: verb)?.channel == .cli)
            #expect(APIReference.destructive.contains(verb))
        }
        #expect(ManagedConfig.lineHasSettingVerb("border.set_width(2)"))
    }
}
