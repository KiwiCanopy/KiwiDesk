import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiHub's window rules (#4526): the value, its stored form, the
/// verbs and the keep.
@Suite("KiwiHub's window rules (#4526)", .serialized)
@MainActor
struct KiwiHubWindowRulesTests {
    private let set = "kiwihub.set_window_rule"
    private let remove = "kiwihub.remove_window_rule"
    private let setExtra = "kiwihub.set_extra_window_rule"

    private func text(_ values: String...) -> [JSONValue] {
        values.map { .string($0) }
    }

    // MARK: - Matching

    @Test("a titled rule beats the bare one, the longer text first")
    func precedence() {
        let rules = KiwiHubWindowRules(stored: [
            "com.x": "search",
            "com.x:Video": "always",
            "com.x:Video call": "search",
            "com.y:Video": "search",
        ])
        #expect(rules.rule(app: "com.x", title: "Inbox") == .search)
        #expect(rules.rule(app: "com.x", title: "A Video") == .always)
        #expect(rules.rule(app: "com.x", title: "Video call") == .search)
        // The title's case counts, the app's does not.
        #expect(rules.rule(app: "com.x", title: "video") == .search)
        #expect(rules.rule(app: "Com.X", title: "Video") == .always)
        // A hidden app's row has no title.
        #expect(rules.rule(app: "com.x", title: nil) == .search)
        #expect(rules.rule(app: "com.y", title: nil) == nil)
        #expect(rules.rule(app: "com.y", title: "Inbox") == nil)
        #expect(rules.rule(app: "com.z", title: "Video") == nil)
        #expect(rules.rule(app: nil, title: "Video") == nil)
    }

    @Test("of two texts of one length the first by alphabet wins")
    func equalLengths() {
        for (first, second) in [
            (KiwiHubWindowRule.search, KiwiHubWindowRule.always),
            (.always, .search),
        ] {
            let rules = KiwiHubWindowRules(stored: [
                "com.x:Beta": second.rawValue,
                "com.x:Alfa": first.rawValue,
            ])
            #expect(rules.rule(app: "com.x", title: "Beta Alfa") == first)
        }
    }

    @Test("two spellings of one rule read as one, the folded one")
    func twoSpellings() {
        for (folded, other) in [("search", "always"), ("always", "search")] {
            let rules = KiwiHubWindowRules(stored: [
                "Com.X": other, "com.x": folded, "COM.X": other,
            ])
            #expect(rules.stored == ["com.x": folded])
        }
    }

    @Test("a later release's rule is skipped and kept")
    func unknownStays() {
        var rules = KiwiHubWindowRules(stored: [
            "com.x": "search", "com.x:Video": "later",
        ])
        #expect(rules.rule(app: "com.x", title: "Video") == .search)
        rules.set(.always, at: "com.y")
        #expect(rules.stored["com.x:Video"] == "later")
    }

