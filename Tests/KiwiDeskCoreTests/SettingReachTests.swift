import Foundation
import Testing

@testable import KiwiDeskCore

/// The `profile` / `shared` argument of the commands in
/// `SettingReach.slots` (#4424):
/// each one against a profile that follows the shared value, one
/// holding its own, no profile, a config load and a named `shared`.
@Suite("Setting reach (#4424)", .serialized)
@MainActor
struct SettingReachTests {
    /// One command, its arguments and where its two values live, as
    /// text so every family compares alike.
    struct Verb: CustomTestStringConvertible, Sendable {
        let command: String
        let args: [JSONValue]
        let own: @MainActor @Sendable (KiwiCore) -> String?
        let base: @MainActor @Sendable (KiwiCore) -> String

        var testDescription: String { command }
    }

    private static func text<T>(_ value: T?) -> String? {
        value.map { String(describing: $0) }
    }

    nonisolated private static let tap = GestureKey(.tap5)

    nonisolated static let verbs: [Verb] = [
        Verb(
            command: "set_focus_wrap",
            args: [.string("off")],
            own: { text($0.focusWrap.profileOverride) },
            base: { "\($0.focusWrap.base)" }
        ),
        Verb(
            command: "set_space_history",
            args: [.string("all_screens")],
            own: { text($0.spaceHistory.profileOverride) },
            base: { "\($0.spaceHistory.base)" }
        ),
        Verb(
            command: "set_mode_cycle",
            args: [.string("grid"), .string("track")],
            own: { text($0.modeCycle.profileOverride) },
            base: { "\($0.modeCycle.base)" }
        ),
        Verb(
            command: "set_float_automatically",
            args: [.bool(false)],
            own: { text($0.globalRuleBase.liveFloatAutomatically) },
            base: { "\($0.globalRuleBase.floatAutomatically)" }
        ),
        Verb(
            command: "scroll_gesture.set_natural_scrolling",
            args: [.bool(false), .string("mouse")],
            own: { text($0.mouse.scroll.profileOverride?.naturalMouse) },
            base: { "\($0.mouse.scroll.base.naturalMouse)" }
        ),
        Verb(
            command: "scroll_gesture.set_long_swipes",
            args: [.bool(false)],
            own: { text($0.mouse.scroll.profileOverride?.longSwipes) },
            base: { "\($0.mouse.scroll.base.longSwipes)" }
        ),
        Verb(
            command: "gesture.bind",
            args: [
                .string("tap5"), .string(""),
                .string("KiwiDesk.cycle_mode()"), .string("default"),
            ],
            own: {
                text($0.mouse.gestures.profileOverride?["default"][tap])
            },
            base: { text($0.mouse.gestures.base["default"][tap]) ?? "" }
        ),
        Verb(
            command: "gesture.unbind",
            args: [.string("tap5"), .string(""), .string("default")],
            own: {
                text($0.mouse.gestures.profileOverride?["default"][tap])
            },
            base: { text($0.mouse.gestures.base["default"][tap]) ?? "" }
        ),
        Verb(
            command: "tiling.set_off_hides_borders",
            args: [.bool(true)],
            own: { text($0.tiler.settings.tiling.offHidesBorders) },
            base: { "\($0.appWide.tilingOffHidesBorders)" }
        ),
        Verb(
            command: "tiling.set_off_hides_bars",
            args: [.bool(true)],
            own: { text($0.tiler.settings.tiling.offHidesBars) },
            base: { "\($0.appWide.tilingOffHidesBars)" }
        ),
    ]

    private struct Answer: Equatable {
        let reach: String?
        let inEffect: Bool?
        let profile: String?
    }

    private func answer(_ response: CommandResponse) -> Answer {
        Answer(
            reach: response.data?.objectValue?["reach"]?.stringValue,
            inEffect: response.data?.objectValue?["in_effect"]?.boolValue,
            profile: response.data?.objectValue?["profile"]?.stringValue
        )
    }

    private func expected(
        _ reach: String,
        _ inEffect: Bool,
        _ profile: String?
    ) -> Answer {
        Answer(reach: reach, inEffect: inEffect, profile: profile)
    }

