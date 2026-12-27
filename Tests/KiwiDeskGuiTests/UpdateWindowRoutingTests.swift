import AppKit
import Sparkle
import Testing

@testable import KiwiDesk

/// The driver hands a found update to KiwiDesk's own window and
/// every phase after it (#1542), through the production
/// `UpdatePromptDriver`: a scheduled offer waits behind the mark
/// (#1013), a user's own check comes forward (#1011). Nothing is
/// put on screen — the present step is recorded.
@MainActor
@Suite(
    "Update window routing (#1542)",
    .serialized
)
struct UpdateWindowRoutingTests {
    private final class Log {
        var presented = 0
        /// Whether the offer's window counts as up.
        var open = true
        var replies: [SPUUserUpdateChoice] = []
        var sparkleErrors = 0
        var sparklePrompts = 0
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
        driver.seenRecord = WhatsNewRecord(
            makeScratchDefaults().defaults
        )
        // Sparkle's alert is modal: a routing regression must red
        // on the record, never block on the real thing.
        driver.sparkleError = { _, _ in log.sparkleErrors += 1 }
        driver.sparkleReadyToInstall = {
            log.sparklePrompts += 1
            return .dismiss
        }
        return (driver, log)
    }

    private static func notes(_ item: String) -> String {
        """
        {"format":1,"summary":"S.","sections":\
        [{"type":"new","title":"New","items":["\(item)"]}]}
        """
    }

    private static func offer(_ version: String) throws -> SUAppcastItem {
        try AppcastItemFixture.item(
            version,
            notes: notes("in \(version)")
        )
    }

    @Test("a scheduled offer waits behind the mark")
    func scheduledWaits() throws {
        let (driver, log) = driver()
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: false,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        #expect(driver.held != nil)
        #expect(log.presented == 0)
        #expect(driver.prompts.updatePending)
        // The row's check brings it forward and clears the mark.
        driver.showUpdateInFocus()
        #expect(log.presented == 1)
        #expect(!driver.prompts.updatePending)
    }

    @Test("a user's own check comes forward")
    func userCheckPresents() throws {
        let (driver, log) = driver()
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        #expect(log.presented == 1)
        #expect(!driver.prompts.updatePending)
    }

