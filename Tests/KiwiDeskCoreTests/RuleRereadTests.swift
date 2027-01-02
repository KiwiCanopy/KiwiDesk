import AppKit
import ApplicationServices
import Testing

@testable import KiwiDeskCore

/// A config load, a profile load and a rule write ask every app for
/// its windows again. Each list is read off the main actor and lands
/// on its own, and one read under the old rules judges nothing under
/// the new ones. Every read is held here until a test lands it.
@Suite("Window rules are judged again off main")
@MainActor
struct RuleRereadTests {
    private final class FakeObserver: AppObserving {
        var onNotification: @MainActor (String, AXUIElement) -> Void = {
            _,
            _ in
        }
        let needsRegistrationRepair = false
        func observe(window: AXUIElement) {}
        func repairRegistration() {}
        func invalidate() {}
    }

    @MainActor
    final class Box {
        /// The apps asked for their list, in order.
        var asked: [pid_t] = []
        var held: [(pid: pid_t, work: @Sendable () -> Void)] = []
        /// The layer every window is drawn on.
        var layer = 0
        /// Whether the app's window cannot be resized.
        var fixedSize = false
        /// Whether the window's reads fail.
        var fails = false
        /// Whether a callback has changed the rules.
        var changed = false

        /// Lands the oldest held read of `pid`.
        func land(_ pid: pid_t) throws {
            let index = try #require(held.firstIndex { $0.pid == pid })
            held.remove(at: index).work()
        }
    }

    let slow: pid_t = 727_801
    let quick: pid_t = 727_802

    func ref(_ pid: pid_t) -> AppRef {
        AppRef(bundleID: "test.kiwi.\(pid)", name: "\(pid)")
    }

    func window(_ pid: pid_t) -> WindowID {
        WindowID(UInt32(pid))
    }

    /// A core observing two apps that list one standard window each.
    func makeCore(
        tracked: Bool = true
    ) -> (core: KiwiCore, box: Box) {
        let core = makeTestCore()
        let loop = core.eventLoop
        let box = Box()
        let pids = [slow, quick]
        loop.onLog = { _ in }
        loop.registersWorkspaceObservers = false
        loop.runningApplications = {
            pids.map {
                RunningApp(
                    pid: $0,
                    activationPolicy: .regular,
                    ref: AppRef(bundleID: "test.kiwi.\($0)", name: "\($0)")
                )
            }
        }
        loop.visiblePIDs = { [] }
        loop.applyAXMessagingTimeout = { _ in }
        loop.makeObserver = { _ in FakeObserver() }
        loop.readEnhancedUI = { _ in false }
        loop.writeEnhancedUI = { _, _ in }
        loop.writeManualAX = { _, _ in }
        loop.activationPolicy = { _ in .regular }
        loop.appIsHidden = { _ in false }
        loop.frontmostPID = { nil }
        loop.processIdentity.runs = { _ in true }
        loop.onScreenNormalWindowIDs = {
            Dictionary(
                uniqueKeysWithValues: pids.map {
                    ($0, [WindowID(UInt32($0))])
                }
            )
        }
        loop.axWindows = onMain { pid in
            box.asked.append(pid)
            return [AXUIElementCreateApplication(pid)]
        }
        loop.resolveWindowID = onMain { element in
            var pid: pid_t = 0
            AXUIElementGetPid(element, &pid)
            return WindowID(UInt32(pid))
        }
        loop.readFullscreen = { _ in false }
        // Drawn on the layer the list read judged it by.
        loop.offMain.readLayers = { _ in
            let layer = MainActor.assumeIsolated { box.layer }
            return { _ in layer }
        }
        loop.readLevel = { _ in box.layer }
        loop.readServer = { _ in
            FloatDetection.WindowServerSnapshot(
                layer: box.layer,
                alpha: 1,
                bounds: CGRect(x: 0, y: 0, width: 800, height: 600)
            )
        }
        // The live form is handed the real WindowServer's layer.
        loop.offMain.readFacts = { _, _ in
            let (fails, layer) = MainActor.assumeIsolated {
                (box.fails, box.layer)
            }
            return WindowFacts(
                role: fails ? "" : kAXWindowRole as String,
                subrole: fails ? "" : kAXStandardWindowSubrole as String,
                layer: layer,
                zoomable: { MainActor.assumeIsolated { !box.fixedSize } },
                title: { "" }
            )
        }
        loop.shadows.traits = onMain { _, id in
            id.map {
                WindowTraits(
                    id: $0,
                    hasTitlebarButton: true,
                    childCount: 3,
                    frame: .zero
                )
            }
        }
        loop.axReads.deliver = { work in
            MainActor.assumeIsolated { work() }
        }
        loop.axReads.dispatchOverride = { pid, work in
            box.held.append((pid, work))
        }
        #expect(loop.beginScan())
        loop.scanChunk(budget: nil)
        box.held = []
        box.asked = []
        for pid in pids where tracked {
            loop.elements[pid] = [
                window(pid): AXUIElementCreateApplication(pid)
            ]
            loop.detectedFloating[window(pid)] = .tiles
        }
        return (core, box)
    }

    @Test("an app that does not answer holds back no other app")
    func slowAppWaitsAlone() throws {
        let (core, box) = makeCore()
        defer { core.eventLoop.stop() }
        core.eventLoop.reconcileAll()
        // The call returned with no app asked on its thread.
        #expect(box.asked.isEmpty)
        #expect(box.held.map(\.pid) == [slow, quick])
        try box.land(quick)
        #expect(box.asked == [quick])
        #expect(box.held.map(\.pid) == [slow])
    }

