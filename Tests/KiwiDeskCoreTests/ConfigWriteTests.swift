import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

@MainActor
private func makeCore() -> KiwiCore {
    let directory =
        testTemporaryDirectory
        .appendingPathComponent(
            "kiwidesk-cfg-\(UUID().uuidString)"
        )
    return makeTestCore(configDirectory: directory)
}

/// A model exercising every global + profile-scoped section.
private func richConfig() -> GuiConfig {
    var config = GuiConfig()
    config.settings.gapsGlobal = GapSetting(
        outer: Gaps.Outer(top: 4, bottom: 8, left: 12, right: 16),
        inner: Gaps.Inner(horizontal: 6, vertical: 2)
    )
    config.settings.gapsOverride[SpaceID("browser")] =
        .uniform(0)
    config.settings.minWindowSizes = MinWindowSizes(all: 250)
    config.settings.minWindowSizeOverride[SpaceID("browser")] = 200
    config.settings.bsp.splitRatioH = 0.62
    config.settings.bsp.strategy = .alternating
    config.settings.stack.masterCount = 2
    config.settings.scrolling.slotSize = .points(900)
    config.settings.grid.columns = 4
    config.settings.grid.rows = 3
    config.settings.kiwishelf.thickness = 44
    config.settings.monocle.appBar.titleCap = 7
    config.settings.mouseResize = .snapBack
    config.settings.animations.onScrolling = false
    config.settings.placementOverride[SpaceID("mail")] = .last
    config.spaces = [
        SpaceID(1), SpaceID("browser"), SpaceID("mail"),
        SpaceID("music"),
    ]
    config.spaceModes = [
        SpaceID(1): .stack, SpaceID("music"): .floating,
    ]
    config.appRules = ["spotify": SpaceID("music")]
    config.floatRules = ["Calculator", "Finder:Get Info"]
    config.ignoreRules = ["io.tailscale.ipn.macos"]
    config.profileBindings = [
        .number(2): DesktopBinding(profile: "Studio", desktop: 2)
    ]
    config.layers = [
        KeyLayer(
            name: "default",
            bindings: [
                KeyBinding(
                    combo: "alt+h",
                    lua: "KiwiDesk.focus(\"left\")",
                    kind: .navigation,
                    label: "Focus left"
                )
            ]
        ),
        KeyLayer(
            name: "resize",
            icon: "📐",
            bindings: [
                KeyBinding(
                    combo: "alt+l",
                    lua: "KiwiDesk.resize(20)",
                    kind: .custom,
                    label: "Grow"
                )
            ]
        ),
    ]
    return config
}

/// Round-trip and KiwiCore-level config tests (#55: saves go
/// to `gui.json` only; `init.lua` is hooks-only, never
/// generated). Split/detection tests live in
/// `ManagedConfigTests`.
@Suite("Config write-back", .serialized)
@MainActor
struct ConfigWriteTests {
    @Test("saveGuiConfig never touches init.lua (hooks-only)")
    func saveLeavesInitLua() throws {
        let core = makeCore()
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        let hooks = "-- my hooks file\n"
        try hooks.write(
            to: core.configURL,
            atomically: true,
            encoding: .utf8
        )

        try core.saveGuiConfig(richConfig(), keepingLiveModesExcept: [])

        let after = try String(
            contentsOf: core.configURL,
            encoding: .utf8
        )
        #expect(after == hooks)
    }

