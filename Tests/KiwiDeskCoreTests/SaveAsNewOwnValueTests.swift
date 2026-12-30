import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A profile saved under a new name takes the values its source stores
/// as its own (#4509), and nothing else of its file.
@Suite("Save as New keeps own values (#4509)", .serialized)
@MainActor
struct SaveAsNewOwnValueTests {
    /// Each a value of its own, set by `makeCore`.
    private let carried: Set<String> = [
        "layers", "appRules", "titledAppRules", "floatRules",
        "ignoreRules", "tileRules", "scrollGesture", "gesture",
        "spaceHistory", "modeCycle", "focusWrap", "floatAutomatically",
        "lensReach",
    ]

    /// Live's, the new profile's identity, or the look's own door.
    private let elsewhere: Set<String> = [
        "format", "id", "name", "monitorSets", "dormantScreenCounts",
        "spaceMonitorMap", "isStarterSetup", "spaces", "fallbackSpace",
        "spaceModes", "settings", "savedAt", "look", "lineups",
    ]

    private let laptop = Display(
        id: DisplayID(1),
        name: "LAPTOP",
        frame: CGRect(x: 0, y: 0, width: 1440, height: 900)
    )

    /// Work loaded on the laptop, every own value stored, and a second
    /// screen count it knows with a pin.
    private func makeCore() throws -> KiwiCore {
        let core = makeTestCore()
        var shared = GuiConfig()
        shared.spaces = ["1", "2"]
        shared.appRules = ["mail": "1"]
        try core.guiConfigStore.save(shared)
        core.handle(.displaysChanged([laptop]))
        var work = Profile(
            name: "Work",
            monitorSets: [
                MonitorSet(monitors: [laptop.fingerprint]),
                MonitorSet(monitors: [laptop.fingerprint, "LG"]),
            ],
            spaceMonitorMap: ScreenPins([
                "2": try #require(ScreenSlotKey(count: 2, number: 2))
            ]),
            spaces: ["1", "2"],
            spaceModes: [:],
            settings: TilingSettings()
        )
        let reload = LuaAction(lua: "KiwiDesk.reload_config()", kind: .custom)
        work.layers = KeyLayerOverride(layers: [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: "ctrl+alt+y", lua: "own()")]
            )
        ])
        // Equal to the shared one, and still its own (#4417).
        work.appRules = AppRuleOverride(rules: ["mail": "1"])
        work.titledAppRules = AppRuleOverride(rules: ["mail:Inbox": "2"])
        work.floatRules = RuleListOverride(rules: ["zoom": true])
        work.ignoreRules = RuleListOverride(rules: ["dock": true])
        work.tileRules = RuleListOverride(rules: ["notes": true])
        work.scrollGesture = ScrollGestureOverride(longSwipes: true)
        work.gesture = LayerGestures(
            defaultLayer: GestureMap([
                GestureKey(.rightClick, [.control]): .bound(.run(reload))
            ])
        )
        work.spaceHistory = .allScreens
        work.modeCycle = [.bsp, .grid]
        work.focusWrap = .off
        work.floatAutomatically = false
        work.lensReach = ["writing": false]
        try core.profiles.save(work)
        try #require(core.profiles.currentName == "Work")
        return core
    }

    private func save(_ core: KiwiCore, _ name: String) throws -> Profile {
        let answer = core.execute("save_profile", args: [.string(name)])
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        return try core.profiles.read(name: name)
    }

    /// Whether both hold one value, and hold one at all.
    private func same(_ one: Any, _ other: Any) -> Bool {
        func open<T: Equatable>(_ value: T) -> Bool { value == other as? T }
        guard Mirror(reflecting: one).children.first != nil,
            let value = one as? any Equatable
        else { return false }
        return open(value)
    }

    private func fields(_ profile: Profile) -> [String: Any] {
        Dictionary(
            uniqueKeysWithValues: Mirror(reflecting: profile).children
                .compactMap { child in child.label.map { ($0, child.value) } }
        )
    }

    /// A new field joins one of the two lists, and a carried one the
    /// fixture.
    @Test("every field of a profile is carried or named as left")
    func everyFieldIsAnswered() throws {
        let core = try makeCore()
        let work = fields(try core.profiles.read(name: "Work"))
        #expect(Set(work.keys) == carried.union(elsewhere))
        let travel = fields(try save(core, "Travel"))
        for name in carried {
            let own = try #require(work[name])
            #expect(same(own, try #require(travel[name])), "\(name)")
        }
    }

    @Test("the new profile takes the connected screens alone")
    func screensStayBehind() throws {
        let core = try makeCore()
        let before = try core.profiles.read(name: "Work")
        let travel = try save(core, "Travel")
        #expect(travel.screenCounts == [1])
        #expect(travel.spaceMonitorMap == ScreenPins())
        #expect(travel.id != before.id)
        // Work gave up the setup, and nothing else.
        var after = try core.profiles.read(name: "Work")
        #expect(after.monitorSets.count == 1)
        after.upsert(MonitorSet(monitors: [laptop.fingerprint]))
        #expect(Set(after.screenCounts) == Set(before.screenCounts))
        for name in carried {
            let own = try #require(fields(before)[name])
            #expect(same(own, try #require(fields(after)[name])), "\(name)")
        }
    }

    @Test("a source that cannot be read gives nothing and blocks nothing")
    func unreadableSource() throws {
        for newer in [false, true] {
            let core = try makeCore()
            var logged: [String] = []
            core.onLog = { logged.append($0) }
            let url = try core.profiles.fileURL(name: "Work")
            var text = "{"
            if newer {
                text = try String(contentsOf: url, encoding: .utf8)
                    .replacingOccurrences(
                        of: #""format"\s*:\s*\d+"#,
                        with: "\"format\": \(Profile.currentFormat + 1)",
                        options: .regularExpression
                    )
            }
            try Data(text.utf8).write(to: url)
            let travel = try save(core, "Travel")
            #expect(travel.appRules == nil && travel.focusWrap == nil)
            #expect(
                logged.contains { $0.contains("takes no values from 'Work'") }
            )
        }
    }

    @Test("with no profile loaded there is nothing to take")
    func noSource() throws {
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([laptop]))
        try #require(core.profiles.currentName == nil)
        let travel = try save(core, "Travel")
        #expect(travel.appRules == nil && travel.layers == nil)
    }

    @Test("a save onto another profile leaves its own values alone")
    func existingNameKeepsItsOwn() throws {
        let core = try makeCore()
        var home = Profile(
            name: "Home",
            monitorSets: [MonitorSet(monitors: ["TV"])],
            spaces: ["1"],
            spaceModes: [:],
            settings: TilingSettings()
        )
        home.focusWrap = .thisScreen
        try core.profiles.write(home)
        let saved = try save(core, "Home")
        #expect(saved.focusWrap == .thisScreen)
        #expect(saved.appRules == nil && saved.layers == nil)
    }

    @Test("a save that rebuilds an unreadable profile fills nothing in")
    func brokenNameTakesNothing() throws {
        let core = try makeCore()
        let url = try core.profiles.fileURL(name: "Home")
        try Data("{".utf8).write(to: url)
        try #require(core.profiles.list().contains("Home"))
        let home = try save(core, "Home")
        #expect(home.appRules == nil && home.layers == nil)
    }

    /// Settings carries them once the new profile is loaded, and no
    /// `gui.json` write may follow to re-read the file.
    @Test("values carried onto the loaded profile are live")
    func carriedValuesAreLive() throws {
        let core = try makeCore()
        _ = try save(core, "Travel")
        try #require(core.profiles.currentName == "Travel")
        var work = try core.profiles.read(name: "Work")
        work.appRules = AppRuleOverride(rules: ["mail": "2"])
        work.focusWrap = .thisScreen
        try core.profiles.write(work)
        try #require(core.state.appRules["mail"] == "1")
        try core.carryOwnValues(from: "Work", to: "Travel")
        #expect(core.state.appRules["mail"] == "2")
        #expect(core.focusWrap.mode == .thisScreen)
    }

    /// What a command set and nothing kept is not stored (#4461).
    @Test("a value set for the session stays live and out of the file")
    func sessionValueStaysOut() throws {
        let core = try makeCore()
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        try #require(core.focusWrap.mode == .thisScreen)
        #expect(try save(core, "Travel").focusWrap == .off)
        #expect(core.focusWrap.mode == .thisScreen)
    }
}
