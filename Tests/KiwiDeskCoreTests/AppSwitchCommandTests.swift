import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The app-wide switches (#4366): what each hands on, and what it
/// refuses. The login item, the language store and the update channel
/// are fakes.
@Suite("App switch commands (#4366)")
@MainActor
struct AppSwitchCommandTests {
    private func run(
        _ core: KiwiCore,
        _ command: String,
        _ args: JSONValue...
    ) -> CommandResponse {
        core.execute(command, args: args)
    }

    @Test("set_language takes a shipped code or system, nothing else")
    func language() {
        let core = makeTestCore()
        var picked: [String?] = []
        core.appVerbs.setLanguage = { picked.append($0) }
        for code in ["de", "en", "system"] {
            #expect(run(core, "set_language", .string(code)).isSuccess)
        }
        #expect(picked == ["de", "en", nil])
        let wrong = run(core, "set_language", .string("klingon"))
        // English has no catalog of its own, so the list adds it.
        #expect(wrong.error?.hasPrefix("expected system|en|") == true)
        #expect(!core.execute("set_language").isSuccess)
        #expect(picked.count == 3)
    }

    @Test("set_app_appearance hands the choice over")
    func appearance() {
        let core = makeTestCore()
        var picked: [AppearanceChoice] = []
        core.uiBridge.onSetAppAppearance = { picked.append($0) }
        #expect(run(core, "set_app_appearance", .string("dark")).isSuccess)
        #expect(!run(core, "set_app_appearance", .string("blue")).isSuccess)
        #expect(picked == [.dark])
    }

    @Test("the update switch says why it cannot turn")
    func autoInstall() {
        let core = makeTestCore()
        let verb = "set_install_updates_automatically"
        var asked: [Bool] = []
        for (answer, words) in [
            (AutoInstallAnswer.kept(true), nil),
            (.kept(false), "did not change"),
            (.checksOff, "checks for them by itself"),
            (.managed(by: "Homebrew"), "through Homebrew"),
            (.unavailable, "not available"),
        ] as [(AutoInstallAnswer, String?)] {
            core.uiBridge.onSetInstallUpdatesAutomatically = {
                asked.append($0)
                return answer
            }
            let reply = run(core, verb, .bool(true))
            #expect(reply.isSuccess == (words == nil))
            if let words {
                #expect(reply.error?.contains(words) == true)
            }
        }
        #expect(!run(core, verb, .string("maybe")).isSuccess)
        #expect(asked.count == 5)
    }

    private func login(
        _ core: KiwiCore,
        _ enabled: Bool
    ) async -> CommandResponse {
        let request = CommandRequest(
            command: KiwiCore.setOpenAtLoginCommand,
            args: [.bool(enabled)]
        )
        switch core.socketAnswer(request) {
        case .later(let work): return await work.value
        case .now(let reply), .nowThen(let reply, _): return reply
        }
    }

    private func status(
        _ level: AutoStartLevel,
        unavailable: LoginItemUnavailable? = nil,
        requiresApproval: Bool = false
    ) -> AutoStartStatus {
        AutoStartStatus(
            level: level,
            unavailable: unavailable,
            requiresApproval: requiresApproval
        )
    }

    @Test("set_open_at_login answers what macOS made of it")
    func openAtLogin() async {
        let core = makeTestCore()
        var written: [Bool] = []
        var heard = 0
        core.settingsLink.onAutoStartChanged = { heard += 1 }
        for (enabled, after, state) in [
            (true, status(.atLogin), "on"),
            (
                true, status(.atLogin, requiresApproval: true),
                "requires_approval"
            ),
            (false, status(.off), "off"),
        ] {
            core.appVerbs.writeLoginItem = {
                written.append($0)
                return after
            }
            let reply = await login(core, enabled)
            #expect(reply.data == .object(["state": .string(state)]))
        }
        #expect(written == [true, true, false])
        #expect(heard == 3)
        // macOS kept the old state.
        core.appVerbs.writeLoginItem = { _ in self.status(.off) }
        #expect(await !login(core, true).isSuccess)
    }

    @Test("a copy, a service or a test desk that owns the login refuses")
    func openAtLoginRefused() async {
        let core = makeTestCore()
        var written = 0
        core.appVerbs.writeLoginItem = { _ in
            written += 1
            return self.status(.atLogin)
        }
        for (before, words) in [
            (status(.off, unavailable: .notBundled), "only the KiwiDesk app"),
            (status(.off, unavailable: .translocated), "Applications"),
            (status(.atLoginWithAutoRestart), "service stop"),
        ] {
            core.appVerbs.readAutoStart = { before }
            let reply = await login(core, true)
            #expect(reply.error?.contains(words) == true)
        }
        core.appVerbs.onTestDesk = true
        core.appVerbs.readAutoStart = { self.status(.off) }
        #expect(
            await login(core, true).error?.contains(TestDesk.variable)
                == true
        )
        #expect(written == 0)
    }
}
