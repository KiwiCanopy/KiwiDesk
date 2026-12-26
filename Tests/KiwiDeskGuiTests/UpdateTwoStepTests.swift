import Foundation
import Sparkle
import Testing

@testable import KiwiDesk

/// Download, then Install and Relaunch (#4305): Sparkle's ready
/// prompt waits for the second press, and no path but that press
/// answers it. Driven without Sparkle.
@MainActor
@Suite("Update in two steps (#4305)")
struct UpdateTwoStepTests {
    private final class Log {
        var replies: [SPUUserUpdateChoice] = []
        var ready: [SPUUserUpdateChoice] = []
        var acks = 0
        var cancels = 0
        var hides = 0
        var ends = 0
        var recorded = 0
        var steps = 0
    }

    private func session(
        _ stage: SPUUserUpdateStage = .notDownloaded
    ) -> (UpdateSession, Log) {
        let log = Log()
        let session = UpdateSession(
            reply: { log.replies.append($0) },
            stage: stage
        )
        session.hide = { log.hides += 1 }
        session.end = { log.ends += 1 }
        session.onInstalling = { log.recorded += 1 }
        session.onStepChanged = { log.steps += 1 }
        return (session, log)
    }

    @Test("the ready prompt waits for the second press")
    func readyWaits() {
        let (session, log) = session()
        session.install()
        #expect(session.phase == .found)
        session.download()
        session.preparing()
        session.ready { log.ready.append($0) }
        #expect(session.phase == .ready)
        #expect(session.installsAtQuit)
        #expect(log.ready.isEmpty)
        #expect(log.recorded == 0)
        session.install()
        session.install()
        #expect(log.ready == [.install])
        #expect(log.recorded == 1)
        #expect(session.phase == .installing)
    }

    /// Later keeps the question, so the row opens the same offer.
    @Test("Later on a ready update hides it unanswered")
    func laterKeepsReady() {
        let (session, log) = session()
        session.download()
        session.ready { log.ready.append($0) }
        session.later()
        session.close()
        #expect(log.hides == 2)
        #expect(log.ends == 0)
        #expect(log.ready.isEmpty)
        #expect(session.phase == .ready)
    }

    /// The acknowledgement alone ends the session: the prompt
    /// answered beside it would abort it twice.
    @Test("an installer that dies while it waits drops the prompt")
    func failureDropsThePrompt() {
        let (session, log) = session()
        session.download()
        session.ready { log.ready.append($0) }
        session.failed { log.acks += 1 }
        #expect(session.phase == .failed(.install))
        session.install()
        session.later()
        #expect(log.acks == 1)
        #expect(log.ready.isEmpty)
    }

    /// Automatic install already fetched it and its installer
    /// waits: one press, answering the offer itself.
    @Test("an update already installing opens as ready")
    func resumedInstallOpensReady() {
        let (session, log) = session(.installing)
        #expect(session.phase == .ready)
        #expect(session.installsAtQuit)
        session.download()
        #expect(log.replies.isEmpty)
        session.install()
        #expect(log.replies == [.install])
        #expect(log.recorded == 1)
    }

    /// A kept download still has its installer to start, so it
    /// promises no install at quit; the press covers both of
    /// Sparkle's questions and records only at the second.
    @Test("a kept download takes one press for both questions")
    func keptDownloadTakesOnePress() {
        let (session, log) = session(.downloaded)
        #expect(session.phase == .ready)
        #expect(!session.installsAtQuit)
        session.install()
        #expect(session.phase == .preparing)
        #expect(log.replies == [.install])
        #expect(log.recorded == 0)
        session.ready { log.ready.append($0) }
        #expect(log.ready == [.install])
        #expect(log.recorded == 1)
        #expect(session.phase == .installing)
    }

