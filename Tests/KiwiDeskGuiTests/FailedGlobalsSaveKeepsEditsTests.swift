import CoreGraphics
import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Save whose `gui.json` or `bindings.json` takes no write keeps
/// the global edits unsaved, though the profile beside them landed
/// (#4077).
@Suite("A failed globals write keeps the edits (#4077)", .serialized)
@MainActor
struct FailedGlobalsSaveKeepsEditsTests {
    private static let ignored = ["com.example.ignored"]
    private static let spaces = ["1", "2", "3"].map { SpaceID($0) }

    private func makeModel() throws -> SettingsModel {
        let core = makeTestCore()
        core.onLog = { _ in }
        // One pinned screen: a bound profile loads only where its
        // screen count fits.
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(1),
                name: "A",
                frame: CGRect(x: 0, y: 0, width: 100, height: 100)
            )
        )
        var config = GuiConfig()
        config.spaces = Self.spaces
        try core.guiConfigStore.save(config)
        try core.guiConfigStore.saveBindings([
            .number(1): DesktopBinding(profile: "Desk", desktop: 1),
            .number(3): DesktopBinding(profile: "Desk", desktop: 3),
        ])
        try core.profiles.save(
            Profile(
                name: "Desk",
                monitorSets: [MonitorSet(monitors: ["A:100x100"])],
                spaces: Self.spaces,
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        let model = makeTestModel(core: core)
        model.reload()
        #expect(!model.isDirty)
        return model
    }

    private func lock(_ url: URL, _ locked: Bool) throws {
        try FileManager.default.setAttributes(
            [.immutable: locked],
            ofItemAtPath: url.path
        )
    }

    @Test("gui.json refuses; the retry lands them")
    func sidecarRefuses() throws {
        let model = try makeModel()
        let core = model.core
        let url = core.guiConfigStore.url
        let gap = model.config.settings.gapsGlobal.outer.top + 3
        model.config.settings.gapsGlobal.outer.top = gap
        model.config.ignoreRules = Self.ignored
        model.config.scrollGesture.stepLength += 0.25
        let step = model.config.scrollGesture.stepLength
        try lock(url, true)
        defer { try? lock(url, false) }

        model.updateActiveProfile()

        #expect(model.profileWarning != nil)
        #expect(model.isDirty)
        #expect(model.config.ignoreRules == Self.ignored)
        #expect(model.config.scrollGesture.stepLength == step)
        // The profile landed, so its half is clean.
        let stored = try core.profiles.read(name: "Desk")
        #expect(stored.settings.gapsGlobal.outer.top == gap)
        #expect(model.cleanConfig.settings.gapsGlobal.outer.top == gap)

        try lock(url, false)
        model.updateActiveProfile()

        #expect(!model.isDirty)
        let saved = core.guiConfigStore.load()
        #expect(saved?.ignoreRules == Self.ignored)
        #expect(saved?.scrollGesture.stepLength == step)
    }

    /// The edits alone go back: a row dropped stays dropped, and the
    /// untouched one is the store's.
    @Test("bindings.json refuses; the binding edits stay")
    func bindingsRefuse() throws {
        let model = try makeModel()
        let url = model.core.guiConfigStore.bindingsFile.url
        model.config.profileBindings[.number(1)] = nil
        model.config.profileBindings[.number(2)] =
            DesktopBinding(profile: "Desk", desktop: 2)
        model.config.ignoreRules = Self.ignored
        // Core rewrites an untouched row under the draft.
        let store = model.core.guiConfigStore
        var rows = store.bindingsFile.load().profileBindings
        rows[.number(3)] = DesktopBinding(profile: "Late", desktop: 3)
        try store.saveBindings(rows)
        try lock(url, true)
        defer { try? lock(url, false) }

        model.updateActiveProfile()

        #expect(model.isDirty)
        #expect(
            model.config.profileBindings[.number(3)]?.names == ["Late"]
        )
        #expect(model.config.ignoreRules == Self.ignored)
        #expect(model.config.profileBindings[.number(1)] == nil)
        #expect(model.config.profileBindings[.number(2)] != nil)
        #expect(model.cleanConfig.profileBindings[.number(1)] != nil)
    }

    /// The rule write lands the moved rows in `gui.json`; the binding
    /// refusal then stops the write that carries the other globals.
    @Test("moved shortcut rows land with their base")
    func rowsLandWithTheirBase() throws {
        let model = try makeModel()
        let store = model.core.guiConfigStore
        var config = try #require(store.load())
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [1, 2].compactMap {
                    DefaultKeybindings.desktopRow($0, base: .standard)
                }
            )
        ]
        try store.save(config)
        model.reload()
        model.setShortcutBase(.hyper)
        let rows = model.config.layers[0].bindings.map(\.combo)
        try #require(rows.allSatisfy { $0.hasPrefix("hyper") })
        model.config.profileBindings[.number(2)] =
            DesktopBinding(profile: "Desk", desktop: 2)
        let url = store.bindingsFile.url
        try lock(url, true)
        defer { try? lock(url, false) }

        model.updateActiveProfile()

        #expect(model.isDirty)
        let stored = try #require(store.load())
        #expect(stored.layers[0].bindings.map(\.combo) == rows)
        #expect(stored.shortcutBase == .hyper)

        try lock(url, false)
        model.updateActiveProfile()

        #expect(!model.isDirty)
        let after = try #require(store.load())
        #expect(after.shortcutBase == .hyper)
        #expect(after.layers[0].bindings.map(\.combo) == rows)
    }

    /// No shared row moves, only the profile's "off" mark on a default
    /// gesture. A retry over the old base would move it twice.
    @Test("a base that moves no shared row lands before the refusal")
    func baseLandsAlone() throws {
        let model = try makeModel()
        let core = model.core
        func off(_ chord: ScrollChord) -> LayerGestures {
            var map = GestureMap()
            map[GestureKey(.drag, chord)] = .unbound
            return LayerGestures(defaultLayer: map)
        }
        var desk = try core.profiles.read(name: "Desk")
        desk.gesture = off([.control, .option])
        try core.profiles.write(desk)
        core.loadConfig()
        model.reload()
        model.setShortcutBase(.hyper)
        model.config.profileBindings[.number(2)] =
            DesktopBinding(profile: "Desk", desktop: 2)
        let url = core.guiConfigStore.bindingsFile.url
        try lock(url, true)
        defer { try? lock(url, false) }

        model.updateActiveProfile()

        #expect(model.isDirty)
        #expect(core.guiConfigStore.load()?.shortcutBase == .hyper)
        #expect(try core.profiles.read(name: "Desk").gesture == off([.hyper]))

        try lock(url, false)
        model.updateActiveProfile()

        #expect(!model.isDirty)
        #expect(try core.profiles.read(name: "Desk").gesture == off([.hyper]))
    }

    /// The same file refuses the shared rule first, which stops the
    /// Save with both edits kept.
    @Test("gui.json refuses a shared rule and a global together")
    func bothHalvesStay() throws {
        let model = try makeModel()
        let url = model.core.guiConfigStore.url
        model.config.appRules["mail"] = SpaceID("2")
        model.config.ignoreRules = Self.ignored
        try lock(url, true)
        defer { try? lock(url, false) }

        model.updateActiveProfile()

        #expect(model.isDirty)
        #expect(model.config.appRules["mail"] == SpaceID("2"))
        #expect(model.config.ignoreRules == Self.ignored)

        try lock(url, false)
        model.updateActiveProfile()

        #expect(!model.isDirty)
        let saved = model.core.guiConfigStore.load()
        #expect(saved?.appRules["mail"] == SpaceID("2"))
        #expect(saved?.ignoreRules == Self.ignored)
    }

    /// `gui.json`'s Space list is Core's mirror of live, never an
    /// unsaved edit: the next Save repairs it.
    @Test("a deleted Space is saved, and the list catches up")
    func spaceListCatchesUp() throws {
        let model = try makeModel()
        let store = model.core.guiConfigStore
        let kept = Array(Self.spaces.prefix(2))
        model.config.spaces = kept
        try lock(store.url, true)
        defer { try? lock(store.url, false) }

        model.updateActiveProfile()

        #expect(model.profileWarning != nil)
        #expect(!model.isDirty)
        #expect(model.config.spaces == kept)
        #expect(model.cleanConfig.spaces == kept)
        #expect(store.load()?.spaces == Self.spaces)

        try lock(store.url, false)
        model.config.settings.gapsGlobal.outer.top += 3
        model.updateActiveProfile()

        #expect(!model.isDirty)
        #expect(store.load()?.spaces == kept)
    }

    /// The binding lands and loads "Bound"; then `gui.json` refuses.
    @Test("a page a landed binding moved keeps its own rules")
    func movedPageKeepsItsRules() throws {
        let model = try makeModel()
        let core = model.core
        let own = AppRuleOverride(rules: ["chat": SpaceID("1")])
        for name in ["Bound", "Desk"] {
            let screen = name == "Desk" ? "A:100x100" : "B:100x100"
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [screen])],
                spaces: Self.spaces,
                spaceModes: [:],
                settings: TilingSettings()
            )
            profile.appRules = name == "Desk" ? own : nil
            try core.profiles.write(profile)
        }
        let desktop = DesktopSnapshot(
            authority: 1,
            mainUUID: "UUID-A",
            mainCurrentSpace: 11,
            currentSpaces: ["UUID-A": 11],
            spaces: [
                NativeSpace(id: 11, displayUUID: "UUID-A", isCurrent: true)
            ]
        )
        core.desktopMemory.readDesktops = { desktop }
        core.loadConfig()
        model.reload()
        try #require(core.profiles.currentName == "Desk")
        try #require(model.config.appRules["chat"] != nil)
        model.config.profileBindings[.number(1)] =
            DesktopBinding(profile: "Bound", desktop: 1)
        model.config.ignoreRules = Self.ignored
        let url = core.guiConfigStore.url
        try lock(url, true)
        defer { try? lock(url, false) }

        model.updateActiveProfile()

        try #require(core.profiles.currentName == "Bound")
        #expect(model.config.ignoreRules == Self.ignored)
        #expect(model.config.appRules["chat"] == nil)

        try lock(url, false)
        model.updateActiveProfile()

        #expect(!model.isDirty)
        #expect(core.guiConfigStore.load()?.ignoreRules == Self.ignored)
        #expect(core.guiConfigStore.load()?.appRules["chat"] == nil)
        #expect(try core.profiles.read(name: "Bound").appRules == nil)
    }

    @Test("a stored page's binding edit stays")
    func storedPageBindingStays() throws {
        let model = try makeModel()
        let core = model.core
        var away = try core.profiles.read(name: "Desk")
        away.name = "Away"
        away.id = .fresh()
        try core.profiles.write(away)
        model.reload()
        model.selectEditTarget("Away")
        #expect(model.editingStoredProfile)
        let file = core.guiConfigStore.bindingsFile
        model.config.profileBindings[.number(2)] =
            DesktopBinding(profile: "Away", desktop: 2)
        try lock(file.url, true)
        defer { try? lock(file.url, false) }

        model.saveEditedProfile()

        #expect(model.profileWarning != nil)
        #expect(model.isDirty)
        let row = try #require(model.config.profileBindings[.number(2)])
        #expect(model.bindingReadings[row] != nil)

        try lock(file.url, false)
        model.saveEditedProfile()

        #expect(!model.isDirty)
        #expect(file.load().profileBindings[.number(2)] != nil)
    }
}
