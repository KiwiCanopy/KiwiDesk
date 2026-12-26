import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

@MainActor
private final class FakeStatusItem: StatusItemHandle {
    let button: NSStatusBarButton? = NSStatusBarButton()
    var menu: NSMenu?
    var onPress: () -> Void = {}
    var onPressEnded: () -> Void = {}
    var pressRuns: Bool { false }
    func setPopupShown(_ shown: Bool) {}
}

@MainActor
private final class FakeUpdater: AppUpdating {
    let autoInstall = AutoInstallSetting.inert()
    var whatsNew: WhatsNewCoordinator? { nil }
    let updates = UpdateStateStore()
    var canCheckForUpdates = true
    var updatePending = false { didSet { onUpdatePendingChanged() } }
    var onUpdatePendingChanged: () -> Void = {}
    var popup: (any UpdatePopupChannel)?
    var updateStep: UpdateMenuStep? { didSet { onUpdateStepChanged() } }
    var onUpdateStepChanged: () -> Void = {}
    var onWillRelaunch: () -> Void = {}
    func checkForUpdates() {}
    func startUserCheck(activate: () -> Void) -> UpdateCheckAnswer {
        plainUserCheck(activate: activate)
    }
}

/// The quick menu's update row and the icon's mark name the held
/// offer's step (#4305). `.serialized`: titles are matched in
/// English through the process-wide `LocalizationManager`.
@Suite("Update row steps (#4305)", .serialized)
@MainActor
struct UpdateRowStepTests {
    private func controller() -> (StatusItemController, FakeUpdater) {
        LocalizationManager.shared.select("en")
        let controller = StatusItemController(item: FakeStatusItem())
        let updater = FakeUpdater()
        controller.updater = updater
        return (controller, updater)
    }

    /// Every step the row can say; a row exists for each though
    /// nothing else says an update was found.
    @Test(
        "the row names the step",
        arguments: [
            (UpdateMenuStep.available, "Update Available…"),
            (.downloading(percent: nil), "Downloading Update…"),
            (.downloading(percent: 45), "Downloading Update… 45%"),
            (.preparing, "Preparing Update…"),
            (.ready, "Update Ready to Install…"),
            (.failed, "Update Didn't Finish…"),
        ]
    )
    func rowNamesTheStep(step: UpdateMenuStep, title: String) throws {
        let (controller, updater) = controller()
        updater.updateStep = step
        let item = try #require(controller.makeUpdatesItem())
        #expect(item.title == title)
    }

    /// After Later the session is gone and the channel's answer
    /// keeps the row.
    @Test("with no offer held the row says an update is available")
    func fallsBackToTheChannel() {
        let (controller, updater) = controller()
        updater.updates.set(.available(version: "9.9.9"))
        #expect(controller.makeUpdatesItem()?.title == "Update Available…")
    }

    @Test("an open menu's row is retitled in place")
    func openRowFollows() throws {
        let (controller, updater) = controller()
        updater.updateStep = .downloading(percent: 1)
        let menu = NSMenu()
        controller.menuNeedsUpdate(menu)
        let row = try #require(
            menu.items.first { $0.title == "Downloading Update… 1%" }
        )
        updater.updateStep = .downloading(percent: 2)
        #expect(row.title == "Downloading Update… 2%")
        updater.updateStep = .ready
        #expect(row.title == "Update Ready to Install…")
    }

    /// A held offer only comes forward, so its row opens even
    /// where the channel can start no check.
    @Test("the row of a held offer never greys")
    func stepsStayEnabled() {
        let (controller, updater) = controller()
        updater.canCheckForUpdates = false
        updater.updatePending = true
        #expect(controller.makeUpdatesItem()?.isEnabled == false)
        updater.updateStep = .available
        #expect(controller.makeUpdatesItem()?.isEnabled == true)
        updater.updateStep = .ready
        #expect(controller.makeUpdatesItem()?.isEnabled == true)
    }

    /// Production's order: the mark goes up before the offer is
    /// held, so its first render knows no step yet.
    @Test("a step that arrives after the mark corrects its words")
    func laterStepCorrectsTheMark() throws {
        let (controller, updater) = controller()
        let button = try #require(controller.anchorButton)
        updater.updatePending = true
        updater.updateStep = .ready
        #expect(
            button.accessibilityLabel()
                == "KiwiDesk (update ready to install)"
        )
    }

    /// The offer can end under an open menu, and a row built greyed
    /// can move past the step that greyed it.
    @Test("an open menu's row follows the offer's end and its greying")
    func openRowFollowsTheEnd() throws {
        let (controller, updater) = controller()
        updater.canCheckForUpdates = false
        updater.updatePending = true
        let row = try #require(controller.makeUpdatesItem())
        #expect(!row.isEnabled)
        updater.updateStep = .ready
        #expect(row.isEnabled)
        updater.updateStep = nil
        #expect(row.title == "Update Available…")
        #expect(!row.isEnabled)
    }

    @Test("the mark says what waits")
    func markNamesTheStep() throws {
        let (controller, updater) = controller()
        let button = try #require(controller.anchorButton)
        updater.updateStep = .ready
        #expect(!(button.image is StatusItemController.UpdateMarkImage))
        updater.updatePending = true
        #expect(button.image is StatusItemController.UpdateMarkImage)
        #expect(
            button.accessibilityLabel()
                == "KiwiDesk (update ready to install)"
        )
        updater.updateStep = .failed
        updater.updatePending = true
        #expect(
            button.accessibilityLabel()
                == "KiwiDesk (update didn't finish)"
        )
        updater.updateStep = .available
        updater.updatePending = true
        #expect(
            button.accessibilityLabel() == "KiwiDesk (update available)"
        )
    }
}