    /// A press must not relaunch KiwiDesk after work it did not
    /// ask for: a broken delta's full download, or a retry.
    @Test("a new download or a failure takes the press back")
    func pressExpires() {
        let (fallback, log) = session(.downloaded)
        fallback.install()
        fallback.downloadStarted {}
        fallback.ready { log.ready.append($0) }
        #expect(fallback.phase == .ready)
        let (failed, other) = session(.downloaded)
        failed.install()
        failed.failed {}
        failed.ready { other.ready.append($0) }
        #expect(failed.phase == .ready)
        #expect(log.ready.isEmpty)
        #expect(other.ready.isEmpty)
    }

    @Test("a retry that finds it installing waits for the press")
    func refoundInstallingWaits() {
        let (session, log) = session()
        session.download()
        session.failed {}
        session.tryAgain()
        session.refound(stage: .installing) { log.ready.append($0) }
        #expect(session.phase == .ready)
        #expect(log.ready.isEmpty)
        session.refound(stage: .downloaded) { log.ready.append($0) }
        #expect(session.phase == .preparing)
        #expect(log.ready == [.install])
    }

    /// Cancel reaches a Try Again at each point of its check, and
    /// one whose cancellation is still to come ends on arrival.
    @Test("Cancel ends a retry wherever its check stands")
    func cancelEndsARetry() {
        func retrying() -> (UpdateSession, Log) {
            let (session, log) = session()
            session.download()
            session.failed {}
            session.tryAgain()
            #expect(session.canCancel)
            return (session, log)
        }
        let (acknowledging, first) = retrying()
        acknowledging.cancel()
        // Sparkle's own dismiss closes the window.
        #expect(!acknowledging.dismissed())
        #expect(first.ends == 0)
        let (waiting, second) = retrying()
        #expect(waiting.dismissed())
        waiting.close()
        #expect(second.ends == 0)
        waiting.cancel()
        #expect(second.ends == 1)
        let (checking, third) = retrying()
        #expect(checking.dismissed())
        checking.cycleEnded()
        checking.cancel()
        #expect(third.hides == 1)
        #expect(third.ends == 0)
        #expect(!checking.canCancel)
        checking.checkStarted { third.cancels += 1 }
        #expect(third.cancels == 1)
    }

    /// Sparkle's cancellation does nothing once its feed has
    /// loaded, so the press itself must outlive it.
    @Test("a cancelled retry stays cancelled whatever comes next")
    func cancelledRetryStaysCancelled() {
        let (session, log) = session()
        session.download()
        session.failed {}
        session.tryAgain()
        #expect(session.dismissed())
        session.cycleEnded()
        session.checkStarted { log.cancels += 1 }
        session.cancel()
        #expect(log.cancels == 1)
        #expect(log.hides == 1)
        #expect(session.cancelRequested)
        session.failed { log.acks += 1 }
        #expect(log.acks == 1)
        #expect(!session.phase.needsUser)
        #expect(!session.dismissed())
    }

    /// Sparkle can report the installer's exit after its timeout.
    @Test("a second error keeps the installation's words")
    func secondErrorKeepsTheStep() {
        let (session, _) = session()
        session.download()
        session.preparing()
        session.failed {}
        session.failed {}
        #expect(session.phase == .failed(.install))
    }

    /// The row's percent is whole, so a chunk that moves none
    /// nudges nothing.
    @Test("a step is told once per whole percent")
    func stepsAreWholePercents() {
        let (session, log) = session()
        session.downloadStarted {}
        #expect(
            UpdateMenuStep(session.phase) == .downloading(percent: nil)
        )
        session.downloadExpects(1000)
        let before = log.steps
        session.downloadReceived(454)
        session.downloadReceived(1)
        #expect(log.steps == before + 1)
        #expect(
            UpdateMenuStep(session.phase) == .downloading(percent: 45)
        )
        session.downloadReceived(5000)
        #expect(
            UpdateMenuStep(session.phase) == .downloading(percent: 100)
        )
    }
}
