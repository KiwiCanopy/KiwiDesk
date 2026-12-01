import Foundation
import Testing

@testable import KiwiDeskCore

@MainActor
private func makeCore() -> KiwiCore {
    makeTestCore(
        configDirectory:
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwi-rename-\(UUID().uuidString)"
            )
    )
}

@MainActor
private func save(_ core: KiwiCore, _ name: String) {
    core.execute("save_profile", args: [.string(name)])
}

/// Pins `ProfileManager.rename` + the `KiwiCore` facade. The
/// case tests assume a case-insensitive volume (default APFS —
/// dev machines and CI); on a case-sensitive volume the
/// collision check naturally relaxes with the filesystem.
@Suite("Profile rename", .serialized)
@MainActor
struct ProfileRenameTests {
    @Test("rename moves the file and carries the adopted name")
    func basicRename() throws {
        let core = makeCore()
        save(core, "desk")
        let declared = core.currentDeclaredSpaces()
        try core.renameProfile(from: "desk", to: "studio")
        #expect(core.profiles.list() == ["studio"])
        #expect(core.profiles.currentName == "studio")
        // The name and the declared Spaces are ONE value, so a
        // rename moves the name and keeps the Spaces — it cannot
        // drop them or leave the old name answering (#1245).
        #expect(core.currentDeclaredSpaces() == declared)
        #expect(declared != nil)
    }

    @Test("case-only rename keeps the profile")
    func caseOnly() throws {
        let core = makeCore()
        save(core, "work")
        try core.renameProfile(from: "work", to: "Work")
        #expect(core.profiles.list() == ["Work"])
        let renamed = try core.profiles.read(name: "Work")
        #expect(renamed.name == "Work")
    }

