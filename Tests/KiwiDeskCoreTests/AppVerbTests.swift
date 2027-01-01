import Foundation
import Testing

@testable import KiwiDeskCore

/// The verbs that open one of KiwiDesk's own windows, and `quit_kiwidesk`
/// (#4365): each raises its own hook, and the quit waits for the
/// reply. `UIBridgeParityTests` holds the GUI's wiring.
@Suite("App verbs (#4365)")
@MainActor
struct AppVerbTests {
    @Test("each opening verb raises its own hook, once")
    func opens() {
        let core = makeTestCore()
        var raised: [String] = []
        core.uiBridge.onOpenConfigIssues = { raised.append("issues") }
        core.uiBridge.onOpenTour = { raised.append("tour") }
        core.uiBridge.onReportProblem = {
            raised.append($0.absoluteString)
        }
        #expect(core.execute("open_config_issues").isSuccess)
        #expect(core.execute(KiwiCore.openTourCommand).isSuccess)
        #expect(core.execute(KiwiCore.reportProblemCommand).isSuccess)
        // The form as it stands without a saved log.
        #expect(
            raised == [
                "issues", "tour",
                core.problemReport.formURL.absoluteString,
            ]
        )
    }

    @Test("the quit is left to run after the reply")
    func quitAfterReply() {
        let core = makeTestCore()
        var quits = 0
        core.uiBridge.onQuitKiwidesk = { .ready { quits += 1 } }
        let answer = core.socketAnswer(
            CommandRequest(command: KiwiCore.quitKiwiDeskCommand)
        )
        guard case .nowThen(let reply, let act) = answer else {
            Issue.record("the quit did not wait for its reply")
            return
        }
        #expect(reply.isSuccess)
        #expect(quits == 0)
        act()
        #expect(quits == 1)
    }

    /// A menu row calling `execute` has no reply to wait for.
    @Test("with no socket the quit runs after the call returned")
    func directQuit() async {
        let core = makeTestCore()
        var quits = 0
        core.uiBridge.onQuitKiwidesk = { .ready { quits += 1 } }
        #expect(core.execute(KiwiCore.quitKiwiDeskCommand).isSuccess)
        #expect(quits == 0)
        #expect(await pollUntil { quits == 1 })
        #expect(core.appVerbs.deferred == nil)
    }

    @Test("unsaved edits in Settings refuse the quit")
    func quitRefused() {
        let core = makeTestCore()
        for (answer, words) in [
            (QuitAnswer.unsavedDraft, KiwiCore.unsavedDraft),
            (.unavailable, "this copy cannot be quit by a command"),
        ] {
            core.uiBridge.onQuitKiwidesk = { answer }
            let reply = core.socketAnswer(
                CommandRequest(command: KiwiCore.quitKiwiDeskCommand)
            )
            guard case .now(let response) = reply else {
                Issue.record("a refused quit left an act")
                continue
            }
            #expect(response.error == words)
        }
    }
}
