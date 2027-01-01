import Foundation
import Testing

@testable import KiwiDeskCore

/// `keep_settings` stores what a command set for one profile or for
/// all (#4461): each command taking a `reach`, run at both, reported,
/// kept and read back after a config load.
@Suite("Keep families (#4461)", .serialized)
@MainActor
struct KeepFamilyTests {
    private static let calls: [String: [JSONValue]] = [
        "set_focus_wrap": [.string("off")],
        "set_space_history": [.string("all_screens")],
        "set_mode_cycle": [.string("grid"), .string("track")],
        "set_float_automatically": [.bool(false)],
        "scroll_gesture.set_natural_scrolling": [
            .bool(false), .string("mouse"),
        ],
        "scroll_gesture.set_long_swipes": [.bool(false)],
        "gesture.bind": [
            .string("tap5"), .string(""),
            .string("KiwiDesk.cycle_mode()"), .null,
        ],
        "gesture.unbind": [.string("tap3"), .string(""), .null],
        "tiling.set_off_hides_borders": [.bool(true)],
        "tiling.set_off_hides_bars": [.bool(true)],
    ]

    private func ids(_ response: CommandResponse) -> [String] {
        (response.changes?.touched ?? []).map(\.id)
    }

    @discardableResult
    private func keep(_ core: KiwiCore, _ ids: [String]) -> [String] {
        let answer = core.execute(
            KiwiCore.keepSettingsCommand,
            args: ids.map(JSONValue.string)
        )
        return (answer.data?.objectValue?["kept"]?.arrayValue ?? [])
            .compactMap { $0.objectValue?["id"]?.stringValue }
    }

    private func value(_ core: KiwiCore, _ id: String) -> JSONValue? {
        KeepPointer.path(id).flatMap {
            KeepPointer.value(at: $0, in: core.keepDocument)
        }
    }

