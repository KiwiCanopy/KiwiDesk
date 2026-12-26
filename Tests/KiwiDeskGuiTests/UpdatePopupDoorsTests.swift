import AppKit
import Sparkle
import Testing

@testable import KiwiDesk

/// Which surface draws the offer, by the door that asked (#4305),
/// driven through the production `UpdatePromptDriver` and its popup
/// host. The door's `present` is a no-op, so nothing is ordered on
/// screen.
@MainActor
@Suite(
    "Update popup doors (#4305)",
    .serialized,
    .enabled(if: !NSScreen.screens.isEmpty, "needs a screen")
)
struct UpdatePopupDoorsTests {
    private final class Log {
        var windows = 0
        var checks = 0
        var opens = 0
        var closes = 0
        var anchor: NSRect? = NSRect(x: 600, y: 700, width: 24, height: 24)
        var press: (NSPoint) -> Void = { _ in }
        func outside() { press(.zero) }
        var replies: [SPUUserUpdateChoice] = []
    }

    private func driver(
        _ record: UpdateShownRecord? = nil
    ) -> (UpdatePromptDriver, Log) {
        let log = Log()
        let driver = UpdatePromptDriver(
            hostBundle: Bundle.main,
            delegate: UpdatePromptPolicy()
        )
        driver.presents = { slot in
            if slot.isPopup { slot.present() } else { log.windows += 1 }
        }
        driver.startCheck = { log.checks += 1 }
        driver.shownRecord =
            record ?? UpdateShownRecord(makeScratchDefaults().defaults)
        driver.seenRecord = WhatsNewRecord(makeScratchDefaults().defaults)
        driver.popupHost.addOutsideMonitor = {
            log.press = $0
            return nil
        }
        driver.popupDoor = UpdatePopupDoor(
            anchor: { log.anchor },
            onOpen: { log.opens += 1 },
            onClose: { log.closes += 1 }
        )
        return (driver, log)
    }

    private func find(
        _ driver: UpdatePromptDriver,
        _ log: Log,
        _ version: String = "9999.1.0",
        userInitiated: Bool = false,
        stage: SPUUserUpdateStage = .notDownloaded
    ) throws {
        driver.showUpdateFound(
            try AppcastItemFixture.item(version),
            userInitiated: userInitiated,
            stage: stage
        ) { log.replies.append($0) }
    }

    private func inPopup(_ driver: UpdatePromptDriver) -> Bool {
        driver.current?.isPopup == true
    }

    @Test("a waiting offer owes the popup, until it was shown")
    func owedOnce() throws {
        let record = UpdateShownRecord(makeScratchDefaults().defaults)
        let (driver, log) = driver(record)
        #expect(!driver.popupOwed)
        try find(driver, log)
        #expect(driver.popupOwed)
        driver.openFromIcon()
        #expect(inPopup(driver) && driver.offerOpen)
        #expect(!driver.popupOwed && !driver.prompts.updatePending)
        #expect(record.holds("9999.1.0"))
        #expect(log.replies.isEmpty)
        #expect(log.opens == 1 && log.windows == 0)
    }

    @Test("a version already shown takes neither dot nor click again")
    func shownStaysQuiet() throws {
        let record = UpdateShownRecord(makeScratchDefaults().defaults)
        record.mark("9999.1.0")
        let (driver, log) = driver(record)
        try find(driver, log)
        #expect(!driver.prompts.updatePending && !driver.popupOwed)
        let (other, otherLog) = self.driver(record)
        try find(other, otherLog, "9999.2.0")
        #expect(other.prompts.updatePending && other.popupOwed)
    }

    /// Downloaded in the background: the dot says that step, and the
    /// click stays the menu's.
    @Test("a shown version that is ready takes the dot alone")
    func readyTakesTheDot() throws {
        let record = UpdateShownRecord(makeScratchDefaults().defaults)
        record.mark("9999.1.0")
        let (driver, log) = driver(record)
        try find(driver, log, stage: .installing)
        #expect(driver.prompts.updatePending && !driver.popupOwed)
    }

