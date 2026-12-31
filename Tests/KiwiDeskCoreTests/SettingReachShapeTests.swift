import Foundation
import Testing

@testable import KiwiDeskCore

/// Where the `reach` argument may stand and which commands take it
/// (#4424), and that `keep_settings` writes a profile's own value to
/// that profile alone.
@Suite("Setting reach: shape and keep (#4424)", .serialized)
@MainActor
struct SettingReachShapeTests {
    private func keep(_ core: KiwiCore, _ response: CommandResponse) {
        core.execute(
            KiwiCore.keepSettingsCommand,
            args: (response.changes?.touched ?? []).map { .string($0.id) }
        )
    }

    @Test("a gesture's layer may be called shared")
    func layerNamedShared() throws {
        let core = try KeepFixture.core()
        let tap = GestureKey(.tap5)
        let unbind: [JSONValue] = [.string("tap5"), .string("")]
        #expect(
            core.execute("gesture.unbind", args: unbind + [.string("shared")])
                .isSuccess
        )
        let own = core.mouse.gestures.profileOverride
        #expect(own?["shared"][tap] == .unbound)
        #expect(own?["default"][tap] == nil)
        #expect(
            core.execute(
                "gesture.unbind",
                args: unbind + [.string("shared"), .string("shared")]
            ).isSuccess
        )
        #expect(core.mouse.gestures.base["shared"][tap] == .unbound)
    }

    @Test("Natural scrolling takes the reach in the input's place")
    func reachInTheInputsPlace() throws {
        let core = try KeepFixture.core()
        let verb = "scroll_gesture.set_natural_scrolling"
        core.execute(verb, args: [.bool(false), .string("shared")])
        #expect(core.mouse.scroll.profileOverride?.naturalMouse == nil)
        #expect(core.mouse.scroll.base.naturalMouse == .off)
        #expect(core.mouse.scroll.base.naturalTrackpad == .off)
        // One input held by the profile: the other still changes now.
        core.execute(verb, args: [.bool(true), .string("mouse")])
        let both = core.execute(
            verb,
            args: [.bool(true), .string("shared")]
        )
        #expect(both.data?.objectValue?["in_effect"] == .bool(true))
        let held = core.execute(
            verb,
            args: [.bool(false), .string("mouse"), .string("shared")]
        )
        #expect(held.data?.objectValue?["in_effect"] == .bool(false))
        // Naming one input leaves the other alone.
        core.execute(verb, args: [.bool(false), .string("trackpad")])
        let own = core.mouse.scroll.profileOverride
        #expect(own?.naturalTrackpad == .off)
        #expect(own?.naturalMouse == .on)
    }

    @Test("the list form of set_mode_cycle takes a reach")
    func modeCycleList() throws {
        let core = try KeepFixture.core()
        let list = JSONValue.array([.string("grid"), .string("track")])
        core.execute("set_mode_cycle", args: [list, .string("shared")])
        #expect(core.modeCycle.base == [.grid, .track])
        #expect(core.modeCycle.profileOverride == nil)
        core.execute("set_mode_cycle", args: [list, .null])
        #expect(core.modeCycle.profileOverride == [.grid, .track])
    }

    @Test("the step length has no value per profile")
    func stepLengthIsShared() throws {
        let core = try KeepFixture.core()
        let response = core.execute(
            "scroll_gesture.set_step_length",
            args: [.number(14)]
        )
        #expect(response.data?.objectValue?["reach"] == .string("shared"))
        #expect(core.mouse.scroll.base.stepLength == 14)
        #expect(core.mouse.scroll.profileOverride?.longSwipes == nil)
    }

    @Test("the roster is the records with a reach argument")
    func rosterMatchesRecords() {
        let records = APIReference.groups.flatMap(\.entries).filter {
            // Another vocabulary, as `EditReach`'s, is no slot's.
            $0.record.arguments.contains {
                guard $0.name == "reach", case .choice(let words) = $0.kind
                else { return false }
                return words.values
                    == SettingReach.allCases.map(\.rawValue)
            }
        }
        #expect(
            Set(records.map(\.qualifiedName)) == Set(SettingReach.slots.keys)
        )
        for entry in records {
            #expect(entry.record.arguments.last?.name == "reach")
            #expect(entry.record.arguments.last?.isOptional == true)
        }
    }

    /// Every family a profile may keep for itself answers which verb
    /// takes the reach, or why none does.
    @Test("each family with a profile value has its verb")
    func familiesHaveVerbs() throws {
        let verbs: [String: [String]] = [
            "gestures": [
                "gesture.bind", "gesture.unbind", "gesture.restore_defaults",
            ],
            "scrollGestures": [
                "scroll_gesture.set_natural_scrolling",
                "scroll_gesture.set_long_swipes",
            ],
            "modeCycle": ["set_mode_cycle"],
            "spaceHistory": ["set_space_history"],
            "focusWrap": ["set_focus_wrap"],
            "floatAutomatically": ["set_float_automatically"],
            "tilingOffHides": [
                "tiling.set_off_hides_borders",
                "tiling.set_off_hides_bars",
            ],
        ]
        // Rules are lists, and the start has a verb per level:
        // `set_tiling_start_global` beside `tiling.set_start`.
        let without: Set<String> = [
            "appRules", "titledAppRules", "floatRules", "tileRules",
            "tilingStart",
        ]
        let core = try KeepFixture.core()
        let snapshot = try #require(core.ruleReachSnapshot())
        let families = Mirror(reflecting: snapshot).children.filter {
            String(describing: type(of: $0.value))
                .hasPrefix("RuleReachTable<")
        }.compactMap(\.label)
        #expect(!families.isEmpty)
        #expect(Set(families) == Set(verbs.keys).union(without))
        #expect(
            Set(verbs.values.joined()) == Set(SettingReach.slots.keys)
        )
    }

    @Test("a kept own value lands in the profile alone")
    func keepWritesTheProfile() throws {
        let core = try KeepFixture.core()
        let wrap = KeepFixture.report(
            core,
            "set_focus_wrap",
            [.string("off")]
        )
        let leaf = try #require(KeepFixture.leaf(wrap, "/focus_wrap"))
        #expect(leaf.owner != .sharedRules)
        keep(core, wrap)
        let float = KeepFixture.report(
            core,
            "set_float_automatically",
            [.bool(false)]
        )
        keep(core, float)
        let bars = KeepFixture.report(
            core,
            "tiling.set_off_hides_bars",
            [.bool(true)]
        )
        #expect(KeepFixture.leaf(bars, "/settings/tiling") != nil)
        keep(core, bars)
        let work = try core.profiles.read(name: "Work")
        #expect(work.focusWrap == .off)
        #expect(work.floatAutomatically == false)
        #expect(work.settings.tiling.offHidesBars == true)
        let base = try #require(core.guiConfigStore.load())
        #expect(base.focusWrap == .allScreens)
        #expect(base.floatAutomatically)
    }

    @Test("a config load drops the live profile's ticks")
    func loadDropsTheTicks() throws {
        let core = try KeepFixture.core(gui: false)
        core.tiler.settings.tiling.offHidesBorders = true
        core.tiler.settings.tiling.offHidesBars = true
        // Lua-owned, or the load seeds a profile whose apply replaces
        // the settings whole.
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        try "KiwiDesk.set_resize_step(50)\n".write(
            to: core.configURL,
            atomically: true,
            encoding: .utf8
        )
        core.loadConfig()
        #expect(core.profiles.currentName == nil)
        #expect(core.profiles.currentStandard == nil)
        #expect(core.tiler.settings.tiling.offHidesBorders == nil)
        #expect(core.tiler.settings.tiling.offHidesBars == nil)
    }

    @Test("a null in the layer's place still leaves room for the reach")
    func nullLayer() throws {
        let core = try KeepFixture.core()
        core.execute(
            "gesture.bind",
            args: [
                .string("tap5"), .string(""),
                .string("KiwiDesk.cycle_mode()"), .null,
                .string("shared"),
            ]
        )
        let tap = GestureKey(.tap5)
        #expect(core.mouse.gestures.base["default"][tap] != nil)
        #expect(core.mouse.gestures.profileOverride?["default"][tap] == nil)
    }

    @Test("a shortcut's call takes the reach where the command does")
    func shortcutCall() {
        func lua(_ name: String, _ args: [JSONValue]) -> String? {
            try? ShortcutCall.lua(name, args).get()
        }
        #expect(
            lua("set_focus_wrap", [.string("off"), .string("shared")])
                == "KiwiDesk.set_focus_wrap(\"off\", \"shared\")"
        )
        #expect(
            lua(
                "scroll_gesture.set_natural_scrolling",
                [.bool(true), .string("shared")]
            ) == "scroll_gesture.set_natural_scrolling(true, \"shared\")"
        )
        #expect(
            lua(
                "set_mode_cycle",
                [.string("bsp"), .string("grid"), .string("profile")]
            ) == "KiwiDesk.set_mode_cycle(\"bsp\", \"grid\", \"profile\")"
        )
        // A reach never lands in the layer's place.
        #expect(
            lua(
                "gesture.bind",
                [
                    .string("tap5"), .string(""),
                    .string("KiwiDesk.cycle_mode()"), .null,
                    .string("shared"),
                ]
            )
                == "gesture.bind(\"tap5\", \"\", "
                + "\"KiwiDesk.cycle_mode()\", nil, \"shared\")"
        )
        #expect(
            lua(
                "gesture.unbind",
                [.string("tap5"), .string(""), .null, .string("shared")]
            ) == "gesture.unbind(\"tap5\", \"\", nil, \"shared\")"
        )
        #expect(lua("set_focus_wrap", [.string("shared")]) == nil)
        #expect(lua("set_mode_cycle", []) == nil)
    }
}
