import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import Testing
import os

@testable import KiwiDeskCore

private typealias F = FloatStrandFixture

/// A window KiwiDesk stops managing while its app runs on is put
/// back on screen if it is parked (#4082); one that closed, hid or
/// went with its app is not written. The element is looked up in
/// the loop's own registration, so a write sent after the release
/// would reach nothing here.
@Suite("A parked window let go comes back (#4082)", .serialized)
@MainActor
struct LetGoWindowTests {
    private let pid: pid_t = 1
    private let ref = AppRef(bundleID: "test.kiwi.letgo", name: "LetGo")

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

    private final class Writes: Sendable {
        let frames = OSAllocatedUnfairLock<[CGRect]>(initialState: [])
        var all: [CGRect] { frames.withLock { $0 } }
    }

    private func makeCore(
        frame: CGRect
    ) throws -> (KiwiCore, Writes) {
        let core = try #require(
            F.makeCore(mode: .floating, frame: frame, floating: true)
        )
        let writes = Writes()
        core.tiler.applier.writer = FrameWriter(
            setFrame: { frame, _ in
                writes.frames.withLock { $0.append(frame) }
            },
            setPosition: { origin, _ in
                writes.frames.withLock {
                    $0.append(CGRect(origin: origin, size: .zero))
                }
            },
            writeEUI: { _, _ in }
        )
        let loop = core.eventLoop
        loop.writeEnhancedUI = { _, _ in }
        loop.writeManualAX = { _, _ in }
        loop.readEnhancedUI = { _ in true }
        loop.activationPolicy = { _ in .accessory }
        loop.appIsHidden = { _ in false }
        loop.onScreenNormalWindowIDs = { [:] }
        loop.observers[pid] = FakeObserver()
        loop.elements[pid] = [
            F.window: AXUIElementCreateApplication(getpid())
        ]
        return (core, writes)
    }

    /// Every queued write has run: the element's app is this
    /// process, whose queue is the main one.
    private func drain() async {
        await withCheckedContinuation { done in
            DispatchQueue.main.async { done.resume() }
        }
    }

    /// Two readings that ignore the window: the second lets it go.
    private func readIgnored(_ core: KiwiCore) {
        let listed = ListedWindow(
            id: F.window,
            minimized: false,
            role: kAXWindowRole,
            subrole: kAXSystemDialogSubrole,
            tracked: nil
        )
        for _ in 0..<2 {
            core.eventLoop.reconcile(
                pid: pid,
                app: ref,
                coalesceTabs: false,
                prefetched: PrefetchedWindows(
                    elements: [AXUIElementCreateApplication(getpid())],
                    trackedAtRead: [F.window],
                    windows: [listed],
                    layers: [F.window: 26]
                )
            )
        }
    }

    @Test(
        "an ignored window returns to its captured frame",
        .enabled(if: NSScreen.main != nil)
    )
    func ignoredReturnsToTheCapture() async throws {
        let (core, writes) = try makeCore(frame: F.parked(lift: 4))
        core.tiler.seedStash(F.window, frame: F.original)
        readIgnored(core)
        await drain()
        #expect(writes.all == [F.original])
        #expect(core.state.windows[F.window] == nil)
    }

    @Test(
        "with no capture it is centred at its own size",
        .enabled(if: NSScreen.main != nil)
    )
    func centredWithoutACapture() async throws {
        let (core, writes) = try makeCore(frame: F.parked())
        readIgnored(core)
        await drain()
        #expect(writes.all == [F.centred])
    }

    @Test(
        "a capture whose screen is gone is no target",
        .enabled(if: NSScreen.main != nil)
    )
    func captureOffEveryScreen() async throws {
        let (core, writes) = try makeCore(frame: F.parked())
        core.tiler.seedStash(
            F.window,
            frame: F.original.offsetBy(dx: 9000, dy: 0)
        )
        readIgnored(core)
        await drain()
        #expect(writes.all == [F.centred])
    }

    /// The park is sent and its echo still owed: state names the
    /// frame the window had on screen.
    @Test(
        "a park whose echo is pending counts as parked",
        .enabled(if: NSScreen.main != nil)
    )
    func pendingParkCounts() async throws {
        let (core, writes) = try makeCore(frame: F.original)
        core.tiler.seedStash(F.window, frame: F.original)
        core.tiler.setFrame(F.window, F.parked(), setSize: true)
        readIgnored(core)
        await drain()
        #expect(writes.all == [F.parked(), F.original])
    }

    /// The mirror: its Space was just shown, the slot is sent and
    /// state still names the corner.
    @Test(
        "a window on its way back goes where it was sent",
        .enabled(if: NSScreen.main != nil)
    )
    func returningWindowKeepsItsTarget() async throws {
        let (core, writes) = try makeCore(frame: F.parked())
        let slot = F.original.offsetBy(dx: 20, dy: 20)
        core.tiler.setFrame(F.window, slot, setSize: true)
        readIgnored(core)
        await drain()
        #expect(writes.all.first == slot)
        #expect(Set(writes.all.map(\.debugDescription)).count == 1)
    }

    @Test(
        "a held write is sent at once, ahead of the release",
        .enabled(if: NSScreen.main != nil)
    )
    func holdDoesNotKeepIt() async throws {
        let (core, writes) = try makeCore(frame: F.parked())
        core.tiler.seedStash(F.window, frame: F.original)
        core.tiler.applier.holdWrites([F.window], for: 60)
        readIgnored(core)
        await drain()
        #expect(writes.all == [F.original])
    }

    @Test(
        "an app added to the ignore rules gets its parked windows back",
        .enabled(if: NSScreen.main != nil)
    )
    func ignoreRuleReturnsThem() async throws {
        let (core, writes) = try makeCore(frame: F.parked())
        core.tiler.seedStash(F.window, frame: F.original)
        core.eventLoop.ignoreRules = IgnoreRules(["test.kiwi.letgo"])
        core.eventLoop.reconcile(pid: pid, app: ref)
        await drain()
        #expect(writes.all == [F.original])
        #expect(core.state.windows[F.window] == nil)
    }

    @Test(
        "a window that is not parked is not moved",
        .enabled(if: NSScreen.main != nil)
    )
    func shownWindowStays() async throws {
        let (core, writes) = try makeCore(frame: F.original)
        readIgnored(core)
        await drain()
        #expect(writes.all.isEmpty)
        #expect(core.state.windows[F.window] == nil)
    }

    @Test(
        "a close, a hide and an exit write nothing",
        .enabled(if: NSScreen.main != nil),
        arguments: ["close", "hide", "exit", "exit met by a read"]
    )
    func departuresWriteNothing(kind: String) async throws {
        let (core, writes) = try makeCore(frame: F.parked())
        core.tiler.seedStash(F.window, frame: F.original)
        let loop = core.eventLoop
        switch kind {
        case "close":
            loop.reconcile(
                pid: pid,
                app: ref,
                coalesceTabs: false,
                prefetched: PrefetchedWindows(
                    elements: [],
                    trackedAtRead: [F.window]
                )
            )
        case "hide":
            loop.appIsHidden = { _ in true }
            loop.reconcile(pid: pid, app: ref)
        case "exit met by a read":
            // Filed, or the read's nil policy is not noted.
            loop.processIdentity.note(
                RunningApp(pid: pid, activationPolicy: .accessory, ref: ref)
            )
            loop.processIdentity.runs = { _ in false }
            loop.reconcile(
                pid: pid,
                app: ref,
                prefetched: PrefetchedWindows(
                    elements: [],
                    trackedAtRead: [F.window],
                    policy: nil
                )
            )
            #expect(loop.observers[pid] == nil)
        default:
            loop.appTerminated(pid: pid)
        }
        await drain()
        #expect(loop.elements[pid]?[F.window] == nil)
        #expect(writes.all.isEmpty)
    }
}