    @Test("search is the extra windows' default, a later word is kept")
    func extraDefault() {
        #expect(
            KiwiHubWindowRules(stored: nil, extra: "search")
                == KiwiHubWindowRules()
        )
        var rules = KiwiHubWindowRules(stored: nil, extra: "later")
        #expect(rules.storedExtra == "later")
        #expect(rules.needsQuery(app: "com.x", title: "A", openExtra: true))
        rules.setExtra(.always)
        #expect(rules.storedExtra == "always")
        rules.setExtra(.search)
        #expect(rules == KiwiHubWindowRules())
    }

    @Test("a set or a remove finds the app in any case")
    func spelledInAnyCase() {
        var rules = KiwiHubWindowRules(stored: ["Com.X:Video": "search"])
        #expect(rules.rule(app: "com.x", title: "Video") == .search)
        rules.set(.always, at: "com.x:Video")
        #expect(rules.stored == ["com.x:Video": "always"])
        let otherTitle = rules.set(nil, at: "com.x:video")
        #expect(!otherTitle)
        let removed = rules.set(nil, at: "COM.X:Video")
        #expect(removed)
        #expect(rules == KiwiHubWindowRules())
    }

    // MARK: - gui.json

    private func root(_ config: GuiConfig) throws -> [String: Any] {
        try #require(
            JSONSerialization.jsonObject(
                with: JSONEncoder().encode(config)
            ) as? [String: Any]
        )
    }

    @Test("the stored rules round-trip, and none stores nothing")
    func roundTrip() throws {
        let stored = ["com.x": "search", "com.x:A/b": "later"]
        var config = GuiConfig()
        config.appWide = AppWideSettings()
        let plain = try root(config)["kiwihub"] as? [String: Any]
        #expect(plain?["window_rule"] == nil)
        #expect(plain?["extra_window_rule"] == nil)
        config.appWide?.kiwiHubWindowRules =
            KiwiHubWindowRules(stored: stored, extra: "later")
        let written = try root(config)
        let group = written["kiwihub"] as? [String: Any]
        #expect(group?["window_rule"] as? [String: String] == stored)
        #expect(group?["extra_window_rule"] as? String == "later")
        let back = try JSONDecoder().decode(
            GuiConfig.self,
            from: JSONSerialization.data(withJSONObject: written)
        )
        #expect(back.appWide?.kiwiHubWindowRules.stored == stored)
        #expect(back.appWide?.kiwiHubWindowRules.storedExtra == "later")
    }

    // MARK: - The verbs

    @Test("set adds or replaces one rule, remove takes that one")
    func verbs() {
        let core = makeTestCore()
        let stored = { core.appWide.kiwiHubWindowRules.stored }
        #expect(core.execute(set, args: text("Com.X", "search")).isSuccess)
        #expect(
            core.execute(set, args: text("com.x", "always", "Video"))
                .isSuccess
        )
        #expect(stored() == ["com.x": "search", "com.x:Video": "always"])
        #expect(core.execute(set, args: text("com.x", "always")).isSuccess)
        #expect(stored() == ["com.x": "always", "com.x:Video": "always"])
        #expect(core.execute(remove, args: text("com.x")).isSuccess)
        #expect(stored() == ["com.x:Video": "always"])
        #expect(core.execute(remove, args: text("com.x", "Video")).isSuccess)
        #expect(stored().isEmpty)
    }

    @Test("the verbs refuse no app, an unknown rule and a missing one")
    func refusals() {
        let core = makeTestCore()
        let noApp = "expected an app's bundle id or process name"
        #expect(core.execute(set, args: []).error == noApp)
        #expect(
            core.execute(set, args: text("com.x:Video", "search")).error
                == noApp
        )
        #expect(core.execute(remove, args: text(" ")).error == noApp)
        let unknown = CommandResponse.expected(KiwiHubWindowRule.self).error
        #expect(core.execute(set, args: text("com.x")).error == unknown)
        #expect(
            core.execute(set, args: text("com.x", "never")).error == unknown
        )
        #expect(
            core.execute(remove, args: text("com.x", "Video")).error
                == "no KiwiHub window rule for com.x:Video"
        )
        #expect(core.execute(setExtra, args: []).error == unknown)
        #expect(core.execute(setExtra, args: text("never")).error == unknown)
        #expect(core.appWide.kiwiHubWindowRules == KiwiHubWindowRules())
    }

    @Test("a Lua-owned reload reads the rules init.lua sets now")
    func luaReloadReadsTheFile() throws {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("window-rules-\(UUID().uuidString)")
        )
        let write = { (lua: String) in
            try FileManager.default.createDirectory(
                at: core.configURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try lua.write(
                to: core.configURL,
                atomically: true,
                encoding: .utf8
            )
            core.loadConfig()
        }
        try write(
            """
            kiwihub.set_window_rule('com.x', 'search', 'Video')
            kiwihub.set_extra_window_rule('always')
            """
        )
        #expect(!core.isGuiManaged)
        #expect(
            core.appWide.kiwiHubWindowRules.stored
                == ["com.x:Video": "search"]
        )
        #expect(core.appWide.kiwiHubWindowRules.storedExtra == "always")
        try write("-- no rules\n")
        #expect(core.appWide.kiwiHubWindowRules == KiwiHubWindowRules())
    }

    // MARK: - The keep

    private static let path = [
        KeepRoot.appWide, "kiwihub", "window_rule", "com.x:A/b",
    ]

    /// The title is the user's own, so it may hold a slash.
    @Test("a kept rule is in gui.json, and a kept removal leaves it")
    func keepStores() throws {
        let core = try KeepFixture.core()
        let args = text("com.x", "search", "A/b")
        let id = KeepPointer.string(Self.path)
        let leaf = KeepFixture.report(core, set, args).changes?.touched.first
        #expect(leaf?.id == id)
        #expect(leaf?.owner == .appWide)
        #expect(leaf?.stored == false)
        let keep = {
            core.execute(KiwiCore.keepSettingsCommand, args: [.string(id)])
        }
        let inFile = {
            core.guiConfigStore.load()?.appWide?.kiwiHubWindowRules.stored
        }
        #expect(keep().isSuccess)
        #expect(inFile() == ["com.x:A/b": "search"])
        #expect(core.execute(remove, args: text("com.x", "A/b")).isSuccess)
        #expect(keep().isSuccess)
        #expect(inFile() == [:])
    }

    /// `search` is stored as an absent key.
    @Test("the extra windows' rule is kept, and so is its default")
    func extraIsKept() throws {
        let core = try KeepFixture.core()
        let id = KeepPointer.string([
            KeepRoot.appWide, "kiwihub", "extra_window_rule",
        ])
        for (value, inFile) in [("always", "always"), ("search", nil)] {
            let changes = KeepFixture.report(core, setExtra, text(value))
                .changes
            #expect(changes?.touched.map(\.id) == [id], "\(value)")
            #expect(changes?.touched.first?.notKeepable == nil, "\(value)")
            let kept = core.execute(
                KiwiCore.keepSettingsCommand,
                args: [.string(id)]
            )
            #expect(kept.isSuccess, "\(value)")
            let file = core.guiConfigStore.load()?.appWide
            #expect(file != nil)
            #expect(file?.kiwiHubWindowRules.storedExtra == inFile)
        }
    }

    @Test("a rule set and removed again is settled once reported")
    func clearedIsSettled() throws {
        let core = try KeepFixture.core()
        // `gui.json` stores the app-wide values.
        core.setAppWide(persisting: true) { $0.refusalSound.toggle() }
        var judge = core.keepJudge(judging: [Self.path])
        #expect(judge.verdict(of: Self.path)?.notKeepable == .unknown)
        judge.pathsAreReported = true
        #expect(judge.verdict(of: Self.path)?.stored == true)
        // Reported or not, a name that is no setting stays unknown.
        let other = [KeepRoot.appWide, "kiwihub", "nothing"]
        #expect(judge.verdict(of: other)?.notKeepable == .unknown)
    }
}
