import Foundation
import Testing

@testable import KiwiDeskCore

/// The fixture's apps: pids no process holds (tests-machine.md). `left` is
/// in front before the switch, `anchor` owns the arriving Space's
/// window, `third` is any other app.
private let left: pid_t = 900_301
private let anchorApp: pid_t = 900_302
private let third: pid_t = 900_303

/// The switch's moment in these fixtures.
private let switchedAt = Date(
    timeIntervalSinceReferenceDate: 800_000_000
)

/// How the user's press reaches the record.
enum SettlePress: CaseIterable, Sendable {
    case key, click
}

/// Which settle a wiring case drives.
enum SettleKind: CaseIterable, Sendable {
    case space, move
}

/// A ⌘Tab back to the app the switch left is indistinguishable, by
/// the front app alone, from the switch's activate never landing
/// (#463); before that app reports its window, the settle re-raised
/// the anchor over it (#3913). A press after the switch that brought
/// the front app forward is the user's, so the settle stands down;
/// the switch's own press, a press to another app, or no press at
/// all still re-raises.
@Suite("Space-switch settle yields to a press (#3913)", .serialized)
@MainActor
struct SpaceSwitchSettlePressTests {
    /// Window 10 of `left` on Space 1, window 20 of `anchorApp` on
    /// Space 2, the switch to Space 2 made at `switchedAt`, and
    /// `left` still in front.
    private func switched() -> (KiwiCore, logs: () -> [String]) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-settle-press-\(UUID().uuidString)"
                )
        )
        var lines: [String] = []
        core.onLog = { lines.append($0) }
        core.wallClock = { switchedAt }
        core.frontmostPIDProvider = { left }
        for (raw, pid) in [(UInt32(10), left), (20, anchorApp)] {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(raw),
                        pid: pid,
                        appName: "App\(pid)"
                    )
                )
            )
        }
        core.moveWindow(
            WindowID(20),
            to: SpaceID(2),
            follow: false,
            origin: .declaration
        )
        core.execute("focus_space", args: [.string("2")])
        // The switch's own settle would answer for a case's.
        core.deferred.cancel(.spaceSettle)
        lines = []
        return (core, { lines })
    }

    /// The user presses `after` seconds past the switch, and `pid`
    /// comes forward 50 ms later through the activation door.
    private func press(
        _ core: KiwiCore,
        _ pid: pid_t,
        after: TimeInterval,
        by kind: SettlePress
    ) {
        let pressed = switchedAt.addingTimeInterval(after)
        let activated = pressed.addingTimeInterval(0.05)
        switch kind {
        case .key:
            core.pressedActivation.lastKeyPress = {
                .init(
                    at: pressed.timeIntervalSinceReferenceDate,
                    age: activated.timeIntervalSince(pressed)
                )
            }
        case .click:
            core.pressedActivation.notePress(
                at: pressed,
                absorbed: false
            )
        }
        core.wallClock = { activated }
        core.noteAppActivation(
            .init(pid: pid, bundleID: nil, launchedAt: nil),
            now: activated
        )
    }

    private func settle(_ core: KiwiCore) {
        core.reassertSwitchFocus(
            priorFrontmost: left,
            since: switchedAt,
            context: "space settle"
        )
    }

    private func reRaised(_ logs: [String]) -> Bool {
        logs.contains { $0.contains("re-raising window 20") }
    }

    @Test(
        "A ⌘Tab back after the switch keeps the front",
        arguments: SettlePress.allCases
    )
    func pressBackStands(kind: SettlePress) {
        let (core, logs) = switched()
        press(core, left, after: 0.4, by: kind)
        settle(core)
        #expect(!reRaised(logs()))
    }

    @Test("With no press the settle still re-raises")
    func noPressReRaises() {
        let (core, logs) = switched()
        settle(core)
        #expect(reRaised(logs()))
    }

    @Test(
        "The switch's own press is no switch back",
        arguments: SettlePress.allCases,
        [-0.1, 0]
    )
    func ownPressReRaises(kind: SettlePress, after: TimeInterval) {
        let (core, logs) = switched()
        press(core, left, after: after, by: kind)
        // The settle reads it 300 ms past the switch, as in production.
        core.wallClock = { switchedAt.addingTimeInterval(0.3) }
        settle(core)
        #expect(reRaised(logs()))
    }

    @Test("A press to another app is no switch back")
    func otherAppReRaises() {
        let (core, logs) = switched()
        press(core, third, after: 0.4, by: .key)
        settle(core)
        #expect(reRaised(logs()))
    }

    /// Through the two schedulers: the moment is the scheduling's,
    /// so a press between it and the settle stands. A moment read
    /// when the settle fires would come after the press.
    @Test(
        "Both settles read the press since their scheduling",
        arguments: SettleKind.allCases,
        [true, false]
    )
    func schedulersCaptureTheMoment(
        kind: SettleKind,
        pressed: Bool
    ) async {
        let (core, logs) = switched()
        switch kind {
        case .space:
            core.scheduleSpaceSettle(SpaceID(2), priorFrontmost: left)
        case .move:
            core.scheduleMoveSettle(
                origin: SpaceID(2),
                priorFrontmost: left
            )
        }
        if pressed {
            press(core, left, after: 0.4, by: .key)
        } else {
            core.wallClock = { switchedAt.addingTimeInterval(0.45) }
        }
        let slot: DeferredTasks.Key =
            kind == .space ? .spaceSettle : .moveSettle
        let task = core.deferred.task(for: slot)
        #expect(task != nil, "no settle was scheduled")
        await task?.value
        #expect(reRaised(logs()) == !pressed)
    }
}