    @Test("a press outside answers Later")
    func outsideIsLater() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        log.outside()
        #expect(log.replies == [.dismiss])
        #expect(driver.held == nil && log.closes == 1)
    }

    @Test("a press on the icon is the icon's, not one outside")
    func iconPressIsNotOutside() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        log.press(NSPoint(x: 610, y: 710))
        #expect(driver.offerOpen && log.closes == 0)
        driver.closeFromIcon()
        #expect(!driver.offerOpen && log.closes == 1)
        #expect(log.replies == [.dismiss])
    }

    @Test("a press outside leaves a download running, and it reopens")
    func outsideKeepsTheDownload() throws {
        let (driver, log) = driver()
        try find(driver, log, userInitiated: true)
        let session = try #require(driver.held?.session)
        session.download()
        driver.showDownloadInitiated {
            Issue.record("the download was cancelled")
        }
        session.hide()
        driver.openFromIcon()
        #expect(inPopup(driver))
        log.outside()
        #expect(!driver.offerOpen && driver.held != nil)
        #expect(log.replies == [.install])
        driver.openFromIcon()
        #expect(driver.offerOpen)
    }

    @Test("nothing outside closes the popup while it installs")
    func installingStays() throws {
        let (driver, log) = driver()
        try find(driver, log, stage: .installing)
        driver.openFromIcon()
        driver.held?.session.install()
        log.outside()
        #expect(driver.offerOpen)
        #expect(log.replies == [.install])
    }

    @Test("every other door moves the offer into the window")
    func windowDoorsMoveIt() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        let session = driver.held?.session
        #expect(driver.focusOpenWindow())
        #expect(!inPopup(driver) && log.windows == 1)
        #expect(driver.held?.session === session)
        #expect(log.replies.isEmpty && log.closes == 1)
        #expect(session?.phase == .found)
    }

    /// The window takes the keys while the popup still stands.
    @Test("losing the keys to the offer's own window answers nothing")
    func handOverAnswersNothing() async throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        driver.presents = { _ in
            driver.popupHost.windowDidResignKey(
                Notification(name: NSWindow.didResignKeyNotification)
            )
        }
        driver.presentInWindow()
        await nextMainTurn()
        #expect(log.replies.isEmpty)
        #expect(driver.held != nil && !inPopup(driver))
    }

    @Test("losing the keys to another window closes the popup")
    func resignCloses() async throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        driver.popupHost.windowDidResignKey(
            Notification(name: NSWindow.didResignKeyNotification)
        )
        await nextMainTurn()
        #expect(log.replies == [.dismiss] && log.closes == 1)
    }

    /// Behind the turn the resign queued.
    private func nextMainTurn() async {
        await withCheckedContinuation { done in
            DispatchQueue.main.async { done.resume() }
        }
    }

    /// The menu bar hides again and takes the icon with it.
    @Test("an open popup keeps its place when the icon goes")
    func keepsItsPlace() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        let panel = try #require(driver.popupHost.panel)
        let top = panel.frame.maxY
        log.anchor = nil
        let held = try #require(driver.held)
        driver.popupHost.resize(to: 200, for: held.surface)
        #expect(panel.frame.height == 200 && panel.frame.maxY == top)
        #expect(driver.takesPopup(true))
    }

    @Test("an offer open in its window stays there")
    func openWindowStays() throws {
        let (driver, log) = driver()
        try find(driver, log, userInitiated: true)
        driver.isOpen = { _ in true }
        driver.openFromIcon()
        #expect(!inPopup(driver))
        #expect(log.windows == 2 && log.opens == 0)
    }

    @Test("an icon with no place on screen opens the window")
    func noAnchor() throws {
        let (driver, log) = driver()
        log.anchor = nil
        try find(driver, log)
        driver.openFromIcon()
        #expect(!inPopup(driver) && log.windows == 1)
    }

    @Test("with no offer held the check and its answer are the popup's")
    func checkInThePopup() throws {
        let (driver, log) = driver()
        driver.openFromIcon()
        #expect(log.checks == 1)
        driver.showUserInitiatedUpdateCheck {}
        #expect(driver.checking is UpdatePopupCheck)
        try find(driver, log, userInitiated: true)
        #expect(inPopup(driver) && driver.offerOpen)
        // One panel throughout: Core hears one menu.
        #expect(log.opens == 1 && log.closes == 0)
        #expect(log.windows == 0)
    }

    @Test("closing the checking popup cancels the check")
    func closingCancels() {
        let (driver, log) = driver()
        driver.openFromIcon()
        var cancelled = 0
        driver.showUserInitiatedUpdateCheck { cancelled += 1 }
        log.outside()
        #expect(cancelled == 1 && driver.current == nil)
        // The next check is asked for elsewhere.
        driver.showUserInitiatedUpdateCheck {}
        #expect(driver.checking is UpdateCheckingWindowController)
    }

    /// A parked offer is as old as its scheduled check (#3139).
    @Test("Download on a parked offer reads the feed again first")
    func downloadRechecks() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        let session = try #require(driver.held?.session)
        session.download()
        #expect(log.replies == [.dismiss])
        driver.dismissUpdateInstallation()
        driver.updateCycleFinished()
        #expect(log.checks == 1)
        driver.showUserInitiatedUpdateCheck {}
        try find(driver, log, userInitiated: true)
        #expect(log.replies == [.dismiss, .install])
        #expect(driver.held?.session === session)
        #expect(inPopup(driver))
    }

    @Test("a newer version found by that is offered, not installed")
    func newerIsOffered() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        driver.held?.session.download()
        driver.dismissUpdateInstallation()
        driver.updateCycleFinished()
        driver.showUserInitiatedUpdateCheck {}
        try find(driver, log, "9999.2.0", userInitiated: true)
        #expect(log.replies == [.dismiss])
        #expect(driver.held?.offer.build == "9999.2.0")
        #expect(driver.held?.session.phase == .found)
        #expect(inPopup(driver) && driver.offerOpen)
    }

    @Test("Return in the panel presses the step's button")
    func returnPressesPrimary() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        let panel = try #require(driver.popupHost.panel)
        let session = try #require(driver.held?.session)
        #expect(session.phase == .found)
        panel.keyDown(with: try returnKey())
        #expect(session.phase == .downloading(received: 0, expected: nil))
    }

    private func returnKey() throws -> NSEvent {
        try #require(
            NSEvent.keyEvent(
                with: .keyDown,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                characters: "\r",
                charactersIgnoringModifiers: "\r",
                isARepeat: false,
                keyCode: 36
            )
        )
    }

    @Test("the panel takes keys without activating KiwiDesk")
    func panelIsNonActivating() {
        let panel = UpdatePopupHost().makePanel()
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.canBecomeKey)
    }
}