    /// The offer merges every loaded item newer than the running
    /// version, so a skipped release's entries arrive labelled.
    @Test("the offer merges the loaded appcast")
    func offerMergesTheAppcast() throws {
        let (driver, log) = driver()
        driver.loadedItems = [
            try Self.offer("9999.0.5"), try Self.offer("9999.1.0"),
        ]
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        let digest = try #require(driver.held?.offer.digest)
        #expect(digest.versions == ["9999.1.0", "9999.0.5"])
        #expect(
            digest.groups.first?.entries.map(\.text)
                == ["in 9999.1.0", "in 9999.0.5"]
        )
    }

    /// Each phase after the offer lands in the window's session,
    /// and Sparkle's teardown closes the window.
    @Test("the phases route to the window, and dismiss closes it")
    func phasesRoute() throws {
        let (driver, log) = driver()
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        let session = try #require(driver.held?.session)
        session.download()
        #expect(log.replies == [.install])
        driver.showDownloadInitiated {}
        driver.showDownloadDidReceiveExpectedContentLength(10)
        driver.showDownloadDidReceiveData(ofLength: 4)
        #expect(session.phase == .downloading(received: 4, expected: 10))
        driver.showDownloadDidStartExtractingUpdate()
        #expect(session.phase == .preparing)
        driver.showInstallingUpdate(
            withApplicationTerminated: true,
            retryTerminatingApplication: {}
        )
        #expect(session.phase == .installing)
        driver.dismissUpdateInstallation()
        #expect(driver.held == nil)
    }

    /// Titled, not tiled, not miniaturizable, closable — and the
    /// close is Later, answered by the session rather than AppKit.
    @Test("the window's shape, and its close means Later")
    func windowShape() throws {
        let (driver, log) = driver()
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: false,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        let controller = try #require(
            driver.held?.surface as? UpdateWindowController
        )
        let window = controller.makeWindow()
        #expect(window.styleMask.contains(.titled))
        #expect(window.styleMask.contains(.closable))
        #expect(!window.styleMask.contains(.miniaturizable))
        #expect(!window.styleMask.contains(.resizable))
        #expect(window.identifier == nil)
        #expect(!controller.windowShouldClose(window))
        #expect(log.replies == [.dismiss])
        #expect(driver.held == nil)
    }

    /// Sparkle's own entry points, not the flat overload: the
    /// download's cancel reaches the window, and Sparkle's ready
    /// prompt waits there for the second press (#4305).
    @Test("the overrides route to the window")
    func overridesRoute() throws {
        let (driver, log) = driver()
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        let session = try #require(driver.held?.session)
        session.download()
        driver.showDownloadInitiated {}
        #expect(session.canCancel)
        var ready: [SPUUserUpdateChoice] = []
        driver.showReady { ready.append($0) }
        #expect(log.sparklePrompts == 0)
        #expect(session.phase == .ready)
        #expect(ready.isEmpty)
        session.install()
        #expect(ready == [.install])
        #expect(session.phase == .installing)
    }

    /// Install and Relaunch records the offered version as read
    /// (#1542) and carries its notes across the relaunch, which
    /// "What's new" narrates (#1667); Download records nothing,
    /// since the install may come at a quit instead (#4305).
    @Test("only the second press records the notes as read")
    func installRecordsSeen() throws {
        let (driver, log) = driver()
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        #expect(driver.seenRecord?.seen == nil)
        let session = try #require(driver.held?.session)
        session.download()
        driver.showReady { _ in
            // Written before Sparkle hears it: the quit can win.
            #expect(driver.seenRecord?.seen == "9999.1.0")
        }
        #expect(driver.seenRecord?.seen == nil)
        #expect(driver.seenRecord?.takeRelaunch() == nil)
        session.install()
        #expect(driver.seenRecord?.seen == "9999.1.0")
        let relaunch = try #require(driver.seenRecord?.takeRelaunch())
        #expect(relaunch.version == "9999.1.0")
        #expect(relaunch.items.map(\.version).contains("9999.1.0"))
    }

    /// Try Again: the retried check shows no Sparkle window, and
    /// the same version re-found downloads; a different one is a
    /// new offer the user sees.
    @Test("a retry takes the same version, re-offers another")
    func retryChecksTheVersion() throws {
        let (driver, log) = driver()
        driver.startCheck = {}
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        let first = try #require(driver.held)
        first.session.download()
        driver.showUpdaterError(
            NSError(domain: NSURLErrorDomain, code: -1)
        ) {}
        first.session.tryAgain()
        driver.dismissUpdateInstallation()
        #expect(driver.held === first)
        driver.updateCycleFinished()
        #expect(first.session.retry == .checking)
        driver.showUserInitiatedUpdateCheck {}
        #expect(first.session.canCancel)
        var again: [SPUUserUpdateChoice] = []
        driver.showUpdateFound(
            try Self.offer("9999.2.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { again.append($0) }
        #expect(again.isEmpty)
        #expect(driver.held !== first)
        #expect(driver.held?.offer.build == "9999.2.0")
    }

    /// Before Install nothing of the window's is under way, so a
    /// failure is Sparkle's to show; after it, the window's.
    @Test("a failure before Install is Sparkle's")
    func failureBeforeInstallIsSparkles() throws {
        let (driver, log) = driver()
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        driver.showUpdaterError(
            NSError(domain: NSURLErrorDomain, code: -1)
        ) {}
        #expect(log.sparkleErrors == 1)
        #expect(driver.held?.session.phase == .found)
    }

    /// A download failure holds Sparkle's acknowledgement in the
    /// window rather than raising Sparkle's alert.
    @Test("a failure after the offer is the window's")
    func failureIsTheWindows() throws {
        let (driver, log) = driver()
        driver.showUpdateFound(
            try Self.offer("9999.1.0"),
            userInitiated: true,
            stage: .notDownloaded
        ) { log.replies.append($0) }
        let session = try #require(driver.held?.session)
        session.download()
        var acknowledged = 0
        driver.showUpdaterError(
            NSError(domain: NSURLErrorDomain, code: -1)
        ) { acknowledged += 1 }
        #expect(session.phase == .failed(.download))
        #expect(acknowledged == 0)
        #expect(log.sparkleErrors == 0)
        // The offer keeps its failure: the route that reaches the
        // failed-check window never sees it (#3903).
        #expect(driver.checkFailed == nil)
        session.later()
        #expect(acknowledged == 1)
    }
}
