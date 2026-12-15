import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// When the keyboard tap stamps (#3914): the placement ledger
/// opens the gate at a stamp, before the frame is written, and the
/// gate closes once no entry is live, so typing outside a
/// placement's echo window costs nothing.
@Suite("Key stamp gate (#3914)")
@MainActor
struct KeyStampGateTests {
    private final class Rig {
        var now: TimeInterval = 100
        var pending: [(TimeInterval, @MainActor () -> Void)] = []
    }

    private func makeRig() -> (KiwiCore, Rig) {
        let core = makeTestCore(
            configDirectory: testTemporaryDirectory.appendingPathComponent(
                "kiwidesk-key-gate-\(UUID().uuidString)"
            )
        )
        let rig = Rig()
        core.tiler.placements.clock = { rig.now }
        core.tiler.placements.forgetAll()
        core.tiler.placements.onStamp = { [unowned core] in
            core.placementWillWrite()
        }
        core.keyStampGate.schedule = { delay, body in
            rig.pending.append((delay, body))
        }
        return (core, rig)
    }

    private func runNext(_ rig: Rig) -> TimeInterval? {
        guard !rig.pending.isEmpty else { return nil }
        let (delay, body) = rig.pending.removeFirst()
        rig.now += delay
        body()
        return delay
    }

    private let frame = CGRect(x: 0, y: 0, width: 400, height: 300)

    @Test("A placement opens the gate and its lapse closes it")
    func opensAndCloses() {
        let (core, rig) = makeRig()
        #expect(!core.keys.keyPressStamp.gateOpen)
        core.tiler.placements.stamp(WindowID(1), target: frame)
        #expect(core.keys.keyPressStamp.gateOpen)
        #expect(rig.pending.count == 1)
        #expect(runNext(rig) == PlacementLedger.echoWindow)
        #expect(!core.keys.keyPressStamp.gateOpen)
        #expect(rig.pending.isEmpty)
        #expect(!core.keyStampGate.armed)
    }

    @Test("A later placement or renewal keeps it open to its lapse")
    func laterEntryExtends() {
        let (core, rig) = makeRig()
        core.tiler.placements.stamp(WindowID(1), target: frame)
        rig.now += 1.5
        core.tiler.placements.stamp(WindowID(2), target: frame)
        #expect(rig.pending.count == 1)  // one lapse check at a time
        rig.now -= 1.5
        _ = runNext(rig)  // 2 s after the first: the second is live
        #expect(core.keys.keyPressStamp.gateOpen)
        let wait = runNext(rig)
        #expect(abs((wait ?? 0) - 1.5) < 1e-9)
        #expect(!core.keys.keyPressStamp.gateOpen)
    }

    @Test("A renewal holds the gate open to the renewed lapse")
    func renewalExtends() {
        let (core, rig) = makeRig()
        core.tiler.placements.stamp(WindowID(1), target: frame)
        rig.now += 1.5
        core.tiler.placements.renew(WindowID(1))
        rig.now -= 1.5
        _ = runNext(rig)  // the first lapse: renewed, still live
        #expect(core.keys.keyPressStamp.gateOpen)
        let wait = runNext(rig)
        #expect(abs((wait ?? 0) - 1.5) < 1e-9)
        #expect(!core.keys.keyPressStamp.gateOpen)
    }

    @Test("A focus step off a window opens it too")
    func displacementOpens() {
        let (core, _) = makeRig()
        core.tiler.placements.noteDisplaced(WindowID(1), frame: frame)
        #expect(core.keys.keyPressStamp.gateOpen)
    }

    /// A ⌘Tab right after a focus no placement accompanied is the
    /// press the raise hand-back reads (#3859).
    @Test("A focus moment holds the gate to its own lapse")
    func focusMomentHolds() {
        let (core, rig) = makeRig()
        let at = Date(timeIntervalSinceReferenceDate: 800_000_000)
        core.wallClock = { at }
        core.noteAnchorFocus(WindowID(1))
        #expect(core.keys.keyPressStamp.gateOpen)
        core.wallClock = { at.addingTimeInterval(0.4) }
        _ = runNext(rig)
        #expect(core.keys.keyPressStamp.gateOpen)
        core.wallClock = { at.addingTimeInterval(2) }
        let wait = runNext(rig)
        #expect(abs((wait ?? 0) - 0.6) < 1e-6)  // a Date's precision
        #expect(!core.keys.keyPressStamp.gateOpen)
    }

    @Test("The ledger's time until its last live entry lapses")
    func liveFor() {
        let (core, rig) = makeRig()
        #expect(core.tiler.placements.liveFor() == nil)
        core.tiler.placements.stamp(WindowID(1), target: frame)
        rig.now += 1
        core.tiler.placements.stamp(WindowID(2), target: frame)
        #expect(core.tiler.placements.liveFor() == 2)
        rig.now += 2
        #expect(core.tiler.placements.liveFor() == nil)
    }

    @Test("The manager tells the tap only of a change, and a new tap")
    func managerAppliesOnChange() throws {
        let manager = KeybindingManager(registrar: NoopHotkeyRegistrar())
        manager.onLog = { _ in }
        var made: [FakeKeyboardTap] = []
        manager.makeKeyboardTap = { consumers, fire, _ in
            let tap = FakeKeyboardTap(consumers, fire)
            made.append(tap)
            return tap
        }
        manager.bind(try #require(KeyCombo.parse("cmd+h")), ref: 1)
        let tap = try #require(made.last)
        #expect(tap.gateApplied == 1)  // built in the gate's state
        manager.setKeyStampGate(open: true)
        manager.setKeyStampGate(open: true)
        #expect(tap.gateApplied == 2)
        manager.setKeyStampGate(open: false)
        #expect(tap.gateApplied == 3)
    }
}
