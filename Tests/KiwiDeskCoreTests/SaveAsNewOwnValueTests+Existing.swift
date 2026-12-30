import Foundation
import Testing

@testable import KiwiDeskCore

/// A save onto another existing profile stores the loaded one's own
/// values, and says what went (#4519).
extension SaveAsNewOwnValueTests {
    private func home(
        _ core: KiwiCore,
        _ edit: (inout Profile) -> Void
    ) throws {
        var home = Profile(
            name: "Home",
            monitorSets: [MonitorSet(monitors: ["TV"])],
            spaces: ["1"],
            spaceModes: [:],
            settings: TilingSettings()
        )
        edit(&home)
        try core.profiles.write(home)
    }

    private func answer(_ core: KiwiCore, _ name: String) -> CommandResponse {
        core.execute("save_profile", args: [.string(name)])
    }

    private func replaced(_ answer: CommandResponse) -> [String]? {
        answer.data?.objectValue?["replaced_own_values"]?.arrayValue?
            .compactMap(\.stringValue)
    }

    @Test("a save onto another profile stores every own value")
    func existingTakesEveryValue() throws {
        let core = try makeCore()
        try home(core) { $0.focusWrap = .thisScreen }
        let work = fields(try core.profiles.read(name: "Work"))
        let saved = fields(try save(core, "Home"))
        for name in carried {
            let own = try #require(work[name])
            #expect(same(own, try #require(saved[name])), "\(name)")
        }
        #expect(core.profiles.currentName == "Home")
    }

    @Test("the reply names what went, and not what stayed or came")
    func replyNamesTheReplaced() throws {
        let core = try makeCore()
        try home(core) {
            $0.focusWrap = .thisScreen
            $0.floatRules = RuleListOverride(rules: ["slack": true])
            // As Work has it.
            $0.ignoreRules = RuleListOverride(rules: ["dock": true])
        }
        let answer = answer(core, "Home")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(replaced(answer) == ["float_rules", "focus_wrap"])
        #expect(
            answer.data?.objectValue?["own_values_from"] == .string("Work")
        )
    }

    @Test("every kind is named once, and a reply can name each")
    func everyKindIsNamed() throws {
        let names = OwnValue.all.map(\.name)
        #expect(Set(names).count == carried.count)
        #expect(names.count == carried.count)
        let work = try makeCore().profiles.read(name: "Work")
        var bare = work
        bare.takeOwnValues(of: nil)
        #expect(work.ownValuesReplaced(in: bare) == names.sorted())
        #expect(work.ownValuesReplaced(in: work).isEmpty)
        #expect(bare.ownValuesReplaced(in: work).isEmpty)
    }

    @Test("a save that replaces nothing says nothing of it")
    func nothingReplaced() throws {
        let core = try makeCore()
        try home(core) { _ in }
        let onto = answer(core, "Home")
        #expect(onto.isSuccess)
        #expect(replaced(onto) == nil)
        #expect(onto.data?.objectValue?["own_values_from"] == nil)
        let new = answer(core, "Travel")
        #expect(new.isSuccess && replaced(new) == nil)
    }

    @Test("a save onto the loaded profile leaves its own values")
    func ontoItself() throws {
        let core = try makeCore()
        let before = fields(try core.profiles.read(name: "Work"))
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        let answer = answer(core, "Work")
        #expect(answer.isSuccess && replaced(answer) == nil)
        let after = fields(try core.profiles.read(name: "Work"))
        for name in carried {
            let own = try #require(before[name])
            #expect(same(own, try #require(after[name])), "\(name)")
        }
    }

    @Test("with no profile loaded the target ends on the shared values")
    func noSourceClears() throws {
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([laptop]))
        try home(core) {
            $0.focusWrap = .thisScreen
            $0.modeCycle = [.bsp, .stack]
        }
        try #require(core.profiles.currentName == nil)
        let answer = answer(core, "Home")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(
            replaced(answer) == ["focus_wrap", "mode_cycle"],
            "\(answer)"
        )
        #expect(answer.data?.objectValue?["own_values_from"] == .null)
        let saved = try core.profiles.read(name: "Home")
        #expect(saved.focusWrap == nil && saved.modeCycle == nil)
    }

    @Test("a loaded profile that cannot be read refuses the save")
    func unreadableSourceRefuses() throws {
        let core = try makeCore()
        try home(core) { $0.focusWrap = .thisScreen }
        let url = try core.profiles.fileURL(name: "Home")
        let before = try Data(contentsOf: url)
        try Data("{".utf8).write(to: core.profiles.fileURL(name: "Work"))
        let answer = answer(core, "Home")
        #expect(!answer.isSuccess)
        #expect(answer.error?.contains("save under a new name") == true)
        #expect(try Data(contentsOf: url) == before)
        #expect(core.profiles.currentName == "Work")
    }

    /// What a command set and nothing kept is not stored (#4461).
    @Test("a session value stays live and out of an existing file")
    func sessionValueStaysOutOfExisting() throws {
        let core = try makeCore()
        try home(core) { _ in }
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(try save(core, "Home").focusWrap == .off)
        #expect(core.focusWrap.mode == .thisScreen)
    }

    @Test("a claim that failed still names what the save replaced")
    func failedClaimNamesThem() throws {
        let core = try makeCore()
        // Both files hold the connected set, so the save claims it.
        try home(core) {
            $0.focusWrap = .thisScreen
            $0.upsert(core.liveMonitorSet, reordering: false)
        }
        let path = try core.profiles.fileURL(name: "Work").path
        let files = FileManager.default
        try files.setAttributes([.immutable: true], ofItemAtPath: path)
        defer {
            try? files.setAttributes([.immutable: false], ofItemAtPath: path)
        }
        let answer = answer(core, "Home")
        #expect(!answer.isSuccess)
        #expect(answer.error?.hasPrefix("saved: ") == true)
        #expect(answer.error?.hasSuffix("own values: focus_wrap") == true)
    }

    @Test("the loaded Starter's save logs a rebuilt file too")
    func starterRebuildIsLogged() throws {
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        core.handle(.displaysChanged([laptop]))
        core.seedFirstRunStarterProfile()
        let starter = try #require(core.profiles.currentName)
        try #require(try core.profiles.read(name: starter).isStarterSetup)
        try Data("{".utf8).write(to: core.profiles.fileURL(name: "Home"))
        var logged: [String] = []
        core.onLog = { logged.append($0) }
        let answer = answer(core, "Home")
        #expect(answer.isSuccess, "\(answer.error ?? "")")
        #expect(logged.contains { $0.contains("'Home' could not be read") })
    }

    @Test("a file from a newer KiwiDesk is refused and not called rebuilt")
    func newerFileIsNotRebuilt() throws {
        let core = try makeCore()
        try home(core) { _ in }
        let url = try core.profiles.fileURL(name: "Home")
        var file = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: url))
                as? [String: Any]
        )
        file["format"] = Profile.currentFormat + 1
        let newer = try JSONSerialization.data(withJSONObject: file)
        try newer.write(to: url)
        var logged: [String] = []
        core.onLog = { logged.append($0) }
        #expect(!answer(core, "Home").isSuccess)
        #expect(try Data(contentsOf: url) == newer)
        #expect(!logged.contains { $0.contains("written anew") })
    }
}
