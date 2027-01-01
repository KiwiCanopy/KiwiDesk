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
            // Space 1 is the active one.
            for raw in [UInt32(1), 2] {
                core.state.apply(.windowCreated(window(raw)))
            }
            for raw in [UInt32(3), 4, 5] {
                core.state.windows.upsert(window(raw))
                core.state.workspaces.add(WindowID(raw), to: "2")
            }
            core.state.workspaces.focus(WindowID(1), in: "1")
            controller.watch()
        }

        /// Each of an app of its own.
        private func window(_ raw: UInt32) -> ManagedWindow {
            ManagedWindow(
                id: WindowID(raw),
                pid: pid_t(90_000 + raw),
                appName: "App \(raw)"
            )
        }

        func run(_ command: String, _ args: JSONValue...) -> Bool {
            core.execute(command, args: args).isSuccess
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

    enum Way: CaseIterable {
        case drop, dropBeside, several, swap, out
        case moveToSpace, moveToWindow
    }

    @Test("every move into or out of the shown Space", arguments: Way.allCases)
    func moves(_ way: Way) {
        let fixture = Fixture()
        defer { fixture.end() }
        let core = fixture.core
        let beside = KiwiCore.OverviewSlot(WindowID(1), .before)
        func drop(
            _ ids: [UInt32],
            _ slot: KiwiCore.OverviewSlot?,
            _ space: SpaceID = "1"
        ) -> Bool {
            core.overviewDrop(
                ids.map { WindowID($0) },
                at: slot,
                in: space,
                follow: false
            ).isEmpty
        }
        let moved =
            switch way {
            case .drop: drop([3], nil)
            case .dropBeside: drop([3], beside)
            case .several: drop([3, 4], beside)
            case .swap: core.overviewSwap(WindowID(3), WindowID(1))
            case .out: drop([1], nil, "2")
            case .moveToSpace:
                fixture.run("move_to_space", .string("1"), .number(3))
            case .moveToWindow:
                fixture.run(
                    "move_to_window",
                    .number(1),
                    .string("before"),
                    .number(3)
                )
            }
        #expect(moved)
        #expect(fixture.loses() && fixture.keyed == 1)
    }

    @Test("a move that follows closes it")
    func follows() {
        let fixture = Fixture()
        defer { fixture.end() }
        #expect(
            fixture.run(
                "move_to_space_and_follow",
                .string("2"),
                .number(1)
            )
        )
        #expect(!fixture.loses())
    }
}
