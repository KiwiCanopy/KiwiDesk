import AppKit
import Sparkle
import Testing

@testable import KiwiDesk

/// What closes the popup and what leaves it up (#4305), beside
/// `UpdatePopupDoorsTests`, whose fixture this copies.
@MainActor
@Suite(
    "Update popup closing (#4305)",
    .serialized,
    .enabled(if: !NSScreen.screens.isEmpty, "needs a screen")
)
struct UpdatePopupClosingTests {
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
        driver.popupHost.addOutsideMonitors = {
            log.press = $0
            return []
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

    /// Sparkle already has its answer; a cancel would be a second.
    @Test("a check answered in a window is not cancelled")
    func checkAnsweredInAWindow() async throws {
        let (driver, log) = driver()
        driver.openFromIcon()
        var cancels = 0
        driver.showUserInitiatedUpdateCheck { cancels += 1 }
        #expect(driver.checking is UpdatePopupCheck)
        driver.presents = { _ in
            driver.popupHost.windowDidResignKey(
                Notification(name: NSWindow.didResignKeyNotification)
            )
        }
        driver.showUpToDate(next: nil, acknowledgement: {})
        await nextMainTurn()
        #expect(cancels == 0 && log.closes == 1)
    }

    @Test("a press inside the popup leaves it up")
    func insideStays() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        let frame = try #require(driver.popupHost.panel).frame
        log.press(NSPoint(x: frame.midX, y: frame.midY))
        #expect(driver.offerOpen && log.replies.isEmpty)
        log.press(NSPoint(x: frame.midX, y: frame.minY - 20))
        #expect(!driver.offerOpen && log.replies == [.dismiss])
    }
}
