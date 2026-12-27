import AppKit
import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The user's own update check (#4185): one function for the quick
/// menu's row and `check_for_updates`, reading the channel from the
/// updater's state store, and one order of steps whose answer names
/// the step that acted.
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
        var popup: (any UpdatePopupChannel)?
        var updateStep: UpdateMenuStep?
        var onUpdateStepChanged: () -> Void = {}
        var onWillRelaunch: () -> Void = {}
        var checks = 0
        func checkForUpdates() { checks += 1 }
        func startUserCheck(
            activate: () -> Void
        ) -> UpdateCheckAnswer {
            plainUserCheck(activate: activate)
        }

        init(_ state: UpdateState) {
            updates = UpdateStateStore(state)
        }
    }

    private final class Steps {
        var log: [String] = []
        var parked = false
        var window = false

        func run(canStart: Bool) -> UpdateCheckAnswer {
            UpdateCheckSteps.run(
                canStart: canStart,
                activate: { self.log.append("activate") },
                dropParked: {
                    self.log.append("drop")
                    return self.parked
                },
                front: {
                    self.log.append("front")
                    return self.window
                },
                start: { self.log.append("start") }
            )
        }
    }

    @Test("A channel that can check activates first, then checks")
    func checks() {
        let fake = Fake(.notChecked(lastChecked: nil))
        var log: [String] = []
        let answer = fake.userCheck(activate: { log.append("activate") })
        #expect(answer == .started)
        #expect(fake.checks == 1)
        #expect(log == ["activate"])
    }

    @Test("A package manager's copy names the manager and checks nothing")
    func managedRefuses() {
        let fake = Fake(.managed(by: "Nix"))
        #expect(fake.userCheck(activate: {}) == .managed(by: "Nix"))
        #expect(fake.checks == 0)
    }

    @Test("No channel refuses")
    func inertRefuses() {
        let fake = Fake(.unavailable)
        #expect(fake.userCheck(activate: {}) == .unavailable)
        #expect(fake.checks == 0)
    }

    @Test("The steps run in order and the answer names the one that acted")
    func stepsInOrder() {
        let plain = Steps()
        #expect(plain.run(canStart: true) == .started)
        #expect(plain.log == ["activate", "drop", "front", "start"])
        let open = Steps()
        open.window = true
        #expect(open.run(canStart: true) == .fronted)
        #expect(open.log == ["activate", "drop", "front"])
        let parked = Steps()
        parked.parked = true
        #expect(parked.run(canStart: true) == .started)
        #expect(parked.log == ["activate", "drop"])
    }

    @Test("A channel that cannot start fronts its open window, or is busy")
    func busyFrontsOrRefuses() {
        let none = Steps()
        #expect(none.run(canStart: false) == .busy)
        #expect(none.log == ["front"])
        let open = Steps()
        open.window = true
        #expect(open.run(canStart: false) == .fronted)
    }

    private func source(_ path: String) throws -> String {
        let url = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(path)
        return SourceScan.stripComments(
            try String(contentsOf: url, encoding: .utf8)
        ).split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    @Test("The menu's row opens the popup, the verb takes the check")
    func doorsTakeTheCheck() throws {
        let menu = try source(
            "Sources/KiwiDesk/StatusItemController+Updates.swift"
        )
        // Whole bodies: a contained call could sit behind a branch.
        #expect(
            menu.contains(
                "func openUpdate(_ sender: NSMenuItem) { "
                    + "guard updatesEnabled else { return } "
                    + "updater.popup?.openFromIcon() }"
            )
        )
        #expect(!menu.contains("updater.checkForUpdates()"))
        #expect(!menu.contains("userCheck()"))
        let app = try source("Sources/KiwiDesk/AppDelegate.swift")
        #expect(
            app.contains(
                "uiBridge.onCheckForUpdates = { [updater] in "
                    + "updater.userCheck() }"
            )
        )
        #expect(
            app.contains("updater.whatsNew?.browse(at: version)")
        )
        // Sparkle's own check and the user's share one order.
        let sparkle = try source("Sources/KiwiDesk/Updates/AppUpdater.swift")
        #expect(
            sparkle.contains(
                "func checkForUpdates() { "
                    + "_ = checkSteps(canStart: true, activate: {}) }"
            )
        )
        #expect(
            sparkle.contains(
                "-> UpdateCheckAnswer { checkSteps("
                    + "canStart: canCheckForUpdates, activate: activate) }"
            )
        )
    }
}
