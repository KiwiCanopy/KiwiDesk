import Foundation
import Testing

@testable import KiwiDeskCore

/// `open_whats_new` and `check_for_updates` (#4185): dispatched
/// UI-bridge verbs whose hooks answer with structure, which Core
/// words as the reply. The GUI half — what each answer means — is
/// `WhatsNewVersionTests` and `UserUpdateCheckTests`.
@Suite("What's New and update verbs", .serialized)
@MainActor
struct UpdateVerbTests {
    private func makeCore() -> KiwiCore {
        makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwidesk-tests-\(UUID().uuidString)")
        )
    }

    @Test("open_whats_new hands the version over and names what came forward")
    func opensOnTheVersion() {
        let core = makeCore()
        var asked: [String?] = []
        core.uiBridge.onOpenWhatsNew = {
            asked.append($0)
            return .opened(.owedNotes)
        }
        let named = core.execute("open_whats_new", args: [.string("6.4.0")])
        let bare = core.execute("open_whats_new")
        #expect(asked == ["6.4.0", nil])
        #expect(named.isSuccess)
        #expect(bare.data == .object(["front": .string("owed_notes")]))
    }

    @Test("open_whats_new refuses what the GUI refuses")
    func whatsNewRefusals() {
        let core = makeCore()
        let answers: [WhatsNewAnswer] = [
            .unknownVersion, .notesNotLoaded, .unavailable,
        ]
        for answer in answers {
            core.uiBridge.onOpenWhatsNew = { _ in answer }
            let response = core.execute(
                "open_whats_new",
                args: [.string("1.0.0")]
            )
            #expect(!response.isSuccess, Comment(rawValue: "\(answer)"))
        }
        core.uiBridge.onOpenWhatsNew = { _ in .unknownVersion }
        let unknown = core.execute("open_whats_new", args: [.string("1.0.0")])
        #expect(unknown.error?.contains("1.0.0") == true)
    }

    @Test("check_for_updates reports the check and refuses the rest")
    func checkAnswers() {
        let core = makeCore()
        var checks = 0
        core.uiBridge.onCheckForUpdates = {
            checks += 1
            return .started
        }
        let started = core.execute("check_for_updates")
        #expect(checks == 1)
        #expect(started.data == .object(["result": .string("checking")]))
        core.uiBridge.onCheckForUpdates = { .fronted }
        #expect(
            core.execute("check_for_updates").data
                == .object(["result": .string("window_fronted")])
        )
        core.uiBridge.onCheckForUpdates = { .managed(by: "Homebrew") }
        let managed = core.execute("check_for_updates")
        #expect(!managed.isSuccess)
        #expect(managed.error?.contains("Homebrew") == true)
        for answer in [UpdateCheckAnswer.busy, .unavailable] {
            core.uiBridge.onCheckForUpdates = { answer }
            #expect(!core.execute("check_for_updates").isSuccess)
        }
    }

    @Test("A version that is no string is refused before the GUI is asked")
    func badVersionRefused() {
        let core = makeCore()
        var asked = 0
        core.uiBridge.onOpenWhatsNew = { _ in
            asked += 1
            return .opened(.release)
        }
        let bad: [JSONValue] = [.string(""), .bool(true), .object([:])]
        for arg in bad {
            #expect(!core.execute("open_whats_new", args: [arg]).isSuccess)
        }
        #expect(asked == 0)
    }

    @Test("An unwired hook refuses rather than answering ok")
    func unwiredRefuses() {
        let core = makeCore()
        #expect(!core.execute("open_whats_new").isSuccess)
        #expect(!core.execute("check_for_updates").isSuccess)
    }

    @Test("Lua reaches both verbs through the dispatcher")
    func luaReaches() throws {
        let core = makeCore()
        let lua = try #require(LuaInterpreter())
        core.registerLuaAPI(on: lua)
        var opened = 0
        var checked = 0
        core.uiBridge.onOpenWhatsNew = { _ in
            opened += 1
            return .opened(.release)
        }
        core.uiBridge.onCheckForUpdates = {
            checked += 1
            return .started
        }
        _ = lua.run("KiwiDesk.open_whats_new('6.4.0')")
        _ = lua.run("KiwiDesk.check_for_updates()")
        // The counters discriminate: the typo guard turns an
        // unregistered verb into a no-op, not a Lua error.
        #expect(opened == 1)
        #expect(checked == 1)
    }
}
