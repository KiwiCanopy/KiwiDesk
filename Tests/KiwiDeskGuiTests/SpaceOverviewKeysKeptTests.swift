import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// When the open overview takes a lost keyboard back (#4528).
@Suite("The Space overview keeps the keyboard (#4528)", .serialized)
@MainActor
struct SpaceOverviewKeysKeptTests {
    @MainActor
    private final class Fixture {
        let core = makeTestCore()
        let controller: SpaceOverviewController
        let rig = SpaceOverviewRig([
            [.init(id: "1", windows: [1], isShown: true)]
        ])
        var now: TimeInterval = 100
        var keyed = 0
        private let uptime = JumpActs.uptime

        init() {
            controller = SpaceOverviewController(core: core)
            rig.open()
            controller.after = { _, _ in }
            controller.handBack.nextTurn = { $0() }
            controller.handBack.orderFrontKey = { [unowned self] _ in
                keyed += 1
            }
            controller.opening = SpaceOverviewController.Opening(
                model: rig.model,
                art: SpaceOverviewArt(),
                pictures: nil,
                panels: [],
                views: [],
                keys: SpaceOverviewKeyPanel(.zero),
                field: SpaceOverviewField(frame: .zero)
            )
            JumpActs.uptime = { [unowned self] in now }
        }

        func end() { JumpActs.uptime = uptime }

        /// Another app takes the keyboard; whether it stays open.
        func loses() -> Bool {
            controller.windowDidResignKey(
                Notification(
                    name: NSWindow.didResignKeyNotification,
                    object: controller.opening?.keys
                )
            )
            return controller.isOpen
        }
    }

    @Test("a loss right after is taken back, a later one closes")
    func grace() {
        let fixture = Fixture()
        defer { fixture.end() }
        fixture.controller.keepKeys()
        fixture.now += SpaceOverviewController.keysGrace - 0.1
        #expect(fixture.loses() && fixture.keyed == 1)
        fixture.now += 0.2
        #expect(!fixture.loses() && fixture.keyed == 1)
    }
}
