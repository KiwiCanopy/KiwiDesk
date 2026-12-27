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
        var plain = true
        var pressRuns = false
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
            let live = $0
            log.press = { live($0, log.plain) }
            return []
        }
        driver.popupDoor = UpdatePopupDoor(
            anchor: { log.anchor },
            pressRuns: { log.pressRuns },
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

    /// A changed mark moves the icon while the popup is up.
    @Test("a press on the icon's new place is still the icon's own")
    func followsItsIcon() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        log.anchor = NSRect(x: 660, y: 700, width: 24, height: 24)
        log.press(NSPoint(x: 672, y: 712))
        #expect(driver.offerOpen && log.replies.isEmpty)
        log.press(NSPoint(x: 612, y: 712))
        #expect(!driver.offerOpen)
    }

    /// macOS 27 tells a highlighted icon of no further left press.
    @Test("a plain press on the highlighted icon closes the popup")
    func highlightedIconCloses() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        let icon = NSPoint(x: 612, y: 712)
        log.press(icon)
        #expect(driver.offerOpen, "its own press closes it")
        log.pressRuns = true
        log.plain = false
        log.press(icon)
        #expect(driver.offerOpen, "a right press has its action")
        log.plain = true
        log.press(icon)
        #expect(!driver.offerOpen && log.replies == [.dismiss])
    }

    /// Held with no mark, it would stop the scheduled checks (#4342).
    @Test("an offer whose popup's screen is gone is answered Later")
    func screenGone() throws {
        let (driver, log) = driver()
        try find(driver, log)
        driver.openFromIcon()
        try unplug(driver, log)
        #expect(driver.popupHost.panel == nil && log.closes == 1)
        #expect(log.replies == [.dismiss] && driver.held == nil)
        #expect(!driver.prompts.updatePending)
    }

    @Test("a step that waits for the user is marked when its screen goes")
    func screenGoneMarks() throws {
        let (ready, readyLog) = driver()
        try find(ready, readyLog, stage: .installing)
        ready.openFromIcon()
        try #require(!ready.prompts.updatePending)
        try unplug(ready, readyLog)
        #expect(ready.prompts.updatePending && readyLog.replies.isEmpty)

        let (failed, failedLog) = driver()
        try find(failed, failedLog)
        failed.openFromIcon()
        var acknowledged = 0
        failed.held?.session.failed { acknowledged += 1 }
        try #require(!failed.prompts.updatePending)
        try unplug(failed, failedLog)
        #expect(failed.prompts.updatePending && acknowledged == 0)
    }

    @Test("an offer found for a popup on a gone screen takes the window")
    func goneScreenTakesNoOffer() throws {
        let (driver, log) = driver()
        driver.openFromIcon()
        driver.showUserInitiatedUpdateCheck {}
        try #require(driver.checking is UpdatePopupCheck)
        log.anchor = nil
        driver.popupHost.screens = { [] }
        try find(driver, log, userInitiated: true)
        #expect(!inPopup(driver) && log.windows == 1)
        #expect(log.replies.isEmpty)
    }

    /// The icon's screen is unplugged while the menu bar hides it.
    private func unplug(_ driver: UpdatePromptDriver, _ log: Log) throws {
        log.anchor = nil
        driver.popupHost.screens = { [] }
        let held = try #require(driver.held)
        driver.popupHost.resize(to: 200, for: held.surface)
    }

    @Test("the borderless panel validates and answers Close")
    func closeVerdict() {
        let panel = UpdatePopupHost().makePanel()
        #expect(!panel.styleMask.contains(.closable))
        var closed = 0
        panel.onCancel = { closed += 1 }
        let close = NSMenuItem(
            title: "Close",
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        #expect(panel.validateUserInterfaceItem(close))
        panel.performClose(nil)
        #expect(closed == 1)
    }

    /// Every test above drives a fake monitor, so a deleted or
    /// never removed live one leaves them green.
    @Test("the live watch hears presses in and out of KiwiDesk")
    func bothMonitors() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Updates/UpdatePopupPanel.swift"
                )
        )
        let start = try #require(source.range(of: "let presses"))
        let body = source[start.lowerBound...]
        let mask = body[..<(try #require(body.range(of: "]")).lowerBound)]
        #expect(mask.contains(".leftMouseDown"))
        #expect(mask.contains(".rightMouseDown"))
        for (name, kind) in [("global", "Global"), ("local", "Local")] {
            let arm =
                "let \(name) = NSEvent\\.add\(kind)MonitorForEvents\\("
                + "\\s*matching:\\s*presses[\\s\\S]{0,200}?press\\("
            #expect(
                body.range(of: arm, options: .regularExpression) != nil,
                "no \(name) press monitor"
            )
        }
        let returned = try #require(
            body.range(
                of: #"return\s*\[[^\]]*\]"#,
                options: .regularExpression
            )
        )
        #expect(body[returned].contains("global"))
        #expect(body[returned].contains("local"))
    }
}