    private func bare() -> KiwiCore {
        makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-reach-\(UUID().uuidString)")
        )
    }

    @Test("left out, the live profile alone gets the value", arguments: verbs)
    func defaultIsTheProfile(_ verb: Verb) throws {
        let core = try KeepFixture.core()
        let shared = verb.base(core)
        #expect(verb.own(core) == nil)
        let response = core.execute(verb.command, args: verb.args)
        #expect(response.isSuccess)
        #expect(verb.own(core) != nil)
        #expect(verb.base(core) == shared)
        #expect(answer(response) == expected("profile", true, "Work"))
    }

    @Test("shared moves the base alone, in effect at once", arguments: verbs)
    func sharedIsTheBase(_ verb: Verb) throws {
        let core = try KeepFixture.core()
        let shared = verb.base(core)
        let response = core.execute(
            verb.command,
            args: verb.args + [.string("shared")]
        )
        #expect(response.isSuccess)
        #expect(verb.own(core) == nil)
        #expect(verb.base(core) != shared)
        #expect(answer(response) == expected("shared", true, "Work"))
    }

    @Test("shared under an own value says nothing changed", arguments: verbs)
    func sharedUnderAnOwnValue(_ verb: Verb) throws {
        let core = try KeepFixture.core()
        #expect(
            core.execute(
                verb.command,
                args: verb.args + [.string("profile")]
            ).isSuccess
        )
        let own = verb.own(core)
        let shared = verb.base(core)
        #expect(own != nil)
        let response = core.execute(
            verb.command,
            args: verb.args + [.string("shared")]
        )
        #expect(response.isSuccess)
        #expect(verb.own(core) == own)
        #expect(verb.base(core) != shared)
        #expect(answer(response) == expected("shared", false, "Work"))
    }

    @Test("without a profile it is shared, and says so", arguments: verbs)
    func noProfileIsShared(_ verb: Verb) {
        let core = bare()
        let shared = verb.base(core)
        #expect(core.profiles.currentName == nil)
        let named = core.execute(
            verb.command,
            args: verb.args + [.string("profile")]
        )
        #expect(named.error == "no profile is loaded")
        #expect(verb.base(core) == shared)
        let response = core.execute(verb.command, args: verb.args)
        #expect(response.isSuccess)
        #expect(verb.own(core) == nil)
        #expect(verb.base(core) != shared)
        #expect(answer(response) == expected("shared", true, nil))
    }

    @Test("while init.lua loads it is shared", arguments: verbs)
    func loadingIsShared(_ verb: Verb) throws {
        let core = try KeepFixture.core()
        let shared = verb.base(core)
        core.configLoading = true
        defer { core.configLoading = false }
        let named = core.execute(
            verb.command,
            args: verb.args + [.string("profile")]
        )
        #expect(
            named.error == "init.lua sets the shared value as it loads"
        )
        #expect(verb.own(core) == nil)
        let response = core.execute(verb.command, args: verb.args)
        #expect(response.isSuccess)
        #expect(verb.own(core) == nil)
        #expect(verb.base(core) != shared)
        // Whether a profile outranks it is not known yet.
        #expect(
            answer(response)
                == Answer(reach: "shared", inEffect: nil, profile: "Work")
        )
    }

    @Test("a switch away and back drops the profile's value", arguments: verbs)
    func switchDropsIt(_ verb: Verb) throws {
        let core = try KeepFixture.core()
        try core.profiles.save(KeepFixture.profile("Home"))
        KeepFixture.load("Work", core)
        core.execute(verb.command, args: verb.args)
        #expect(verb.own(core) != nil)
        KeepFixture.load("Home", core)
        #expect(verb.own(core) == nil)
        KeepFixture.load("Work", core)
        #expect(verb.own(core) == nil)
    }

    /// A Lua-owned setup loads nothing in a deleted profile's place,
    /// so its own value has to go with it.
    @Test("deleting the live profile drops its values", arguments: verbs)
    func deleteDropsIt(_ verb: Verb) throws {
        let core = try KeepFixture.core(gui: false)
        try core.profiles.save(KeepFixture.profile("Work"))
        KeepFixture.load("Work", core)
        core.execute(verb.command, args: verb.args)
        #expect(verb.own(core) != nil)
        #expect(
            core.execute("delete_profile", args: [.string("Work")])
                .isSuccess
        )
        #expect(core.profiles.currentName == nil)
        #expect(verb.own(core) == nil)
        let response = core.execute(verb.command, args: verb.args)
        #expect(answer(response) == expected("shared", true, nil))
    }

    @Test("a word too many names the two reaches", arguments: verbs)
    func leftoverIsRefused(_ verb: Verb) throws {
        let core = try KeepFixture.core()
        let shared = verb.base(core)
        let response = core.execute(
            verb.command,
            args: verb.args + [.string("everywhere")]
        )
        #expect(!response.isSuccess)
        #expect(verb.own(core) == nil)
        #expect(verb.base(core) == shared)
    }
}
