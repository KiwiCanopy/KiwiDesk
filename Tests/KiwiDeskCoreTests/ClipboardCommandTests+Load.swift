import Foundation
import Testing

@testable import KiwiDeskCore

/// What Lua may do with the history, by who runs it (#4167).
extension ClipboardCommandTests {
    /// Runs the lines as `init.lua`, in a file of its own.
    private func load(_ lines: String...) throws {
        try FileManager.default.createDirectory(
            at: core.configURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try lines.joined(separator: "\n").write(
            to: core.configURL,
            atomically: true,
            encoding: .utf8
        )
        core.loadConfig()
    }

    /// Every verb that changes something, as Lua's `sets()` and
    /// `acts()`, which keep what each answered in `answers`.
    private static let all = """
        answers = ""
        local function ask(name, ...)
            local value, refused = clipboard[name](...)
            answers = answers .. name .. "=" .. tostring(refused) .. "\\n"
        end
        function sets()
            ask("set_remove_after", "month")
            ask("set_history_limit", 5000)
            ask("set_skip_larger_than", 7)
            ask("set_merge_within", 3)
            ask("set_skip_apps", "com.example.Vault", "Notes")
            ask("set_record_remote_copies", false)
        end
        function acts()
            ask("retry")
            ask("use_default_settings")
            ask("clear_history", "all", true)
            ask("switch_history", true)
            ask("switch_history", false)
        end
        """

    private var answers: [Substring] {
        core.lua?.global("answers").stringValue?.split(separator: "\n") ?? []
    }

    /// Nothing deleted, switched or saved.
    private func expectUntouched() async {
        #expect(core.isClipboardOn)
        #expect(await count() == 1)
        #expect(current["last_clear"] == .null)
        var untouched = ClipboardSettings()
        untouched.isEnabled = true
        #expect(file == untouched)
    }

    @Test("a line of init.lua sets for the session, and never acts")
    func body() async throws {
        await start("kiwi")
        try load(Self.all, "sets()", "acts()")
        #expect(answers.count == 11)
        #expect(answers.prefix(6).allSatisfy { $0.hasSuffix("=nil") })
        #expect(
            answers.dropFirst(6).allSatisfy {
                $0.contains("only when you ask for it")
            }
        )
        await expectUntouched()
        #expect(core.clipboardSettings == Self.changed)
        #expect(core.luaSetsClipboard(.historyLimit(0)))
        // Saved over init.lua's: the answer says it will not last.
        #expect(
            run("set_history_limit", .number(9)).data?.stringValue?
                .contains("deleted") == true
        )
        let harmless = run("set_merge_within", .number(1)).data?.stringValue
        #expect(harmless?.contains("init.lua") == true)
        #expect(harmless?.contains("deleted") == false)
        #expect(file?.historyLimit == 9)
        try load("-- nothing")
        #expect(core.clipboardSettings.historyLimit == 9)
        #expect(!core.luaSetsClipboard(.historyLimit(1)))
    }

    /// Whenever it comes: many follow a start or a reload long after
    /// the load itself is over.
    @Test("an event's callback is refused, inside a shortcut too")
    func eventCallback() async throws {
        await start("kiwi")
        try load(
            Self.all,
            "KiwiDesk.on(\"look_change\", function() sets() acts() end)"
        )
        let emit = { [core] in
            core.bus.emit(.lookChange, data: .null, luaArgs: [])
        }
        emit()
        #expect(answers.count == 11)
        #expect(answers.allSatisfy { $0.contains("shortcut") })
        let lua = try #require(core.lua)
        lua.register("emit") { _ in
            emit()
            return .value(.none)
        }
        let ref = try lua.makeFunction(body: "KiwiDesk.emit()").get()
        #expect(core.keys.call(ref: ref) == nil)
        #expect(answers.count == 22)
        #expect(answers.allSatisfy { $0.contains("shortcut") })
        await expectUntouched()
        #expect(!core.luaSetsClipboard(.historyLimit(1)))
    }

    /// The verb runs as the user's act, the event it sends as nobody's.
    @Test("an event that a shortcut's own verb sends is refused")
    func verbsEvent() async throws {
        await start("kiwi")
        try load(Self.all)
        // After the load, which announces the seeded layouts.
        let lua = try #require(core.lua)
        _ = try lua.run(
            "KiwiDesk.on(\"layout_change\", function() sets() acts() end)"
        ).get()
        #expect(answers.isEmpty)
        let isStack = core.state.workspaces[SpaceID("1")]?.mode == .stack
        let other = isStack ? "bsp" : "stack"
        core.runGestureLua("KiwiDesk.set_mode(\"1\", \"\(other)\")", "test")
        #expect(answers.count == 11)
        #expect(answers.allSatisfy { $0.contains("shortcut") })
        await expectUntouched()
    }

    /// A crafted body can run code as it compiles, and a shortcut that
    /// loads a profile compiles that profile's.
    @Test("a body that escapes its compile is refused")
    func escapingBody() async throws {
        await start("kiwi")
        try load(Self.all)
        let lua = try #require(core.lua)
        lua.register("compile") { [weak lua] _ in
            _ = lua?.makeFunction(
                body: "end, (function() sets() acts() end)(), function()"
            )
            return .value(.none)
        }
        core.runGestureLua("KiwiDesk.compile()", "test")
        #expect(answers.count == 11)
        #expect(answers.allSatisfy { $0.contains("shortcut") })
        await expectUntouched()
    }

    @Test("an exec callback that init.lua started is refused")
    func execCallback() async throws {
        await start("kiwi")
        try load(
            Self.all,
            "KiwiDesk.exec(\"true\", function() sets() acts() end)"
        )
        #expect(await pollUntil { answers.count == 11 })
        #expect(answers.allSatisfy { $0.contains("shortcut") })
        await expectUntouched()
    }

    @Test("a shortcut and a gesture save, and delete", arguments: [0, 1])
    func userAct(door: Int) async throws {
        await start("kiwi")
        try load(Self.all)
        let ask: (String) throws -> Void = { [core] code in
            guard door == 0 else { return core.runGestureLua(code, "test") }
            let ref = try #require(core.lua).makeFunction(body: code).get()
            #expect(core.keys.call(ref: ref) == nil)
        }
        try ask("sets()")
        #expect(answers.count == 6)
        #expect(answers.allSatisfy { $0.hasSuffix("=nil") })
        #expect(file == Self.changed)
        try ask("clipboard.switch_history(false)")
        #expect(!core.isClipboardOn)
        #expect(await pollUntil { !core.clipboardVault.hasHistory })
        // The next caller is no Lua code.
        #expect(core.clipboard.luaOrigin == nil)
        #expect(core.lua?.origin == nil)
    }
}
