import AppKit
import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The user's own update check (#4185): one function for the quick
/// menu's row and `check_for_updates`, reading the channel from the
/// updater's state store.
@MainActor
@Suite("The user's update check (#4185)")
struct UserUpdateCheckTests {
    private final class Fake: AppUpdating {
        let autoInstall = AutoInstallSetting.inert()
        let whatsNew: WhatsNewCoordinator? = nil
        let updates: UpdateStateStore
        var canCheckForUpdates = true
        var updatePending = false
        var onUpdatePendingChanged: () -> Void = {}
        var onWillRelaunch: () -> Void = {}
        var checks = 0
        var openWindow = false
        func checkForUpdates() { checks += 1 }
        func frontOpenUpdateWindow() -> Bool { openWindow }

        init(_ state: UpdateState) {
            updates = UpdateStateStore(state)
        }
    }

    @Test("A Sparkle channel activates and checks")
    func checks() {
        let fake = Fake(.notChecked(lastChecked: nil))
        var activated = 0
        #expect(fake.userCheck(activate: { activated += 1 }) == .started)
        #expect(fake.checks == 1)
        #expect(activated == 1)
    }

    @Test("A package manager's copy names the manager and checks nothing")
    func managedRefuses() {
        let fake = Fake(.managed(by: "Homebrew"))
        #expect(fake.userCheck(activate: {}) == .managed(by: "Homebrew"))
        #expect(fake.checks == 0)
    }

    @Test("No channel refuses")
    func inertRefuses() {
        let fake = Fake(.unavailable)
        #expect(fake.userCheck(activate: {}) == .unavailable)
        #expect(fake.checks == 0)
    }

    @Test("A busy channel fronts its open window, or says it is busy")
    func busyFrontsOrRefuses() {
        let fake = Fake(.checking)
        fake.canCheckForUpdates = false
        #expect(fake.userCheck(activate: {}) == .busy)
        fake.openWindow = true
        #expect(fake.userCheck(activate: {}) == .fronted)
        #expect(fake.checks == 0)
    }

    @Test("The quick menu's row takes the same check")
    func menuTakesTheCheck() throws {
        let path = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/StatusItemController+Updates.swift"
            )
        let text = SourceScan.stripComments(
            try String(contentsOf: path, encoding: .utf8)
        )
        #expect(text.contains("updater.userCheck()"))
        #expect(!text.contains("updater.checkForUpdates()"))
    }
}
