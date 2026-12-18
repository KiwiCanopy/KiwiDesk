import AppKit
import Foundation
import Testing

@testable import KiwiDeskCore

/// KiwiVision steps aside while macOS's window-sharing picker is
/// open, whose button sits below the plates, and returns once the
/// picker's windows are gone (#3968). The list decides; a create or
/// a destroy only says when to read it.
@Suite("KiwiVision and the sharing picker (#3968)")
@MainActor
struct KiwiVisionPickerTests {
    private final class Reads {
        var list: [FloatDetection.ListedWindow] = []
        var count = 0
        var lookups = 0
        var level: Int? = 0
        var answers = true
    }

    private static let controlCenter: pid_t = 910_001
    private static let overlay = WindowID(70)

    private let desk = PocketVisionDesk()
    private let plate = InertVisionPlate()
    private let reads = Reads()
    private var core: KiwiCore { desk.core }

    init() {
        _ = core.execute("kiwivision.toggle", args: [.string("off")])
        core.vision.clear()
        core.vision.plateFactory = { [plate] in plate }
        core.vision.listWindows = { [reads] in
            reads.count += 1
            return reads.list
        }
        core.vision.windowLevel = { [reads] _ in reads.level }
        core.eventLoop.processIdentity.appAt = { [reads] pid in
            reads.lookups += 1
            guard reads.answers else { return nil }
            return RunningApp(
                pid: pid,
                activationPolicy: .accessory,
                ref: AppRef(
                    bundleID: pid == Self.controlCenter
                        ? KiwiCore.pickerApp : "test.kiwi.helper",
                    name: "Kontrollzentrum"
                )
            )
        }
        core.state.apply(.windowFocused(WindowID(1)))
    }

    private func listed(
        layer: Int,
        pid: pid_t = controlCenter
    ) -> FloatDetection.ListedWindow {
        FloatDetection.ListedWindow(
            number: Self.overlay.raw,
            pid: pid,
            layer: layer,
            frame: CGRect(x: 0, y: 0, width: 300, height: 200),
            owner: "Kontrollzentrum"
        )
    }

    private func turnOn() { _ = core.execute("kiwivision.toggle") }

    /// Lands the one look a create or a destroy owes, awaited by
    /// its own task, so no clock decides (#344). Nothing owed is a
    /// failure, never a wait.
    private func landTheLook(_ core: KiwiCore) async {
        #expect(core.vision.picker.checkOwed)
        guard core.vision.picker.checkOwed else { return }
        await core.deferred.task(for: .visionPicker)?.value
    }

    /// A burst's wait is over at once; an open picker's next look
    /// is parked, so only an event can close it.
    private static let burstsOnly: @Sendable (Duration) async -> Void = {
        guard $0 != KiwiCore.pickerCheckDelay else { return }
        try? await Task.sleep(for: .seconds(600))
    }

    @Test("the plates go while the picker is open and come back")
    func stepsAsideAndReturns() async {
        core.deferred.sleep = Self.burstsOnly
        turnOn()
        #expect(plate.isShown)
        reads.list = [listed(layer: 0)]
        core.windowServerChanged(.created, id: Self.overlay)
        await landTheLook(core)
        #expect(!plate.isShown)
        #expect(core.kiwiVisionIsOn)
        reads.list = []
        core.windowServerChanged(.destroyed, id: Self.overlay)
        await landTheLook(core)
        #expect(plate.isShown)
    }

    /// A destroy may never arrive: an open picker is looked for
    /// again on its own.
    @Test("a picker that closes unheard still brings the plates back")
    func lostDestroy() async {
        core.deferred.sleep = { _ in }
        reads.list = [listed(layer: 0)]
        turnOn()
        #expect(!plate.isShown)
        reads.list = []
        await core.deferred.task(for: .visionPicker)?.value
        #expect(plate.isShown)
        #expect(core.deferred.isScheduled(.visionPicker) == false)
    }

    /// macOS repeats creates and destroys for a window that stays,
    /// so a destroy alone closes nothing.
    @Test("a destroy while the picker's windows stay changes nothing")
    func destroyIsNoVerdict() async {
        core.deferred.sleep = Self.burstsOnly
        reads.list = [listed(layer: 0)]
        turnOn()
        let before = reads.count
        core.windowServerChanged(.destroyed, id: Self.overlay)
        #expect(core.vision.picker.isOpen)
        await landTheLook(core)
        #expect(reads.count == before + 1)
        #expect(plate.orders.isEmpty)
        #expect(core.vision.picker.isOpen)
        #expect(!plate.isShown)
    }

    @Test(
        "only Control Center's windows among the windows are the picker",
        arguments: [
            (0, true), (-1, true), (-2, false), (1, false),
            (25, false), (101, false), (499, false),
        ]
    )
    func signature(_ layer: Int, _ isPicker: Bool) {
        reads.list = [listed(layer: layer)]
        turnOn()
        #expect(core.vision.picker.isOpen == isPicker)
        reads.list = [listed(layer: layer, pid: 910_002)]
        core.readVisionPicker()
        #expect(!core.vision.picker.isOpen)
    }