    private func work(_ core: KiwiCore) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return try encoder.encode(core.profiles.read(name: "Work"))
    }

    @Test("every table a profile may own has a family")
    func everyTableHasAFamily() throws {
        let core = try KeepFixture.core()
        let snapshot = try #require(core.ruleReachSnapshot())
        let tables = Mirror(reflecting: snapshot).children.filter {
            String(describing: type(of: $0.value))
                .hasPrefix("RuleReachTable<")
        }.compactMap(\.label)
        #expect(tables.count > 5)
        // `settings` leaves for a profile, `KeepTilingBase` shared.
        let elsewhere = ["tilingStart", "tilingOffHides"]
        #expect(
            tables.sorted()
                == (KeepFamily.all.map(\.table) + elsewhere)
                .sorted()
        )
    }

    @Test("every command with a reach has a call here")
    func everyVerbIsCalled() {
        // It has nothing to restore here: RestoreDefaultsCommandsTests
        // ▸ gesturesKept.
        let elsewhere = [KiwiCore.restoreGesturesCommand]
        #expect(
            Set(Self.calls.keys)
                == Set(SettingReach.slots.keys).subtracting(elsewhere)
        )
    }

    @Test("a kept value lasts", arguments: SettingReach.allCases)
    func keptValueLasts(reach: SettingReach) throws {
        for (verb, args) in Self.calls {
            let core = try KeepFixture.core()
            let base = try #require(core.guiConfigStore.load())
            let profile = try work(core)
            let report = KeepFixture.report(
                core,
                verb,
                args + [.string(reach.rawValue)]
            )
            #expect(report.isSuccess, "\(verb): \(report)")
            let ids = ids(report)
            #expect(ids.count == 1, "\(verb) \(reach): \(ids)")
            let shared = ids.allSatisfy {
                $0.hasPrefix("/shared/") || $0.hasPrefix("/app_wide/tiling/")
            }
            #expect(shared == (reach == .shared), "\(verb): \(ids)")
            for leaf in report.changes?.touched ?? [] {
                #expect(leaf.notKeepable == nil, "\(verb): \(leaf)")
                #expect(!leaf.stored, "\(verb): \(leaf)")
                #expect(
                    (leaf.owner == .sharedRules) == (reach == .shared),
                    "\(verb): \(leaf)"
                )
            }
            let live = ids.map { value(core, $0) }
            #expect(keep(core, ids) == ids, "\(verb) \(reach)")
            // Only the file the value belongs in moved.
            if reach == .shared {
                #expect(try work(core) == profile, "\(verb)")
            } else {
                #expect(core.guiConfigStore.load() == base, "\(verb)")
            }
            core.loadConfig()
            #expect(core.profiles.currentName == "Work")
            #expect(ids.map { value(core, $0) } == live, "\(verb) \(reach)")
        }
    }

    @Test("a kept shared value leaves the profile's own")
    func sharedLeavesOwn() throws {
        let core = try KeepFixture.core()
        let own = KeepFixture.report(core, "set_focus_wrap", [.string("off")])
        keep(core, ids(own))
        let shared = KeepFixture.report(
            core,
            "set_focus_wrap",
            [.string("this_screen"), .string("shared")]
        )
        #expect(ids(shared) == ["/shared/focus_wrap"])
        #expect(keep(core, ids(shared)) == ["/shared/focus_wrap"])
        #expect(try core.profiles.read(name: "Work").focusWrap == .off)
        #expect(core.guiConfigStore.load()?.focusWrap == .thisScreen)
        #expect(core.focusWrap.mode == .off)
    }

    /// The shared value leaves the other profile's own: that one stays
    /// its own rather than starting to follow. A value in effect the
    /// live profile follows is that shared one, by either id.
    @Test(
        "a kept shared value equal to an own one keeps both",
        arguments: ["/shared/focus_wrap", "/focus_wrap"]
    )
    func sharedEqualToOwn(id: String) throws {
        let core = try KeepFixture.core()
        var other = KeepFixture.profile("Other")
        // Equal to the old shared value, still Other's own (#4448).
        other.focusWrap = .allScreens
        try core.profiles.save(other)
        KeepFixture.load("Work", core)
        let shared = KeepFixture.report(
            core,
            "set_focus_wrap",
            [.string("off"), .string("shared")]
        )
        #expect(ids(shared) == ["/shared/focus_wrap"])
        keep(core, [id])
        #expect(core.guiConfigStore.load()?.focusWrap == .off)
        #expect(
            try core.profiles.read(name: "Other").focusWrap == .allScreens
        )
    }

    @Test("a gesture the profile turns off stays on elsewhere")
    func ownUnbindStaysHere() throws {
        let core = try KeepFixture.core()
        let key = GestureKey(.tap5)
        var other = KeepFixture.profile("Other")
        var maps = LayerGestures()
        maps[KeyLayer.defaultName][key] = .bound(
            .run(LuaAction(lua: "KiwiDesk.cycle_mode()", kind: .custom))
        )
        other.gesture = maps
        try core.profiles.save(other)
        KeepFixture.load("Work", core)
        var bind = try #require(Self.calls["gesture.bind"])
        bind.append(.string("shared"))
        keep(core, ids(KeepFixture.report(core, "gesture.bind", bind)))
        let off = KeepFixture.report(
            core,
            "gesture.unbind",
            [.string("tap5"), .string("")]
        )
        #expect(ids(off).count == 1)
        #expect(keep(core, ids(off)) == ids(off))
        let work = try core.profiles.read(name: "Work")
        #expect(work.gesture?[KeyLayer.defaultName][key] == .unbound)
        #expect(
            try core.profiles.read(name: "Other")
                .gesture?[KeyLayer.defaultName][key] != .unbound
        )
        let base = try #require(core.guiConfigStore.load())
        #expect(base.gesture[KeyLayer.defaultName][key] != nil)
        #expect(base.gesture[KeyLayer.defaultName][key] != .unbound)
    }

    @Test("a shared value needs no loaded profile")
    func sharedWithoutProfile() throws {
        let core = try KeepFixture.core()
        core.profiles.resetAdoption()
        #expect(core.profiles.currentName == nil)
        for (verb, value) in [
            ("set_focus_wrap", JSONValue.string("off")),
            ("tiling.set_off_hides_bars", .bool(true)),
        ] {
            let report = KeepFixture.report(core, verb, [value])
            #expect(ids(report).count == 1, "\(verb): \(ids(report))")
            #expect(keep(core, ids(report)) == ids(report), "\(verb)")
        }
        #expect(core.guiConfigStore.load()?.focusWrap == .off)
        #expect(core.appWideSettled.tilingOffHidesBars)
    }

    @Test("the step length is kept, and no other keep moves it")
    func stepLength() throws {
        let core = try KeepFixture.core()
        let step = KeepFixture.report(
            core,
            "scroll_gesture.set_step_length",
            [.number(14)]
        )
        #expect(ids(step) == ["/shared/scroll_gesture/step_length"])
        let swipes = KeepFixture.report(
            core,
            "scroll_gesture.set_long_swipes",
            [.bool(false), .string("shared")]
        )
        let stored = ScrollGestureBase.defaults.stepLength
        #expect(stored != 14)
        keep(core, ids(swipes))
        #expect(
            core.guiConfigStore.load()?.scrollGesture.stepLength == stored
        )
        #expect(keep(core, ids(step)) == ids(step))
        #expect(core.guiConfigStore.load()?.scrollGesture.stepLength == 14)
        #expect(
            core.guiConfigStore.load()?.scrollGesture.longSwipes == false
        )
    }

    @Test("keeping the shared tiling start lays nothing out again")
    func startKeepStaysPut() throws {
        let core = try KeepFixture.core()
        let start = KeepFixture.report(
            core,
            "set_tiling_start_global",
            [.bool(false)]
        )
        #expect(ids(start) == ["/app_wide/tiling/start_global"])
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        // The control: a retile here is counted.
        core.retile()
        #expect(meter.snapshot(reset: true).counts.retiles == 1)
        #expect(keep(core, ids(start)) == ids(start))
        #expect(meter.snapshot(reset: true).counts.retiles == 0)
        #expect(!core.appWideSettled.tilingStartGlobal)
    }

    @Test("a Tile rule is reported by app and kept")
    func tileRule() throws {
        let core = try KeepFixture.core()
        core.globalRuleBase.tileRules = []
        core.installFloatRules(
            FloatRules([], guess: FloatGuess(tileRules: ["com.a"]))
        )
        let id = "/tile_rules/com.a"
        #expect(keep(core, [id]) == [id])
        #expect(core.guiConfigStore.load()?.tileRules == ["com.a"])
    }

    @Test("a gesture in one piece is one leaf")
    func splitGestureIsOneLeaf() {
        let old = JSONValue.object([
            "gesture": .object(["default": .object([:])])
        ])
        let new = JSONValue.object([
            "gesture": .object([
                "default": .object([
                    "tap5": .object(["a": .bool(true), "b": .bool(true)])
                ])
            ])
        ])
        #expect(
            KeepFamily.diff(old, new) == [["gesture", "default", "tap5"]]
        )
    }

    @Test("a value and the shared one it follows are one leaf")
    func followersDrop() {
        let paths = [
            ["focus_wrap"], ["mode_cycle"], ["shared", "focus_wrap"],
        ]
        #expect(
            KeepFamily.withoutFollowers(paths, own: [])
                == [["mode_cycle"], ["shared", "focus_wrap"]]
        )
        // One the profile holds follows nothing.
        #expect(
            KeepFamily.withoutFollowers(paths, own: [["focus_wrap"]])
                == paths
        )
    }
}
