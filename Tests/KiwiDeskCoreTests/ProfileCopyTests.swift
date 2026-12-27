import Foundation
import Testing

@testable import KiwiDeskCore

/// Tests for `KiwiCore.copyProfile(named:to:with:)` — "Save
/// copy as…" in stored-profile edit mode (#82). The copy's
/// source is the stored profile JSON plus the pending edit
/// session, never live state (`buildProfile` would snapshot
/// live tiling and drop the `modes` override).
@Suite("Profile copy (Save copy as…, #82)", .serialized)
@MainActor
struct ProfileCopyTests {

    // MARK: - Helpers

    private func makeGuiCore() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-copy-\(UUID().uuidString)"
                )
        )
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: "default",
                bindings: [
                    KeyBinding(
                        combo: "alt+h",
                        lua: "focus_left",
                        kind: .custom,
                        label: ""
                    )
                ]
            )
        ]
        // A failed sidecar write would silently flip the diff
        // base to the live seed — fail the test instead.
        try core.guiConfigStore.save(config)
        return core
    }

    /// A source profile for OTHER hardware (a monitor set that
    /// is not connected in tests), with a keybinding override.
    private func sourceProfile() -> Profile {
        Profile(
            name: "Dock",
            monitorSets: [
                MonitorSet(monitors: [
                    "LG:2560x1440", "Dell:1920x1080",
                ])
            ],
            spaces: [SpaceID("code"), SpaceID("web")],
            spaceModes: [SpaceID("code"): .stack],
            settings: TilingSettings(),
            layers: KeyLayerOverride(
                layers: [
                    KeyLayer(
                        name: "default",
                        bindings: [
                            KeyBinding(
                                combo: "alt+h",
                                lua: "OVERRIDE",
                                kind: .custom,
                                label: ""
                            )
                        ]
                    )
                ]
            )
        )
    }

    // MARK: - What the copy carries

    @Test("Copy carries its count, override, spaces; not default")
    func copyCarriesStoredState() throws {
        let core = try makeGuiCore()
        try core.profiles.save(sourceProfile())
        let edited = try core.loadGuiConfig(editing: "Dock")

        let created = try core.copyProfile(
            named: "Dock",
            to: "Dock Copy",
            with: edited
        )

        #expect(created == "Dock Copy")
        let copy = try core.profiles.read(name: "Dock Copy")
        // A set belongs to one profile, so the copy takes none
        // and waits dormant at the source's count (#1530).
        #expect(copy.isDormant)
        #expect(copy.screenCounts == [2])
        // The sparse keybinding override survives.
        #expect(copy.layers == sourceProfile().layers)
        // Spaces and modes survive.
        #expect(copy.spaces == sourceProfile().spaces)
        #expect(copy.spaceModes[SpaceID("code")] == .stack)
        // A copy takes a fresh id, so no per-Mac default (#3648).
        #expect(copy.id != sourceProfile().id)
    }

    /// Asked with no marks of a draft, as where `init.lua` owns the
    /// setup, the copy reads them off the page it is given (#4312).
    @Test("A copy leaves out what the page does, not what it put back")
    func copyReadsMarksOffThePage() throws {
        let core = try makeGuiCore()
        var source = sourceProfile()
        source.layers = KeyLayerOverride(
            layers: [],
            removed: [KeyLayer.defaultName: ["alt+h"]]
        )
        try core.profiles.save(source)
        var page = try core.loadGuiConfig(editing: "Dock")
        try core.copyProfile(named: "Dock", to: "Without", with: page)
        page.layers = try #require(core.guiConfigStore.load()).layers
        try core.copyProfile(named: "Dock", to: "With", with: page)

        let without = try core.profiles.read(name: "Without").layers
        #expect(without == source.layers)
        #expect(try core.profiles.read(name: "With").layers == nil)
    }

    @Test("Copy of the Starter ladder is not the baseline (#485)")
    func copyClearsStarterSetupFlag() throws {
        let core = try makeGuiCore()
        var starter = sourceProfile()
        starter.name = "Starter"
        starter.isStarterSetup = true
        try core.profiles.save(starter)
        let edited = try core.loadGuiConfig(editing: "Starter")

        try core.copyProfile(
            named: "Starter",
            to: "My Setup",
            with: edited
        )

        // The copy is the user's own profile — the ladder
        // baseline flag must not ride along, or an unmatched
        // monitor change would recompose the ladder over it.
        let copy = try core.profiles.read(name: "My Setup")
        #expect(!copy.isStarterSetup)
        // The source keeps the flag.
        #expect(
            try core.profiles.read(name: "Starter").isStarterSetup
        )
    }

    @Test("Pending edits land in the copy, not the source")
    func pendingEditsLandInCopy() throws {
        let core = try makeGuiCore()
        try core.profiles.save(sourceProfile())
        var edited = try core.loadGuiConfig(editing: "Dock")
        // Rebind alt+h differently in the edit session.
        let at = try #require(
            edited.layers[0].bindings.firstIndex {
                $0.combo == "alt+h"
            }
        )
        edited.layers[0].bindings[at].lua = "EDITED"

        try core.copyProfile(
            named: "Dock",
            to: "Variant",
            with: edited
        )

        let copy = try core.profiles.read(name: "Variant")
        #expect(
            copy.layers?.layers[0].bindings[0].lua == "EDITED"
        )
        // The source keeps its own override untouched.
        let source = try core.profiles.read(name: "Dock")
        #expect(
            source.layers?.layers[0].bindings[0].lua
                == "OVERRIDE"
        )
    }

    // MARK: - Invalid names fail closed

    @Test("Blank or traversal names throw; nothing written")
    func invalidNamesThrow() throws {
        let core = try makeGuiCore()
        try core.profiles.save(sourceProfile())
        let edited = try core.loadGuiConfig(editing: "Dock")
        let before = core.profiles.list()

        for bad in ["   ", "\n", "../evil", ".hidden"] {
            #expect(throws: (any Error).self) {
                try core.copyProfile(
                    named: "Dock",
                    to: bad,
                    with: edited
                )
            }
        }
        #expect(core.profiles.list() == before)
    }

    // MARK: - Non-adopting

    /// NOTE: `profiles.save` in the setup ADOPTS "Dock", so
    /// this test also covers copying while the source is the
    /// ACTIVE profile — keep the adopting save if the helper
    /// changes.
    @Test("Copy adopts nothing and touches no global file")
    func copyIsNonAdopting() throws {
        let core = try makeGuiCore()
        try core.profiles.save(sourceProfile())
        let sidecarURL = core.configDirectory
            .appendingPathComponent("gui.json")
        let sidecarBefore = try Data(contentsOf: sidecarURL)
        let currentBefore = core.profiles.currentName
        let edited = try core.loadGuiConfig(editing: "Dock")

        try core.copyProfile(
            named: "Dock",
            to: "Dock Copy",
            with: edited
        )

        #expect(core.profiles.currentName == currentBefore)
        let sidecarAfter = try Data(contentsOf: sidecarURL)
        #expect(sidecarAfter == sidecarBefore)
    }

    // MARK: - Naming

    @Test("Taken name gets the _1 suffix; result is returned")
    func collisionSuffixed() throws {
        let core = try makeGuiCore()
        try core.profiles.save(sourceProfile())
        let edited = try core.loadGuiConfig(editing: "Dock")

        // "Dock" itself is taken by the source.
        let created = try core.copyProfile(
            named: "Dock",
            to: "Dock",
            with: edited
        )

        #expect(created == "Dock_1")
        #expect(core.profiles.list().contains("Dock_1"))
        // The source is untouched.
        let source = try core.profiles.read(name: "Dock")
        #expect(source.spaces == sourceProfile().spaces)
    }
}
