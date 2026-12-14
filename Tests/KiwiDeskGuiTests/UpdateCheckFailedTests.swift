import AppKit
import Sparkle
import SwiftUI
import Testing

@testable import KiwiDesk

/// A user's check that fails before any offer is the update
/// window's answer (#3903), never Sparkle's alert: the window holds
/// Sparkle's acknowledgement, OK answers it, and Try Again answers
/// it and starts the user's check at the cycle's end. Nothing goes
/// on screen — the present step is recorded.
@MainActor
@Suite("Update window: failed check (#3903)", .serialized)
struct UpdateCheckFailedTests {
    private final class Log {
        var shown: [String] = []
        var sparkle = 0
        var acknowledged = 0
        var checks = 0
    }

    private func driver() -> (UpdatePromptDriver, Log) {
        let log = Log()
        let driver = UpdatePromptDriver(
            hostBundle: Bundle.main,
            delegate: UpdatePromptPolicy()
        )
        driver.presents = { log.shown.append("up " + Self.name($0)) }
        driver.closes = { log.shown.append("down " + Self.name($0)) }
        // Sparkle's alert is modal: a routing regression must red
        // on the record, never block on the real thing.
        driver.sparkleError = { _, _ in log.sparkle += 1 }
        driver.startCheck = { log.checks += 1 }
        return (driver, log)
    }

    private static func name(_ slot: UpdateWindowSlot) -> String {
        switch slot {
        case .checking: return "checking"
        case .offer: return "offer"
        case .upToDate: return "upToDate"
        case .checkFailed: return "checkFailed"
        }
    }

    private static let offline = NSError(
        domain: NSURLErrorDomain,
        code: NSURLErrorNotConnectedToInternet
    )

    /// The user's check is open, then the feed fails to load.
    private func failCheck(
        _ driver: UpdatePromptDriver,
        _ log: Log
    ) throws -> UpdateCheckFailedWindowController {
        driver.showUserInitiatedUpdateCheck {}
        driver.showUpdaterError(Self.offline) { log.acknowledged += 1 }
        return try #require(driver.checkFailed)
    }