    /// The read under way judged by the old rules; the one behind it
    /// judges by the new ones.
    @Test("a list read before a rule change judges nothing")
    func oldReadingJudgesNothing() throws {
        let (core, box) = makeCore()
        let loop = core.eventLoop
        defer { loop.stop() }
        loop.reconcileOffMain(pid: quick, app: ref(quick))
        core.installFloatRules(
            FloatRules(["test.kiwi.\(quick)"], guess: FloatGuess())
        )
        loop.reconcileAll()
        try box.land(quick)
        #expect(loop.detectedFloating[window(quick)] == .tiles)
        try box.land(quick)
        #expect(loop.detectedFloating[window(quick)] == .floats(.rule))
    }

    /// Nobody parked a read behind it: a profile bound to a Desktop
    /// changes the rules without asking every app. A fixed size is
    /// judged at adoption alone (#2070), so a verdict taken from the
    /// old reading would stand for good.
    @Test("a window found before a rule change is judged by the new rules")
    func arrivalIsJudgedByTheNewRules() throws {
        let (core, box) = makeCore(tracked: false)
        let loop = core.eventLoop
        defer { loop.stop() }
        box.fixedSize = true
        core.installFloatRules(
            FloatRules([], guess: FloatGuess(enabled: false))
        )
        var paid = 0
        loop.reconcileOffMain(pid: quick, app: ref(quick)) { paid += 1 }
        core.installFloatRules(FloatRules([], guess: FloatGuess()))
        try box.land(quick)
        // Not adopted, which would ask the app here: read again.
        #expect(loop.elements[quick]?.isEmpty != false)
        #expect(box.held.map(\.pid) == [quick])
        #expect(paid == 0)
        try box.land(quick)
        #expect(loop.detectedFloating[window(quick)] == .floats(.fixedSize))
        #expect(paid == 1)
        #expect(box.held.isEmpty)
    }

    @Test("with no read parked, an old reading judges nothing either")
    func unparkedOldReadingJudgesNothing() throws {
        let (core, box) = makeCore()
        let loop = core.eventLoop
        defer { loop.stop() }
        core.installFloatRules(
            FloatRules(["test.kiwi.\(quick)"], guess: FloatGuess())
        )
        loop.reconcileOffMain(pid: quick, app: ref(quick))
        core.installFloatRules(FloatRules([], guess: FloatGuess()))
        try box.land(quick)
        #expect(loop.detectedFloating[window(quick)] == .tiles)
        #expect(box.held.map(\.pid) == [quick])
    }

    /// A Desktop switch's own reads, overtaken by a rule change.
    @Test("a switch's old reading is read again")
    func switchReadingIsReadAgain() throws {
        let (core, box) = makeCore(tracked: false)
        let loop = core.eventLoop
        defer { loop.stop() }
        loop.switchReads.scheduleBound = { _, _ in }
        loop.beginSwitchReconcile()
        loop.requestSwitchReads()
        #expect(box.held.map(\.pid) == [slow, quick])
        core.installFloatRules(
            FloatRules(["test.kiwi.\(quick)"], guess: FloatGuess())
        )
        try box.land(slow)
        try box.land(quick)
        #expect(!loop.switchReads.isPending)
        #expect(loop.elements[quick]?.isEmpty != false)
        #expect(Set(box.held.map(\.pid)) == [slow, quick])
        try box.land(quick)
        #expect(loop.detectedFloating[window(quick)] == .floats(.rule))
    }

    /// The read behind it adopts the window, off the main actor.
    @Test("a window found before a rule change waits for the read behind")
    func arrivalWaitsForTheParkedRead() throws {
        let (core, box) = makeCore(tracked: false)
        let loop = core.eventLoop
        defer { loop.stop() }
        var paid = 0
        loop.reconcileOffMain(pid: quick, app: ref(quick)) { paid += 1 }
        core.installFloatRules(
            FloatRules(["test.kiwi.\(quick)"], guess: FloatGuess())
        )
        loop.reconcileAll()
        try box.land(quick)
        #expect(loop.elements[quick]?.isEmpty != false)
        #expect(paid == 0)
        try box.land(quick)
        #expect(loop.detectedFloating[window(quick)] == .floats(.rule))
        #expect(paid == 1)
    }

    /// A failed read wrote nothing, so the older list that did
    /// answer still judges the window.
    @Test("a failed live read outdates no list read in flight")
    func failedReadKeepsTheReading() throws {
        let (core, box) = makeCore()
        let loop = core.eventLoop
        defer { loop.stop() }
        core.installFloatRules(
            FloatRules(["test.kiwi.\(quick)"], guess: FloatGuess())
        )
        loop.reconcileOffMain(pid: quick, app: ref(quick))
        box.fails = true
        loop.recheckFloat(
            AXUIElementCreateApplication(quick),
            id: window(quick),
            pid: quick,
            app: ref(quick)
        )
        #expect(loop.detectedFloating[window(quick)] == .tiles)
        box.fails = false
        try box.land(quick)
        #expect(loop.detectedFloating[window(quick)] == .floats(.rule))
    }

    @Test("rules installed unchanged outdate no reading")
    func sameRulesKeepTheReading() throws {
        let (core, box) = makeCore()
        let loop = core.eventLoop
        defer { loop.stop() }
        let rules = FloatRules(["test.kiwi.\(quick)"], guess: FloatGuess())
        core.installFloatRules(rules)
        loop.reconcileOffMain(pid: quick, app: ref(quick))
        core.installFloatRules(rules)
        try box.land(quick)
        #expect(loop.detectedFloating[window(quick)] == .floats(.rule))
    }
}