    @Test("turning on over an open picker shows no plate")
    func turnsOnAside() {
        reads.list = [listed(layer: 0)]
        turnOn()
        #expect(!plate.isShown)
        #expect(core.vision.picker.isOpen)
    }

    @Test("turning off forgets the picker")
    func offForgets() {
        reads.list = [listed(layer: 0)]
        turnOn()
        _ = core.execute("kiwivision.toggle")
        #expect(!core.vision.picker.isOpen)
        #expect(!core.deferred.isScheduled(.visionPicker))
    }

    /// No look while KiwiVision is off, none for a close while no
    /// picker is open, one for a burst of creates, and nothing
    /// looks again while none is open.
    @Test("a look is owed by a create alone, once per burst")
    func cadence() async {
        core.windowServerChanged(.created, id: Self.overlay)
        #expect(!core.deferred.isScheduled(.visionPicker))
        core.deferred.sleep = { _ in }
        turnOn()
        let before = reads.count
        core.windowServerChanged(.destroyed, id: Self.overlay)
        #expect(!core.deferred.isScheduled(.visionPicker))
        core.windowServerChanged(.created, id: Self.overlay)
        let owed = core.deferred.task(for: .visionPicker)
        for _ in 0..<4 {
            core.windowServerChanged(.created, id: Self.overlay)
        }
        // Never pushed back: a steady stream would put it off for
        // good.
        #expect(core.deferred.task(for: .visionPicker) == owed)
        await landTheLook(core)
        #expect(reads.count == before + 1)
        #expect(!core.deferred.isScheduled(.visionPicker))
    }

    /// A menu or a tooltip opens at a higher level, and costs no
    /// list read; a level that cannot be read does.
    @Test(
        "only a new window on the picker's layers reads the list",
        arguments: [(101, 0), (25, 0), (0, 1), (-1, 1), (nil, 1)]
    )
    func levelSparesTheList(_ level: Int?, _ expected: Int) async {
        core.deferred.sleep = Self.burstsOnly
        turnOn()
        reads.level = level
        let before = reads.count
        core.windowServerChanged(.created, id: Self.overlay)
        await landTheLook(core)
        #expect(reads.count == before + expected)
        #expect(core.vision.picker.created.isEmpty)
    }

    @Test("an app is looked up once while its windows stay listed")
    func lookupsAreKept() {
        reads.list = [listed(layer: 0, pid: 910_002)]
        turnOn()
        for _ in 0..<3 { core.readVisionPicker() }
        #expect(reads.lookups == 1)
        reads.list = []
        core.readVisionPicker()
        reads.list = [listed(layer: 0)]
        core.readVisionPicker()
        #expect(reads.lookups == 2)
        #expect(core.vision.picker.isOpen)
    }

    /// LaunchServices can answer nothing for a running process for
    /// a moment (#1785).
    @Test("a lookup that answered nothing is asked again")
    func unansweredLookupRetries() {
        reads.list = [listed(layer: 0)]
        reads.answers = false
        turnOn()
        #expect(!core.vision.picker.isOpen)
        reads.answers = true
        core.readVisionPicker()
        #expect(core.vision.picker.isOpen)
    }

    /// The one look that repeats, and only while a picker is open.
    @Test("an open picker is looked for again each second")
    func recheckPace() async {
        let (asked, asks) = AsyncStream.makeStream(of: Duration.self)
        core.deferred.sleep = { asks.yield($0) }
        reads.list = [listed(layer: 0)]
        turnOn()
        reads.list = []
        await core.deferred.task(for: .visionPicker)?.value
        asks.finish()
        var waits: [Duration] = []
        for await wait in asked { waits.append(wait) }
        #expect(waits.contains(.seconds(1)))
    }

    /// A lens's reminder pill would lie over the button.
    @Test("a landing a lens holds ends as the picker opens")
    func endsTheHold() async {
        let (held, heldPlate) = VisionHoldFixture.core()
        held.deferred.sleep = Self.burstsOnly
        VisionHoldFixture.focus(held, VisionHoldFixture.stranger)
        #expect(held.vision.hold != nil)
        held.eventLoop.processIdentity = core.eventLoop.processIdentity
        held.vision.windowLevel = { _ in 0 }
        held.vision.listWindows = { [listed(layer: 0)] }
        held.windowServerChanged(.created, id: Self.overlay)
        await landTheLook(held)
        #expect(held.vision.picker.isOpen)
        #expect(held.vision.hold == nil)
        #expect(!heldPlate.isShown)
        held.deferred.cancelAll()
    }

    /// A pocket window that is out keeps its clear area across the
    /// picker (#2446).
    @Test("the plates return with the pocket window still clear")
    func pocketAcrossThePicker() async {
        core.deferred.sleep = { _ in }
        desk.takeOut(3)
        reads.list = [listed(layer: 0)]
        turnOn()
        #expect(!plate.isShown)
        reads.list = []
        await core.deferred.task(for: .visionPicker)?.value
        #expect(plate.isShown)
        #expect(desk.clear == [3])
    }
}
