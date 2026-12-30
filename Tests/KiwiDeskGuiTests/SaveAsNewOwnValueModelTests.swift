import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Save as new profile… in Settings (#4509): the new profile gets the
/// own values of the page's profile as the Save left them.
@Suite("Save as new profile… keeps own values (#4509)", .serialized)
@MainActor
struct SaveAsNewOwnValueModelTests {
    private static let app = "com.example.notes"
    private static let titled = "com.example.notes:Work"
    private static let click = GestureKey(.rightClick, [.control])
    private static let chord = "ctrl+alt+5"
    private static let sharedApp = "com.example.shared"
    private static let sharedChord = "ctrl+alt+s"

    private static func focus(_ space: String) -> String {
        "KiwiDesk.focus_space(\"\(space)\")"
    }

    private static func layer(_ rows: [KeyBinding]) -> KeyLayer {
        KeyLayer(name: KeyLayer.defaultName, bindings: rows)
    }

    /// Each entry its own, all naming Space 5.
    private static func profile(_ name: String) -> Profile {
        var profile = Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: ["1", "5", "6"],
            spaceModes: [:],
            settings: TilingSettings()
        )
        let row = KeyBinding(
            combo: chord,
            lua: focus("5"),
            kind: .navigation
        )
        profile.layers = KeyLayerOverride(layers: [layer([row])])
        profile.appRules = AppRuleOverride(rules: [app: "5"])
        profile.titledAppRules = AppRuleOverride(rules: [titled: "5"])
        profile.gesture = LayerGestures(
            defaultLayer: GestureMap([
                click: .bound(
                    .run(LuaAction(lua: focus("5"), kind: .custom))
                )
            ])
        )
        profile.focusWrap = .off
        return profile
    }

    private func makeModel() throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = ["1", "5", "6"]
        config.appRules = [Self.sharedApp: "1"]
        config.layers = [
            Self.layer([KeyBinding(combo: Self.sharedChord, lua: "all()")])
        ]
        try core.guiConfigStore.save(config)
        try core.profiles.save(Self.profile("Work"))
        try core.profiles.write(Self.profile("Home"))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    /// The rule, the titled rule, the shortcut and the gesture `name`
    /// holds as its own.
    private func own(_ model: SettingsModel, _ name: String) throws
        -> [String?]
    {
        let profile = try model.core.profiles.read(name: name)
        let gesture =
            profile.gesture?[KeyLayer.defaultName][Self.click]?.action
        return [
            profile.appRules?.rules[Self.app]??.raw,
            profile.titledAppRules?.rules[Self.titled]??.raw,
            profile.layers?.layers.flatMap(\.bindings)
                .first { $0.combo == Self.chord }?.lua,
            gesture?.luaBodies.first,
        ]
    }

    private func all(_ space: String) -> [String?] {
        [space, space, Self.focus(space), Self.focus(space)]
    }

    @Test("unedited, both profiles have them")
    func unedited() throws {
        let model = try makeModel()
        model.saveAsNewProfile(named: "Travel")
        #expect(model.profileWarning == nil)
        #expect(try own(model, "Work") == all("5"))
        #expect(try own(model, "Travel") == all("5"))
        let travel = try model.core.profiles.read(name: "Travel")
        #expect(travel.focusWrap == .off)
        #expect(!model.isDirty)
    }

    @Test("edited, both have the edit and it is live")
    func edited() throws {
        let model = try makeModel()
        model.config.appRules[Self.app] = "6"
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.combo == Self.chord
            }
        )
        model.config.layers[0].bindings[at].lua = Self.focus("6")
        model.config.focusWrap = .thisScreen
        model.saveAsNewProfile(named: "Travel")
        for name in ["Work", "Travel"] {
            let held = try own(model, name)
            #expect(held[0] == "6", "\(name)")
            #expect(held[2] == Self.focus("6"), "\(name)")
            #expect(
                try model.core.profiles.read(name: name).focusWrap
                    == .thisScreen,
                "\(name)"
            )
        }
        #expect(model.core.state.appRules[Self.app] == "6")
        #expect(model.core.focusWrap.mode == .thisScreen)
    }

    /// The mark that leaves a shared entry out is an own value too.
    @Test("a shared rule and shortcut removed here stay out of both")
    func removedHere() throws {
        let model = try makeModel()
        let row = try #require(
            model.config.layers[0].bindings.first {
                $0.combo == Self.sharedChord
            }
        )
        model.config.appRules[Self.sharedApp] = nil
        model.recordRemoval(.space, Self.sharedApp, .here)
        let action = RuleReachTable<String>.keyID(
            layer: KeyLayer.defaultName,
            lua: row.lua
        )
        model.recordRemoval(.key, model.rowID(action), .here)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        model.saveAsNewProfile(named: "Travel")
        let core = model.core
        for name in ["Work", "Travel"] {
            let profile = try core.profiles.read(name: name)
            #expect(
                profile.appRules?.rules[Self.sharedApp] == .some(nil),
                "\(name)"
            )
            #expect(
                profile.layers?.removed[KeyLayer.defaultName]?.isEmpty
                    == false,
                "\(name)"
            )
        }
        #expect(core.state.appRules[Self.sharedApp] == nil)
        #expect(
            core.guiConfigStore.load()?.appRules[Self.sharedApp] == "1"
        )
    }

    @Test("a rule removed everywhere does not come back")
    func removed() throws {
        let model = try makeModel()
        model.config.appRules[Self.app] = nil
        model.recordRemoval(.space, Self.app, .everywhere)
        model.saveAsNewProfile(named: "Travel")
        #expect(try own(model, "Work")[0] == nil)
        #expect(try own(model, "Travel")[0] == nil)
        #expect(model.core.state.appRules[Self.app] == nil)
    }

    @Test("a rule given to every profile is the shared one there")
    func shared() throws {
        let model = try makeModel()
        model.config.appRules[Self.app] = "6"
        model.setAllProfiles(.space, Self.app, true)
        model.saveAsNewProfile(named: "Travel")
        #expect(
            model.core.guiConfigStore.load()?.appRules[Self.app] == "6"
        )
        #expect(try own(model, "Travel")[0] == nil)
        #expect(model.core.state.appRules[Self.app] == "6")
    }

    @Test("a renamed Space is renamed in the new profile alone")
    func renamed() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.saveAsNewProfile(named: "Travel")
        #expect(try own(model, "Travel") == all("Five"))
        #expect(try own(model, "Work") == all("5"))
        #expect(try own(model, "Home") == all("5"))
    }

    @Test("two Spaces that swap names swap in the new profile alone")
    func swapped() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "T"))
        #expect(model.renameSpace(from: "6", to: "5"))
        #expect(model.renameSpace(from: "T", to: "6"))
        model.saveAsNewProfile(named: "Travel")
        #expect(try own(model, "Travel") == all("6"))
        #expect(try own(model, "Work") == all("5"))
    }

    /// The edit goes to both, each under its own name for the Space.
    @Test("an entry edited in a draft that renames goes along")
    func editedAndRenamed() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "6", to: "Six"))
        model.config.appRules[Self.app] = "Six"
        model.saveAsNewProfile(named: "Travel")
        #expect(try own(model, "Travel")[0] == "Six")
        #expect(try own(model, "Work")[0] == "6")
    }

    @Test("a source gone by then warns nobody and stops nothing")
    func sourceGone() throws {
        let model = try makeModel()
        #expect(model.giveOwnValues(of: "Gone", to: "Home"))
        #expect(!model.giveOwnValues(of: "Work", to: "Gone"))
        #expect(model.profileWarning != nil)
    }
}
