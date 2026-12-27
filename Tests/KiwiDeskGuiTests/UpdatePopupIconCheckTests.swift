import AppKit
import Sparkle
import Testing

@testable import KiwiDesk

/// How long the icon's own check owes its answer to the popup
/// (#4345), and the quit an open offer sends again, driven through
/// the production `UpdatePromptDriver`.
@MainActor
@Suite(
    "Update popup icon check (#4345)",
    .serialized,
    .enabled(if: !NSScreen.screens.isEmpty, "needs a screen")
)
struct UpdatePopupIconCheckTests {
    private final class Log {
        var windows = 0
        var checks = 0
    }

    private func driver() -> (UpdatePromptDriver, Log) {
        let log = Log()
        let driver = UpdatePromptDriver(
            hostBundle: Bundle.main,
            delegate: UpdatePromptPolicy()
        )
        driver.presents = { slot in
            if slot.isPopup { slot.present() } else { log.windows += 1 }
        }
        driver.startCheck = { log.checks += 1 }
        driver.popupHost.addOutsideMonitors = { _ in [] }
        driver.popupDoor = UpdatePopupDoor(
            anchor: { NSRect(x: 600, y: 700, width: 24, height: 24) },
            onOpen: {},
            onClose: {}
        )
        return (driver, log)
    }

    private func find(
        _ driver: UpdatePromptDriver,
        userInitiated: Bool = false,
        stage: SPUUserUpdateStage = .notDownloaded
    ) throws {
        driver.showUpdateFound(
            try AppcastItemFixture.item("9999.1.0"),
            userInitiated: userInitiated,
            stage: stage
        ) { _ in }
    }

    private func inPopup(_ driver: UpdatePromptDriver) -> Bool {
        driver.current?.isPopup == true
    }

    /// Sparkle resumes a downloaded update without a check, so no
    /// checking popup comes before the offer (#4345).
    @Test("a resumed update asked for from the icon is the popup's")
    func resumedInThePopup() throws {
        let (driver, log) = driver()
        driver.openFromIcon()
        try find(driver, userInitiated: true, stage: .installing)
        #expect(inPopup(driver) && driver.offerOpen)
        #expect(log.windows == 0)
        #expect(!driver.checksFromIcon)
    }

    @Test("an icon check that showed nothing leaves no popup owed")
    func iconCheckEndsWithItsCycle() throws {
        let (driver, log) = driver()
        driver.openFromIcon()
        driver.updateCycleFinished()
        #expect(!driver.checksFromIcon)
        try find(driver, userInitiated: true)
        #expect(!inPopup(driver) && log.windows == 1)
    }

    @Test("a check owed at the cycle's end stays the popup's")
    func owedCheckStaysInThePopup() {
        let (driver, log) = driver()
        driver.checksFromIcon = true
        driver.checksAtCycleEnd = true
        driver.updateCycleFinished()
        #expect(log.checks == 1 && driver.checksFromIcon)
    }

    @Test("a scheduled offer does not take the icon's popup")
    func scheduledLeavesTheFlag() throws {
        let (driver, _) = driver()
        driver.checksFromIcon = true
        try find(driver)
        #expect(!inPopup(driver) && driver.checksFromIcon)
    }

    @Test("the driver hands on a retried quit")
    func retriedQuitReachesTheDriver() throws {
        let (driver, _) = driver()
        try find(driver, userInitiated: true)
        var told = 0
        driver.onRetryQuit = { told += 1 }
        driver.held?.session.onRetryQuit()
        #expect(told == 1)
    }
}