    @Test("a failed check opens the window, never Sparkle's alert")
    func failureOpensTheWindow() throws {
        let (driver, log) = driver()
        _ = try failCheck(driver, log)
        #expect(log.sparkle == 0)
        #expect(log.acknowledged == 0)
        #expect(driver.checking == nil)
        // Up and keyed before the checking window goes (#1849).
        #expect(
            log.shown == ["up checking", "up checkFailed", "down checking"]
        )
    }

    /// Only a fetch failure names the connection: a bad signature
    /// says nothing about the network (`isFetchFailure`).
    @Test("only a fetch failure names the connection")
    func onlyFetchFailureNamesTheConnection() throws {
        let (driver, log) = driver()
        #expect(try failCheck(driver, log).offline)
        let (other, otherLog) = self.driver()
        other.showUserInitiatedUpdateCheck {}
        other.showUpdaterError(
            NSError(
                domain: SUSparkleErrorDomain,
                code: Int(SUError.signatureError.rawValue)
            )
        ) {}
        let failed = try #require(other.checkFailed)
        #expect(!failed.offline)
        #expect(otherLog.sparkle == 0)
    }

    @Test("the view draws the connection line only when offline")
    func viewDrawsTheLineWhenOffline() throws {
        let offline = UpdateCheckFailedView(
            offline: true,
            ok: {},
            tryAgain: {}
        )
        let other = UpdateCheckFailedView(
            offline: false,
            ok: {},
            tryAgain: {}
        )
        #expect(offline.detailText == UpdateCheckFailedView.detail)
        #expect(other.detailText == nil)
        // The body draws the line only when it is there: the two
        // windows differ in pixels by it. Not by height, which the
        // 48 pt icon holds when the title fits one line. The header
        // draws the app icon, which needs the shared application.
        _ = NSApplication.shared
        let drawn = try [offline, other].map { view in
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            let data = try #require(renderer.cgImage?.dataProvider?.data)
            return data as Data
        }
        let same = drawn[0] == drawn[1]
        #expect(!same)
    }

    /// Home read "Checking…" under a window that held Sparkle's
    /// abort: the window reports the failure as it opens.
    @Test("the window reports the failure as it opens")
    func reportsAsItOpens() throws {
        let (driver, log) = driver()
        var reported: [Int] = []
        driver.onCheckFailed = { reported.append(($0 as NSError).code) }
        _ = try failCheck(driver, log)
        #expect(reported == [NSURLErrorNotConnectedToInternet])
    }

    /// The live updater folds that report into Home's state.
    @Test("the live updater folds the report into Home's state")
    func liveUpdaterFoldsTheReport() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath).appendingPathComponent(
                "Sources/KiwiDesk/Updates/AppUpdater.swift"
            )
        )
        let after = try #require(
            source.components(separatedBy: "driver.onCheckFailed = {")
                .dropFirst().first
        )
        // The closure alone: up to its own closing brace, which
        // must be found, or the needles would read the whole file.
        let parts = after.components(separatedBy: "\n        }\n")
        try #require(parts.count > 1)
        let body = parts[0]
        #expect(body.contains("updates.set("))
        #expect(body.contains(".checkFailed(error)"))
    }

    @Test("OK answers Sparkle once and starts nothing")
    func okAcknowledges() throws {
        let (driver, log) = driver()
        let failed = try failCheck(driver, log)
        failed.answer(retrying: false)
        #expect(log.acknowledged == 1)
        #expect(driver.current == nil)
        driver.dismissUpdateInstallation()
        driver.updateCycleFinished()
        #expect(log.checks == 0)
    }

    @Test("the close button and Escape answer OK")
    func closeIsOK() throws {
        let (driver, log) = driver()
        let window = try failCheck(driver, log).makeWindow()
        _ = window.delegate?.windowShouldClose?(window)
        #expect(log.acknowledged == 1)
        #expect(driver.current == nil)
        driver.updateCycleFinished()
        #expect(log.checks == 0)
    }

    /// `SPUUpdater` refuses a new session until the failed one's
    /// cycle ends, so the check waits for that moment.
    @Test("Try Again answers Sparkle, then checks at the cycle's end")
    func tryAgainChecksAtCycleEnd() throws {
        let (driver, log) = driver()
        let failed = try failCheck(driver, log)
        failed.answer(retrying: true)
        #expect(log.acknowledged == 1)
        #expect(driver.current == nil)
        #expect(log.checks == 0)
        driver.dismissUpdateInstallation()
        #expect(log.checks == 0)
        driver.updateCycleFinished()
        #expect(log.checks == 1)
        // One-shot: the next cycle starts nothing on its own.
        driver.updateCycleFinished()
        #expect(log.checks == 1)
    }

    @Test("a click while it is open brings it forward")
    func clickRefocuses() throws {
        let (driver, log) = driver()
        _ = try failCheck(driver, log)
        #expect(driver.focusOpenWindow())
        #expect(log.shown.last == "up checkFailed")
    }

    /// A failure with no update window open — a scheduled check,
    /// which Sparkle keeps silent, or any other — stays Sparkle's.
    @Test("a failure with no window open stays Sparkle's")
    func noWindowStaysSparkles() {
        let (driver, log) = driver()
        driver.showUpdaterError(Self.offline) {}
        #expect(log.sparkle == 1)
        #expect(driver.current == nil)
    }

    @Test("Sparkle's teardown closes it unanswered")
    func dismissClosesIt() throws {
        let (driver, log) = driver()
        _ = try failCheck(driver, log)
        driver.dismissUpdateInstallation()
        #expect(driver.current == nil)
        #expect(log.acknowledged == 0)
    }
}
