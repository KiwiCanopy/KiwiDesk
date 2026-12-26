import AppKit
import KiwiDeskCore
import Testing

@testable import KiwiDesk

@MainActor
private final class FakeStatusItem: StatusItemHandle {
    let button: NSStatusBarButton? = NSStatusBarButton()
    var menu: NSMenu?
}

@MainActor
private final class Channel: UpdatePopupChannel {
    var opened = 0
    var closed = 0
    var popupOwed = false
    var popupDoor = UpdatePopupDoor()
    func openFromIcon() { opened += 1 }
    func closeFromIcon() { closed += 1 }
}

@MainActor
private final class FakeUpdater: AppUpdating {
    let autoInstall = AutoInstallSetting.inert()
    var whatsNew: WhatsNewCoordinator? { nil }
    let updates = UpdateStateStore()
    let canCheckForUpdates = true
    var updatePending = false { didSet { onUpdatePendingChanged() } }
    var onUpdatePendingChanged: () -> Void = {}
    let channel = Channel()
    var popup: (any UpdatePopupChannel)? { channel }
    var updateStep: UpdateMenuStep?
    var onUpdateStepChanged: () -> Void = {}
    var onWillRelaunch: () -> Void = {}
    func checkForUpdates() {}
    func startUserCheck(activate: () -> Void) -> UpdateCheckAnswer {
        plainUserCheck(activate: activate)
    }
}

/// Whose the icon's click is (#4305): the popup's once per version,
/// the menu's always else. `.serialized`: the tooltip is matched in
/// English through the process-wide `LocalizationManager`.
@Suite("Icon click and the update popup (#4305)", .serialized)
@MainActor
struct UpdatePopupClickTests {
    /// The button's target is weak, so each test holds the
    /// controller to its end.
    private func controller(owed: Bool = true) -> (
        StatusItemController, FakeStatusItem, FakeUpdater
    ) {
        LocalizationManager.shared.select("en")
        let item = FakeStatusItem()
        let controller = StatusItemController(item: item)
        let updater = FakeUpdater()
        controller.updater = updater
        updater.channel.popupOwed = owed
        updater.updatePending = true
        return (controller, item, updater)
    }

    @Test("the owed click opens the popup, the next one the menu")
    func onceThenTheMenu() throws {
        let (controller, item, updater) = controller()
        defer { withExtendedLifetime(controller) {} }
        #expect(item.menu == nil)
        let button = try #require(item.button)
        #expect(button.sendAction(button.action, to: button.target))
        #expect(updater.channel.opened == 1)
        updater.channel.popupOwed = false
        updater.updatePending = false
        #expect(item.menu != nil)
    }

    @Test("a press on the icon of an open popup only closes it")
    func openPopupTakesThePress() throws {
        let (controller, item, updater) = controller()
        defer { withExtendedLifetime(controller) {} }
        updater.channel.popupDoor.onOpen()
        updater.channel.popupOwed = false
        updater.updatePending = false
        #expect(item.menu == nil)
        let button = try #require(item.button)
        #expect(button.sendAction(button.action, to: button.target))
        #expect(updater.channel.closed == 1 && updater.channel.opened == 0)
        #expect(item.menu == nil)
        updater.channel.popupDoor.onClose()
        #expect(item.menu != nil)
    }

    @Test("a dot that owes no popup keeps the menu")
    func notOwed() {
        let (controller, item, _) = controller(owed: false)
        defer { withExtendedLifetime(controller) {} }
        #expect(item.menu != nil)
    }

    @Test("what outranks the update keeps the menu")
    func outranked() {
        let (controller, item, _) = controller()
        controller.setWarning(true)
        #expect(item.menu != nil)
        controller.setWarning(false)
        #expect(item.menu == nil)
        controller.setConfigError(true)
        #expect(item.menu != nil)
        controller.setConfigError(false)
        controller.setTilingIdle(true)
        #expect(item.menu != nil)
        controller.setTilingIdle(false)
        controller.setBootPhase(.scanning(scanned: 0, total: 1))
        #expect(item.menu != nil)
        controller.setBootPhase(.ready)
        #expect(item.menu == nil)
    }

    /// An update found while the menu is up must not take the menu
    /// from under the pointer.
    @Test("an open menu keeps its item until it closes")
    func openMenuStays() {
        let (controller, item, updater) = controller(owed: false)
        controller.menuWillOpen(NSMenu())
        updater.channel.popupOwed = true
        updater.updatePending = true
        #expect(item.menu != nil)
        controller.menuDidClose(NSMenu())
        #expect(item.menu == nil)
    }

    @Test("the tooltip says what the click does")
    func tooltip() throws {
        let (controller, item, updater) = controller()
        defer { withExtendedLifetime(controller) {} }
        #expect(item.button?.toolTip?.contains("click to see") == true)
        updater.updateStep = .ready
        updater.updatePending = true
        #expect(item.button?.toolTip?.contains("click to see") == true)
        updater.channel.popupOwed = false
        updater.updatePending = true
        #expect(item.button?.toolTip?.contains("open the menu") == true)
    }

    @Test("the popup counts as the menu for Core")
    func countsAsTheMenu() {
        let (controller, _, updater) = controller()
        var log: [String] = []
        controller.onMenuOpen = { log.append("open") }
        controller.onMenuClose = { log.append("close") }
        updater.channel.popupDoor.onOpen()
        updater.channel.popupDoor.onClose()
        #expect(log == ["open", "close"])
    }
}