    @Test("rename onto an existing profile is rejected")
    func collision() throws {
        let core = makeCore()
        save(core, "a")
        save(core, "b")
        #expect(throws: ProfileError.self) {
            try core.renameProfile(from: "a", to: "b")
        }
        #expect(core.profiles.list() == ["a", "b"])
    }

    @Test("case-variant collision is rejected, not clobbered")
    func caseVariantCollision() throws {
        let core = makeCore()
        save(core, "A")
        save(core, "B")
        #expect(throws: ProfileError.self) {
            try core.renameProfile(from: "A", to: "b")
        }
        #expect(core.profiles.list() == ["A", "B"])
    }

    @Test("same-name rename is a no-op")
    func sameName() throws {
        let core = makeCore()
        save(core, "desk")
        try core.renameProfile(from: "desk", to: "desk")
        #expect(core.profiles.list() == ["desk"])
        #expect(core.profiles.currentName == "desk")
    }

    /// The suite's bindings, spelled the way it reads them:
    /// filed under each Desktop's number and labelled with it.
    private func bound(
        _ pairs: (Int, String)...
    ) -> [DesktopKey: DesktopBinding] {
        Dictionary(
            uniqueKeysWithValues: pairs.map {
                (
                    DesktopKey.number($0.0),
                    DesktopBinding(profile: $0.1, desktop: $0.0)
                )
            }
        )
    }

    @Test("rename chases native-Space bindings")
    func bindingChase() throws {
        let core = makeCore()
        save(core, "desk")
        core.desktopBindings = bound((2, "desk"), (3, "other"))
        try core.renameProfile(from: "desk", to: "studio")
        #expect(
            core.desktopBindings.mapValues(\.names)
                == bound((2, "studio"), (3, "other")).mapValues(\.names)
        )
    }

    @Test("rename follows the sidecar's binding lines")
    func sidecarFollow() throws {
        let core = makeCore()
        save(core, "desk")
        var config = GuiConfig()
        config.profileBindings = bound((2, "desk"))
        try core.guiConfigStore.saveIncludingBindings(config)
        core.desktopBindings = bound((2, "desk"))
        try core.renameProfile(from: "desk", to: "studio")
        #expect(
            core.guiConfigStore.load()?.profileBindings
                .mapValues(\.names) == bound((2, "studio")).mapValues(\.names)
        )
    }

    @Test("rename never creates a sidecar")
    func noSidecarCreated() throws {
        let core = makeCore()
        save(core, "desk")
        core.desktopBindings = bound((2, "desk"))
        try core.renameProfile(from: "desk", to: "studio")
        #expect(!core.guiConfigStore.exists)
    }

    @Test("hybrid: Lua-only bindings never enter the sidecar")
    func hybridSidecarStaysSparse() throws {
        let core = makeCore()
        save(core, "desk")
        var config = GuiConfig()
        config.profileBindings = bound((2, "desk"))
        try core.guiConfigStore.saveIncludingBindings(config)
        // Space 3 exists only in the runtime map, as if
        // init.lua registered it — the follow must not
        // materialize it into gui.json.
        core.desktopBindings = bound((2, "desk"), (3, "luaOnly"))
        try core.renameProfile(from: "desk", to: "studio")
        #expect(
            core.guiConfigStore.load()?.profileBindings
                .mapValues(\.names) == bound((2, "studio")).mapValues(\.names)
        )
        // The runtime map follows the edited key alone (#2324).
        #expect(core.desktopBindings[.number(3)]?.names == ["luaOnly"])
    }

    /// In a hybrid config the runtime map is init.lua's: a rename
    /// rewrites the stored file and never pours it over Lua's map.
    @Test("hybrid: the runtime map stays init.lua's")
    func hybridRuntimeStaysLua() throws {
        let core = makeCore()
        save(core, "desk")
        var config = GuiConfig()
        config.profileBindings = bound((2, "desk"))
        try core.guiConfigStore.saveIncludingBindings(config)
        try #"KiwiDesk.bind_profile_to_desktop(2, "lua")"#.write(
            to: core.configURL,
            atomically: true,
            encoding: .utf8
        )
        #expect(!core.isGuiManaged)
        // Lua's own record names a second profile the stored one
        // does not: pouring the stored record over it loses it.
        core.desktopBindings = [
            .number(2): DesktopBinding(profiles: ["desk", "lua"], desktop: 2)
        ]
        try core.renameProfile(from: "desk", to: "studio")
        #expect(
            core.desktopBindings[.number(2)]?.names == ["studio", "lua"]
        )
    }

    @Test("rename to an invalid name throws before the move")
    func invalidTargetName() throws {
        let core = makeCore()
        save(core, "desk")
        #expect(throws: ProfileError.self) {
            try core.renameProfile(from: "desk", to: "a/b")
        }
        #expect(core.profiles.list() == ["desk"])
        #expect(core.profiles.currentName == "desk")
    }

    @Test("rename of a missing profile throws")
    func missingSource() throws {
        let core = makeCore()
        // The exact error is the read layer's (file missing);
        // what this pins is throw-not-crash and no side
        // effects.
        #expect(throws: (any Error).self) {
            try core.renameProfile(
                from: "ghost",
                to: "studio"
            )
        }
        #expect(core.profiles.list().isEmpty)
    }

    @Test("an unrelated sidecar is not rewritten")
    func unrelatedSidecarUntouched() throws {
        let core = makeCore()
        save(core, "desk")
        var config = GuiConfig()
        config.profileBindings = bound((2, "other"))
        // Marker: a follow-up save would overwrite the
        // stored spaces with the live list.
        config.spaces = [SpaceID("zed")]
        try core.guiConfigStore.saveIncludingBindings(config)
        core.desktopBindings = bound((2, "other"))
        try core.renameProfile(from: "desk", to: "studio")
        let sidecar = core.guiConfigStore.load()
        #expect(sidecar?.profileBindings == bound((2, "other")))
        #expect(sidecar?.spaces == [SpaceID("zed")])
    }
}
