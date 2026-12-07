import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A session-store heal never writes from a membership a Desktop
/// switch mixed (#2907): while a member is on a Desktop nobody
/// shows, or inside the switch's grace, the track heal stands
/// down; once the Space holds only shown windows, they heal
/// as they always did. Display and `min_window_size` pinned
/// (#531, #660).
@Suite(
    "Heals stand down over a mixed membership (#2907)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct HealStandDownTests {
    private let away = WindowID(2)

    private func makeCore(
        windows count: Int,
        mode: String
    ) -> (KiwiCore, SpaceID) {
        let directory =
            testTemporaryDirectory
            .appendingPathComponent(
                "kiwidesk-heal-stand-down-\(UUID().uuidString)"
            )
        let core = makeTestCore(configDirectory: directory)
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        #expect(core.tiler.settings.minWindowSizes == MinWindowSizes(all: 300))
        if mode == "track" {
            core.execute(
                "track.set_new_window",
                args: [.string("own_track")]
            )
        }
        for id in 1...count {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(id)),
                        pid: pid_t(id),
                        appName: "App\(id)"
                    )
                )
            )
        }
        let space = core.state.workspaces.space(of: WindowID(1))!
        core.execute(
            "set_mode",
            args: [.string(space.raw), .string(mode)]
        )
        core.state.workspaces.focus(WindowID(1), in: space)
        return (core, space)
    }

    /// w1's track weight, which the session heal shaves from 10.
    private func weight(_ core: KiwiCore, _ space: SpaceID) -> Double? {
        core.state.workspaces[space]?.trackWeights[WindowID(1)]
    }

    /// A three-track Space whose first weight the heal must shave.
    private func shaveable() -> (KiwiCore, SpaceID) {
        let (core, space) = makeCore(windows: 3, mode: "track")
        core.state.workspaces.withSpace(space) {
            $0.trackWeights[WindowID(1)] = 10
        }
        return (core, space)
    }

    /// The weight one retile leaves, with `offShown` the windows
    /// the shown-Desktop read places off every shown Desktop and
    /// `sinceSwitch` the last switch's age.
    private func healed(
        offShown: Set<WindowID>,
        sinceSwitch: TimeInterval = 60
    ) -> Double? {
        let (core, space) = shaveable()
        core.desktopMemory.readOffShown = { !offShown.isDisjoint(with: $0) }
        core.lastDesktopSwitch = Date(timeIntervalSinceNow: -sinceSwitch)
        core.retile()
        return weight(core, space)
    }

    @Test("A member on a Desktop nobody shows stands the heal down")
    func awayMemberStandsDown() {
        #expect(healed(offShown: [away]) == 10)
        #expect(healed(offShown: []) != 10)
    }

    @Test("The switch's grace stands the heal down, and only it")
    func graceStandsDown() {
        let inside = healed(offShown: [], sinceSwitch: 0.1)
        let past = healed(
            offShown: [],
            sinceSwitch: EventLoop.spaceSwitchCoalesceGrace + 0.1
        )
        #expect(inside == 10)
        #expect(past != 10)
    }

    /// A quiet switch makes no event after its grace, so the stand-
    /// down owes the pass that heals (#2907 review).
    @Test("A stand-down in the grace owes the pass after it")
    func graceOwesTheHeal() {
        let (core, space) = shaveable()
        core.lastDesktopSwitch = Date()
        core.retile()
        #expect(weight(core, space) == 10)
        #expect(core.deferred.isScheduled(.applySettlePass))
        core.lastDesktopSwitch = .distantPast
        core.payApplySettlePass(until: .now, restedAtLastLook: true)
        #expect(weight(core, space) == healed(offShown: []))
    }

    /// The device ratchet (2026-11-02): mixed passes wrote the
    /// shared store one way, then the other. A mixed pass now
    /// leaves the pure heal exactly where it alone would land.
    @Test("A mixed pass then a pure one lands where the pure heal does")
    func mixedThenPureIsPure() {
        let (core, space) = shaveable()
        core.lastDesktopSwitch = .distantPast
        core.desktopMemory.readOffShown = { $0.contains(self.away) }
        core.retile()
        #expect(weight(core, space) == 10)
        core.desktopMemory.readOffShown = { _ in false }
        core.retile()
        #expect(weight(core, space) == healed(offShown: []))
    }
}
