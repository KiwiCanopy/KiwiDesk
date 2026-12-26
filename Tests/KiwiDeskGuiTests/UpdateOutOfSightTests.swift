import AppKit
import Sparkle
import Testing

@testable import KiwiDesk

/// An update that moves on while its window is closed (#4305):
/// nothing opens by itself, the mark comes back where the user is
/// needed, and the notes of the last update are not held back.
/// Driven through the production `UpdatePromptDriver`; nothing is
/// put on screen.
@MainActor
@Suite("Update out of sight (#4305)", .serialized)
struct UpdateOutOfSightTests {
    private final class Log {
        var presented = 0
        var open = true
        var steps = 0
        var replies: [SPUUserUpdateChoice] = []
        var acks = 0
    }

    private func driver() -> (UpdatePromptDriver, Log) {
        let log = Log()
        let driver = UpdatePromptDriver(
            hostBundle: Bundle.main,
            delegate: UpdatePromptPolicy()
        )
        driver.presents = { _ in log.presented += 1 }
        driver.isOpen = { _ in log.open }
        driver.isInSight = { _ in log.open }
        driver.onMenuStepChanged = { log.steps += 1 }
        driver.startCheck = {}
        driver.sparkleError = { _, _ in Issue.record("Sparkle's alert") }
        driver.sparkleReadyToInstall = {
            Issue.record("Sparkle's prompt")
            return .dismiss
        }
        driver.seenRecord = WhatsNewRecord(
            makeScratchDefaults().defaults
        )
        return (driver, log)
    }

