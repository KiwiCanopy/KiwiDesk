import Foundation
import Testing

@testable import KiwiDeskCore

/// The GuiConfig global field list is hand-mirrored in four
/// places — manual `CodingKeys`/decode/encode, the GUI's
/// `globalsChanged` comparison, `guiConfigSeed`, and
/// `applyBehaviorOverrides` / `applyStructuredRules` — past the
/// AGENTS.md §5 two-mirror threshold. Swift reflection cannot
/// inspect those code paths, so the net has two layers: a
/// field-list tripwire (adding a stored property fails here
/// until every mirror site is visited) and a rebuilt-from-JSON
/// round-trip over every sidecar global (a forgotten
/// encode/decode line fails there).
@Suite("GuiConfig mirror parity")
struct GuiConfigParityTests {
    @Test("Field-list tripwire: visit every mirror site")
    func fieldTripwire() {
        // The shared primitive (ReflectionParity.swift), never
        // an inline Mirror copy — a divergent private copy can
        // silently weaken the guard (tests.md).
        let fields = fieldNames(GuiConfig())
        // Adding a field? Decide global vs profile-scoped
        // (#36), then update: CodingKeys + decode + encode
        // (GuiConfig.swift, globals only), `globalsChanged`
        // (SettingsModel+Profiles), `guiConfigSeed`,
        // `applyBehaviorOverrides` / `applyStructuredRules` /
        // `applyProfileScopedState`,
        // the round-trip below — and only then this list.
        //
        // `desktopSpaces` (#1230) deliberately skips ONE of
        // those: `copyGlobals`. It is runtime memory rather than
        // an edited setting, so counting it would light the save
        // pill on every Desktop swipe. It is stamped at the write
        // instead (`GuiConfigStore.liveDesktopSpaces`), which is
        // why no caller has to carry it, and rides `machine.json`
        // (`GuiConfig.machineLocalFields`, `MachineConfig`), and
        // so does its areas' twin `desktopAreaSpaces` (#3517).
        // `appWide` (#1741) is stamped the same way
        // (`GuiConfigStore.liveAppWide`)
        // and read by `applyStructuredConfig`; so is the shared
        // `look` (#1752, `GuiConfigStore.liveLook`), read by
        // `prepareSharedLook`. `shortcutOffer` (#2324) is the
        // top-ups' bookkeeping: undrafted, written only by them,
        // and merged upward at the write (`GuiConfigStore.save`).
        // `lineups` (#3821) is profile-scoped like `spacePins`:
        // `guiConfigSeed`, `overlayLiveProfileState` and
        // `applyProfileScopedState` carry it, and it stays
        // undrafted until its Settings card, the live Save taking
        // live's copy.
        #expect(
            fields == [
                "format", "settings", "spaces", "spaceModes",
                "appRules", "titledAppRules", "spacePins",
                "lineups", "fallbackSpace", "floatRules", "ignoreRules",
                "profileBindings", "desktopSpaces",
                "desktopAreaSpaces", "layers",
                "scrollGesture", "gesture",
                "appWide", "look",
                "spaceHistory",
                "modeCycle", "focusWrap",
                "floatAutomatically", "tileRules",
                "shortcutBase", "shortcutOffer",
            ]
        )
    }

    /// Through the store, which composes `machine.json`'s leaves
    /// in (#2324), so a field dropped from either file reds here.
    @Test("Every sidecar global round-trips non-default")
    func globalsRoundTrip() throws {
        let dir =
            testTemporaryDirectory
            .appendingPathComponent("kiwi-parity-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = GuiConfigStore(
            directory: dir,
            machine: dir.appendingPathComponent("machine")
        )
        var config = GuiConfig()
        config.spaces = [SpaceID("a"), SpaceID("b")]
        config.appRules = ["Mail": SpaceID("a")]
        config.floatRules = ["Calculator"]
        config.ignoreRules = ["io.tailscale.ipn.macos"]
        config.profileBindings = [
            .number(2): DesktopBinding(
                profile: "Studio",
                desktop: 2
            )
        ]
        config.desktopSpaces = [
            .identity(DesktopIdentity(raw: "RT-STAMP")):
                SpaceID("b")
        ]
        var wide = AppWideSettings()
        wide.refusalSound = true
        wide.quitGridTargetDepth = 3
        config.appWide = wide
        var shared = TilingSettings()
        shared.kiwishelf.fillColor = "#123456"
        config.look = LookBody(of: shared)
        // Every field off its default: the base's coding is
        // hand-listed, so a field left default is one unwatched.
        config.scrollGesture = ScrollGestureBase(
            naturalTrackpad: .off,
            naturalMouse: .off,
            longSwipes: true,
            stepLength: 25
        )
        config.gesture = LayerGestures(
            defaultLayer: GestureMap([
                GestureKey(.tap3): .unbound,
                GestureKey(.swipe3, [.control, .option]): .bound(
                    .family(.focus)
                ),
                GestureKey(.hoverMove, [.option, .command]): .bound(
                    .grab(.move)
                ),
            ])
        )
        config.spaceHistory = .allScreens
        config.modeCycle = [.grid, .monocle]
        config.focusWrap = .off
        config.floatAutomatically = false
        config.tileRules = ["com.valvesoftware.steam"]
        config.shortcutBase = .hyper
        config.shortcutOffer = ShortcutOffer(desktop: 4, generation: 2)
        config.layers = [
            KeyLayer(
                name: "default",
                bindings: [
                    KeyBinding(
                        combo: "alt+h",
                        lua: "-- noop",
                        kind: .custom,
                        label: "t"
                    )
                ]
            )
        ]
        try store.saveIncludingBindings(config)
        let back = try #require(store.load())
        #expect(back.format == config.format)
        #expect(back.spaces == config.spaces)
        #expect(back.appRules == config.appRules)
        #expect(back.floatRules == config.floatRules)
        #expect(back.ignoreRules == config.ignoreRules)
        #expect(back.profileBindings == config.profileBindings)
        #expect(back.desktopSpaces == config.desktopSpaces)
        #expect(back.layers == config.layers)
        #expect(back.appWide == config.appWide)
        #expect(back.look == config.look)
        #expect(back.scrollGesture == config.scrollGesture)
        #expect(back.gesture == config.gesture)
        #expect(back.spaceHistory == config.spaceHistory)
        #expect(back.modeCycle == config.modeCycle)
        #expect(back.focusWrap == config.focusWrap)
        #expect(back.floatAutomatically == config.floatAutomatically)
        #expect(back.tileRules == config.tileRules)
        #expect(back.shortcutBase == config.shortcutBase)
        #expect(back.shortcutOffer == config.shortcutOffer)
        // Profile-scoped fields deliberately do NOT ride the
        // sidecar (#36) — they come back default.
        #expect(back.settings == TilingSettings())
        #expect(back.spaceModes.isEmpty)
        #expect(back.spacePins.isEmpty)
        #expect(back.fallbackSpace == nil)
    }
}
