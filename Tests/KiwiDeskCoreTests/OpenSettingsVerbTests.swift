import Foundation
import Testing

@testable import KiwiDeskCore

/// The `open_settings` UI-bridge verb (#678 item 18): the bindable
/// "Open Settings" action, raising a Core hook the GUI wires to the
/// Settings window. It is dispatched (#4184), so the CLI and the
/// socket reach it through `execute`, and Lua through the same
/// dispatcher. Seeded on `⌃⌥,` since #1381
/// (`DefaultKeybindingsTests` ▸ `seedsOpenSettings`).
@Suite("open_settings verb", .serialized)
@MainActor
struct OpenSettingsVerbTests {
    private func makeCore() -> KiwiCore {
        let dir =
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwidesk-tests-\(UUID().uuidString)"
            )
        return makeTestCore(configDirectory: dir)
    }

    @Test("KiwiDesk.open_settings() fires the UI hook")
    func firesHook() throws {
        let core = makeCore()
        let lua = try #require(LuaInterpreter())
        core.registerLuaAPI(on: lua)
        var fired = 0
        core.uiBridge.onOpenSettings = { _ in
            fired += 1
            return true
        }
        let result = lua.run("KiwiDesk.open_settings()")
        guard case .success = result else {
            Issue.record("open_settings run failed: \(result)")
            return
        }
        // The counter is the whole discriminator, and the
        // `.success` arm above cannot stand in for it: the typo
        // guard's `__index` metamethod turns an UNREGISTERED
        // verb into a reporting no-op rather than a Lua error,
        // so dropping the registration still runs clean
        // (guard-prover, 2026-08-12).
        #expect(fired == 1)
    }

    /// The CLI's and the socket's door: a command the dispatcher
    /// did not recognise would answer a refusal and fire nothing.
    @Test("execute(\"open_settings\") fires the UI hook")
    func dispatchFiresHook() {
        let core = makeCore()
        var fired = 0
        core.uiBridge.onOpenSettings = { _ in
            fired += 1
            return true
        }
        let response = core.execute("open_settings")
        #expect(response.isSuccess)
        #expect(fired == 1)
    }

    @Test("a page is handed over, a wrong one is refused")
    func pages() {
        let core = makeCore()
        var asked: [SettingsPage?] = []
        core.uiBridge.onOpenSettings = {
            asked.append($0)
            return true
        }
        for page in SettingsPage.allCases {
            let reply = core.execute(
                "open_settings",
                args: [.string(page.rawValue)]
            )
            #expect(reply.isSuccess)
        }
        #expect(asked == SettingsPage.allCases)
        for wrong: JSONValue in [.string("advanced"), .string(""), .number(1)]
        {
            let reply = core.execute("open_settings", args: [wrong])
            #expect(
                reply.error
                    == CommandResponse.expected(
                        SettingsPage.self
                    ).error
            )
        }
        #expect(asked.count == SettingsPage.allCases.count)
    }

    @Test("a page the window hides is refused")
    func hiddenPage() {
        let core = makeCore()
        core.uiBridge.onOpenSettings = { $0 != .general }
        #expect(
            !core.execute("open_settings", args: [.string("general")])
                .isSuccess
        )
        #expect(core.execute("open_settings").isSuccess)
    }
}