    /// A user's own offer, shown once, its download started.
    private func downloading(
        _ driver: UpdatePromptDriver,
        _ log: Log
    ) throws -> UpdateSession {
        driver.showUpdateFound(
            try AppcastItemFixture.item("9999.1.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        #expect(log.presented == 1)
        let session = try #require(driver.window?.session)
        session.download()
        driver.showDownloadInitiated {}
        return session
    }

    private static let failure = NSError(domain: NSURLErrorDomain, code: -1)

    @Test("a ready update out of sight brings the mark back")
    func readyMarks() throws {
        let (driver, log) = driver()
        _ = try downloading(driver, log)
        log.open = false
        #expect(!driver.prompts.updatePending)
        driver.showReady { log.replies.append($0) }
        #expect(driver.prompts.updatePending)
        #expect(log.presented == 1)
        #expect(driver.menuStep == .ready)
        // The row's press opens it and installs nothing.
        #expect(!driver.dropParkedOffer())
        #expect(driver.focusOpenWindow())
        #expect(log.presented == 2)
        #expect(!driver.prompts.updatePending)
        #expect(log.replies == [.install])
    }

    /// In sight it takes no mark, and never the keyboard: its
    /// button answers Return.
    @Test("a ready update in sight neither marks nor comes forward")
    func readyInSightStays() throws {
        let (driver, log) = driver()
        _ = try downloading(driver, log)
        driver.showReady { _ in }
        #expect(!driver.prompts.updatePending)
        #expect(log.presented == 1)
    }

    /// Covered, not closed: the user has not seen it either, until
    /// the window comes back into sight.
    @Test("a covered window marks, and seeing it clears the mark")
    func coveredWindowMarks() throws {
        let (driver, log) = driver()
        _ = try downloading(driver, log)
        driver.isInSight = { _ in false }
        driver.showReady { _ in }
        #expect(driver.prompts.updatePending)
        #expect(log.presented == 1)
        try #require(driver.window).onSeen()
        #expect(!driver.prompts.updatePending)
    }

    @Test("a failure opens nothing that was closed")
    func failureMarks() throws {
        let (driver, log) = driver()
        _ = try downloading(driver, log)
        log.open = false
        driver.showUpdaterError(Self.failure) { log.acks += 1 }
        #expect(driver.prompts.updatePending)
        #expect(log.presented == 1)
        #expect(log.acks == 0)
        #expect(driver.menuStep == .failed)
        log.open = true
        driver.showUpdaterError(Self.failure) { log.acks += 1 }
        #expect(log.presented == 2)
    }

    /// The quit watch fails the install with no word from Sparkle,
    /// so the mark cannot hang on one of its callbacks.
    @Test("a stalled quit out of sight brings the mark back")
    func stalledQuitMarks() throws {
        let (driver, log) = driver()
        let session = try downloading(driver, log)
        session.armQuitWatch = { _ in }
        driver.showReady { _ in }
        session.install()
        driver.showInstallingUpdate(
            withApplicationTerminated: false
        ) {}
        log.open = false
        session.quitStalled()
        #expect(session.phase == .failed(.quit))
        #expect(driver.prompts.updatePending)
        #expect(log.presented == 1)
    }

    /// Held for days, a closed offer must not take the place of
    /// the notes "What's new" was asked for.
    @Test("only an offer on screen outranks What's new")
    func onlyAnOpenOfferOutranks() throws {
        let (driver, log) = driver()
        #expect(!driver.offerOpen)
        _ = try downloading(driver, log)
        #expect(driver.offerOpen)
        log.open = false
        #expect(!driver.offerOpen)
    }

    /// Try Again answered after its window was closed: another
    /// build waits behind the mark, "up to date" just ends.
    @Test("a retry's answer never opens a closed window")
    func retryAnswersQuietly() throws {
        let (driver, log) = driver()
        try retry(driver, log)
        log.open = false
        driver.showUpdateFound(
            try AppcastItemFixture.item("9999.2.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { _ in }
        #expect(log.presented == 1)
        #expect(driver.prompts.updatePending)
        #expect(driver.menuStep == .available)

        let (other, quiet) = self.driver()
        try retry(other, quiet)
        quiet.open = false
        other.showUpdateNotFoundWithError(
            NSError(
                domain: SUSparkleErrorDomain,
                code: Int(SUError.noUpdateError.rawValue),
                userInfo: [
                    SPUNoUpdateFoundReasonKey: NSNumber(
                        value: SPUNoUpdateFoundReason.onLatestVersion
                            .rawValue
                    )
                ]
            )
        ) { quiet.acks += 1 }
        #expect(quiet.acks == 1)
        #expect(other.pendingUpToDate == nil)
        // Closed while the list was still loading.
        other.showUpToDate(next: nil) { quiet.acks += 1 }
        #expect(quiet.acks == 2)
        #expect(other.upToDate == nil)
    }

    /// Any other no-update reason is Sparkle's own alert, which an
    /// abandoned retry must not raise either; a cancelled one stays
    /// abandoned though its window was opened again.
    @Test("an abandoned retry raises no alert of Sparkle's")
    func abandonedRetryStaysQuiet() throws {
        let (driver, log) = driver()
        driver.sparkleNotFound = { _, _ in Issue.record("an alert") }
        try retry(driver, log)
        try #require(driver.window).session.cancel()
        #expect(log.open)
        driver.showUpdateNotFoundWithError(
            NSError(
                domain: SUSparkleErrorDomain,
                code: Int(SUError.noUpdateError.rawValue)
            )
        ) { log.acks += 1 }
        #expect(log.acks == 1)
    }

    /// A retry can land straight on a ready update, with no ready
    /// prompt of Sparkle's to mark it.
    @Test("a retry that finds it installing marks a closed window")
    func refoundReadyMarks() throws {
        let (driver, log) = driver()
        try retry(driver, log)
        log.open = false
        driver.showUpdateFound(
            try AppcastItemFixture.item("9999.1.0"),
            userInitiated: true,
            stage: .installing
        ) { _ in }
        #expect(driver.menuStep == .ready)
        #expect(driver.prompts.updatePending)
        #expect(log.presented == 1)
    }

    /// The found offer can beat the cancellation Sparkle hands
    /// over; a cancelled retry turns it down.
    @Test("a cancelled retry turns its find down")
    func cancelledRetryDismisses() throws {
        let (driver, log) = driver()
        try retry(driver, log)
        let window = try #require(driver.window)
        window.session.cancel()
        var again: [SPUUserUpdateChoice] = []
        driver.showUpdateFound(
            try AppcastItemFixture.item("9999.2.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { again.append($0) }
        #expect(again == [.dismiss])
        #expect(driver.window === window)
        #expect(log.presented == 1)
        driver.dismissUpdateInstallation()
        #expect(driver.window == nil)
    }

    /// Fails the download in sight, then presses Try Again up to
    /// the point where its fresh check runs.
    private func retry(_ driver: UpdatePromptDriver, _ log: Log) throws {
        let session = try downloading(driver, log)
        driver.showUpdaterError(Self.failure) {}
        session.tryAgain()
        driver.dismissUpdateInstallation()
        driver.updateCycleFinished()
        #expect(session.retry == .checking)
        log.presented = 1
    }

    /// The row's retitle hangs on the nudge: a step told and an
    /// offer that opens or goes.
    @Test("the driver tells the row of each step and each offer")
    func stepsAreTold() throws {
        let (driver, log) = driver()
        #expect(driver.menuStep == nil)
        let session = try downloading(driver, log)
        #expect(driver.menuStep == .downloading(percent: nil))
        let before = log.steps
        session.preparing()
        #expect(log.steps == before + 1)
        #expect(driver.menuStep == .preparing)
        driver.dismissUpdateInstallation()
        #expect(log.steps > before + 1)
        #expect(driver.menuStep == nil)
    }
}
