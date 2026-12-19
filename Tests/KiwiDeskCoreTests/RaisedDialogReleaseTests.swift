import AppKit
import ApplicationServices
import Foundation
import Testing

@testable import KiwiDeskCore

/// A panel on a raised layer drawn as a buttonless `AXSystemDialog`
/// stays ignored when its app gains a Dock icon (#4082), and one
/// that was adopted is let go by the second reading its first
/// ignored reading owes, with no event of the app's own.
@Suite("Raised dialog ignore and release (#4082)")
@MainActor
struct RaisedDialogReleaseTests {
    private let pid: pid_t = 940_821
    private let bar = WindowID(4082)
    private var ref: AppRef {
        AppRef(bundleID: "test.kiwi.bar", name: "Bar")
    }
    private var element: AXUIElement {
        AXUIElementCreateApplication(pid)
    }

    private final class FakeObserver: AppObserving {
        var onNotification: @MainActor (String, AXUIElement) -> Void = {
            _,
            _ in
        }
        var needsRegistrationRepair = false
        func observe(window: AXUIElement) {}
        func repairRegistration() {}
        func invalidate() {}
    }

    @MainActor
    private final class Box {
        var layer = 26
        var rechecks = 0
        var destroyed: [WindowID] = []
    }

    private func makeLoop(
        policy: NSApplication.ActivationPolicy,
        tracked: Bool
    ) -> (EventLoop, Box) {
        let loop = EventLoop()
        let box = Box()
        loop.onLog = { _ in }
        loop.writeEnhancedUI = { _, _ in }
        loop.writeManualAX = { _, _ in }
        loop.readEnhancedUI = { _ in true }
        loop.readFullscreen = { _ in false }
        loop.onScreenNormalWindowIDs = { [:] }
        loop.activationPolicy = { _ in policy }
        loop.appIsHidden = { _ in false }
        loop.shadows.traits = { _, _ in nil }
        loop.onRemovalDistrust = { box.rechecks += 1 }
        loop.onEvent = {
            if case .windowDestroyed(let id, _) = $0 {
                box.destroyed.append(id)
            }
        }
        loop.observers[pid] = FakeObserver()
        if tracked { loop.elements[pid] = [bar: element] }
        return (loop, box)
    }

    /// One reconcile over a list read that found the bar.
    private func read(_ loop: EventLoop, _ box: Box) {
        let listed = ListedWindow(
            id: bar,
            minimized: false,
            role: kAXWindowRole,
            subrole: kAXSystemDialogSubrole,
            tracked: nil
        )
        loop.reconcile(
            pid: pid,
            app: ref,
            coalesceTabs: false,
            prefetched: PrefetchedWindows(
                elements: [element],
                trackedAtRead: Set((loop.elements[pid] ?? [:]).keys),
                windows: [listed],
                layers: [bar: box.layer]
            )
        )
    }

    /// The flip: the same panel, read with a Dock icon and without.
    @Test(
        "the panel is ignored under either activation policy",
        arguments: [false, true]
    )
    func policyFlipChangesNothing(isAccessory: Bool) {
        let (loop, _) = makeLoop(
            policy: isAccessory ? .accessory : .regular,
            tracked: false
        )
        #expect(
            loop.shouldIgnore(
                element,
                id: bar,
                pid: pid,
                app: ref,
                layer: 26,
                isAccessory: isAccessory,
                tracked: false,
                subrole: kAXSystemDialogSubrole,
                titlebarButton: false
            )
        )
        let id = bar
        loop.resolveWindowID = { _ in id }
        loop.offMain.readFacts = { _, layer in
            WindowFacts(
                role: kAXWindowRole,
                subrole: kAXSystemDialogSubrole,
                layer: layer,
                zoomable: { false },
                cancelsInsteadOfClosing: { false }
            ) { "" }
        }
        let (windows, _) = loop.listedWindowReader(
            pid: pid,
            app: ref,
            tracked: []
        ).read([element], layer: { _ in 26 })
        #expect(windows.count == 1)
        #expect(windows.allSatisfy { $0.arrival == nil })
    }

    /// A read asked under one policy is applied under the next, so
    /// "not asked" must not reach the gate as "no button".
    @Test("a listed window says whether its button was asked")
    func unaskedButtonIsNil() {
        let (loop, _) = makeLoop(policy: .regular, tracked: true)
        let id = bar
        loop.resolveWindowID = { _ in id }
        loop.offMain.readFacts = { _, layer in
            WindowFacts(
                role: kAXWindowRole,
                subrole: kAXSystemDialogSubrole,
                layer: layer
            ) { "" }
        }
        func listed(_ policy: NSApplication.ActivationPolicy) -> Bool? {
            loop.activationPolicy = { _ in policy }
            return loop.listedWindowReader(pid: pid, app: ref, tracked: [id])
                .read([element], layer: { _ in 26 }).0.first?.titlebarButton
        }
        #expect(listed(.accessory) == nil)
        #expect(listed(.regular) == false)
    }

    @Test(
        "an adopted panel is let go by the reading its first one owes",
        arguments: [false, true]
    )
    func secondReadingIsOwed(isAccessory: Bool) {
        let (loop, box) = makeLoop(
            policy: isAccessory ? .accessory : .regular,
            tracked: true
        )
        read(loop, box)
        // The one reading of grace, and the recheck that ends it.
        #expect(box.destroyed.isEmpty)
        #expect(box.rechecks == 1)
        #expect(loop.drainPendingRemovalRecheck() == [pid])
        read(loop, box)
        #expect(box.destroyed == [bar])
        #expect(box.rechecks == 1)
    }

    @Test("a clean second reading keeps the window and ends the grace")
    func cleanReadingKeeps() {
        let (loop, box) = makeLoop(policy: .accessory, tracked: true)
        read(loop, box)
        #expect(loop.ignorePending == [bar])
        _ = loop.drainPendingRemovalRecheck()
        box.layer = 0
        read(loop, box)
        #expect(box.destroyed.isEmpty)
        #expect(loop.ignorePending.isEmpty)
        #expect(box.rechecks == 1)
    }
}