    @Test("round-trip: write, reload, live state matches")
    func roundTrip() throws {
        let core = makeCore()
        let config = richConfig()
        // The bindings have their own door (#2324); the Settings
        // Save writes its edits through it beside this one.
        try core.guiConfigStore.saveBindings(config.profileBindings)
        try core.saveGuiConfig(config, keepingLiveModesExcept: [])
        core.applyProfileScopedState(from: config)

        #expect(core.tiler.settings == config.settings)
        #expect(
            core.eventLoop.ignoreRules.matches(
                app: "io.tailscale.ipn.macos"
            )
        )
        #expect(
            core.state.workspaces[SpaceID(1)]?.mode == .stack
        )
        #expect(
            core.state.workspaces[SpaceID("music")]?.mode
                == .floating
        )
        #expect(core.state.appRules["spotify"] == SpaceID("music"))
        #expect(
            core.desktopBindings[.number(2)]?.names == ["Studio"]
        )
        #expect(core.keys.icon(for: "resize") == "📐")
        let combo = KeyCombo.parse("alt+h")
        #expect(combo != nil)
        if let combo {
            #expect(
                core.keys.bindings(for: "default")[combo] != nil
            )
        }
    }

    @Test("reopening reads back the saved model")
    func sidecarRoundTrip() throws {
        let core = makeCore()
        let config = richConfig()
        // The bindings have their own door (#2324); the Settings
        // Save writes its edits through it beside this one.
        try core.guiConfigStore.saveBindings(config.profileBindings)
        try core.saveGuiConfig(config, keepingLiveModesExcept: [])
        // The sidecar holds the globals; the profile-scoped
        // fields overlay from live state, so applying them
        // first makes the round-trip lossless.
        core.applyProfileScopedState(from: config)
        let reloaded = core.loadGuiConfig()
        #expect(reloaded == config)
    }

    @Test("deleting entries clears them on reload")
    func deletionRoundTrip() throws {
        let core = makeCore()
        let config = richConfig()
        // The bindings have their own door (#2324); the Settings
        // Save writes its edits through it beside this one.
        try core.guiConfigStore.saveBindings(config.profileBindings)
        try core.saveGuiConfig(config, keepingLiveModesExcept: [])
        core.applyProfileScopedState(from: config)
        #expect(core.state.appRules["spotify"] != nil)
        #expect(
            core.state.workspaces[SpaceID(1)]?.mode == .stack
        )

        // Save a config with all sparse entries removed.
        try core.guiConfigStore.saveBindings([:])
        try core.saveGuiConfig(GuiConfig(), keepingLiveModesExcept: [])
        core.applyProfileScopedState(from: GuiConfig())

        #expect(core.state.appRules.isEmpty)
        #expect(core.eventLoop.floatRules.rawRules.isEmpty)
        #expect(core.eventLoop.ignoreRules.rawRules.isEmpty)
        #expect(core.tiler.settings.gapsOverride.isEmpty)
        #expect(core.tiler.settings.minWindowSizeOverride.isEmpty)
        #expect(core.tiler.settings.placementOverride.isEmpty)
        #expect(core.desktopBindings.isEmpty)
        #expect(
            core.state.workspaces[SpaceID(1)]?.mode == .bsp
        )
    }

    @Test("fractional ratios survive a profile round-trip")
    func fractionalRoundTrip() throws {
        let core = makeCore()
        var config = GuiConfig()
        config.settings.bsp.splitRatioH = 1.0 / 3.0
        config.settings.bsp.splitRatioV = 1.0 / 6.0
        config.settings.stack.masterRatio = 2.0 / 7.0
        core.applyProfileScopedState(from: config)
        try core.persistProfile(named: "ratios", modes: nil)
        let saved = try core.profiles.read(name: "ratios")
        #expect(saved.settings.bsp.splitRatioH == 1.0 / 3.0)
        #expect(saved.settings.bsp.splitRatioV == 1.0 / 6.0)
        #expect(
            saved.settings.stack.masterRatio == 2.0 / 7.0
        )
    }

    @Test("adopt migrates a hand-written config into the GUI")
    func adoptIntoGui() throws {
        let core = makeCore()
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        let handwritten = """
            KiwiDesk.set_gap_global(7)
            KiwiDesk.set_mode(1, "stack")
            KiwiDesk.bind("cmd+h", function()
                KiwiDesk.focus("left")
            end)
            KiwiDesk.on("space_changed", function()
                print("space changed")
            end)
            """
        try handwritten.write(
            to: core.configURL,
            atomically: true,
            encoding: .utf8
        )
        core.loadConfig()
        #expect(core.configHasForeignCode)

        try core.adoptConfigIntoGui { _ in }

        // Now GUI-managed: no foreign code, sidecar written.
        #expect(!core.configHasForeignCode)
        #expect(core.isGuiManaged)
        #expect(core.guiConfigStore.exists)
        // Executed settings carried into the adopted state.
        #expect(core.tiler.settings.gapsGlobal.outer.top == 7)
        #expect(
            core.state.workspaces[SpaceID(1)]?.mode == .stack
        )
        let file = try String(
            contentsOf: core.configURL,
            encoding: .utf8
        )
        // Managed settings + the bind are commented out; NO
        // managed block is generated (#55).
        #expect(file.contains("-- KiwiDesk.bind(\"cmd+h\""))
        #expect(file.contains("-- KiwiDesk.set_gap_global(7)"))
        // The harmless hook stays LIVE so integrations keep
        // firing after adoption (#355) — its head line is not
        // commented.
        let hookLive = file.components(separatedBy: "\n").contains {
            let t = $0.trimmingCharacters(in: .whitespaces)
            return !t.hasPrefix("--")
                && t == "KiwiDesk.on(\"space_changed\", function()"
        }
        #expect(hookLive)
        // Keybindings are recovered from the original file into
        // gui.json (#4) and registered by the structured loader
        // — the combo is live again after adopt.
        let combo = try #require(KeyCombo.parse("cmd+h"))
        #expect(core.keys.bindings(for: "default")[combo] != nil)
    }
}
