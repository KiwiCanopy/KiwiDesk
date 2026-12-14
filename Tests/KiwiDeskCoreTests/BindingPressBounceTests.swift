import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// One clock for the ledger, the core and the binding's stamp;
/// the tests step it on the main actor alone.
private final class Uptime: @unchecked Sendable {
    var now: TimeInterval = 1_000
}

/// Two apps' windows in an active Scrolling Space, `other` focused,
/// with the core reading `keys.lastKeyPress()`, as boot wires it
/// (#3919), and every clock on one uptime.
@MainActor
private func makeFixture() -> (
    core: KiwiCore, target: WindowID, other: WindowID, clock: Uptime
) {
    let core = makeTestCore(
        configDirectory: testTemporaryDirectory.appendingPathComponent(
            "kiwidesk-binding-bounce-\(UUID().uuidString)"
        )
    )
    core.tiler.visibleBounds = { _ in
        CGRect(x: 0, y: 25, width: 1440, height: 875)
    }
    for id in 1...2 {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(UInt32(id)),
                    pid: pid_t(900_300 + id),
                    appName: "App\(id)",
                    frame: CGRect(
                        x: 500 * CGFloat(id - 1),
                        y: 0,
                        width: 400,
                        height: 300
                    )
                )
            )
        )
    }
    let target = WindowID(1)
    let other = WindowID(2)
    let space = core.state.workspaces.space(of: target)!
    _ = core.execute(
        "set_mode",
        args: [.string(space.raw), .string("scrolling")]
    )
    let clock = Uptime()
    core.wallClock = { Date(timeIntervalSince1970: clock.now) }
    core.tiler.placements.clock = { clock.now }
    core.tiler.placements.forgetAll()
    core.keys.pressClock = { clock.now }
    core.pressedActivation.lastKeyPress = { [unowned core] in
        core.keys.lastKeyPress()
    }
    core.state.workspaces.focus(other, in: space)
    return (core, target, other, clock)
}

private let targetPid: pid_t = 900_301

@MainActor
private func place(_ core: KiwiCore, _ window: WindowID) {
    core.tiler.placements.stamp(
        window,
        target: CGRect(x: 800, y: 100, width: 400, height: 300)
    )
}

@MainActor
private func answer(_ core: KiwiCore, _ target: WindowID) {
    core.noteAppActivation(
        AppActivation(pid: targetPid, bundleID: nil, launchedAt: nil)
    )
    core.handle(.windowFocused(target))
}

/// A binding fired after a pan is the user's pick; a binding that
/// itself pans, answered by an app focusing itself, is still the
/// bounce, because its stamp predates the placement it made.
@Suite("A fired binding and the placement bounce (#3919)")
@MainActor
struct BindingPressBounceTests {
    @Test("A binding fired after the pan is honored")
    func afterThePanIsHonored() {
        let (core, target, _, clock) = makeFixture()
        place(core, target)
        clock.now += 1.2
        core.keys.firePress(id: nil, label: "hyper+t") {}
        clock.now += 0.2
        answer(core, target)
        #expect(core.activeSpace?.focused == target)
    }

    @Test("A binding that pans, then a self-focus, is still bounced")
    func panningBindingIsBounced() {
        let (core, target, other, clock) = makeFixture()
        clock.now += 1.2
        core.keys.firePress(id: nil, label: "ctrl+alt+right") {
            clock.now += 0.05
            place(core, target)
            clock.now += 0.05
        }
        clock.now += 0.2
        answer(core, target)
        #expect(core.activeSpace?.focused == other)
    }
}
