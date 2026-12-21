import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// #2676: a window changing state — floating and back, maximizing
/// and back — moves under `on_state_change`,
/// apart from the toggles its neighbours follow. A counted
/// `animation.apply` is the animated path; the instant `setFrame`
/// path is uncounted (the #11 suites' probe).
@Suite("State change animation (#2676)", .serialized)
@MainActor
struct StateChangeAnimationTests {
    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-state-change-\(UUID().uuidString)"
                )
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1600, height: 1000)
        }
        return core
    }

    private func addWindow(_ core: KiwiCore, _ raw: UInt32) {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(raw),
                    pid: 900_001,
                    appName: "App\(raw)",
                    // A window with no size reads as already parked.
                    frame: CGRect(x: 100, y: 100, width: 600, height: 400)
                )
            )
        )
    }

    /// Counts animated applies per window from here on.
    private func countApplies(
        _ core: KiwiCore
    ) -> () -> [WindowID: Int] {
        core.tiler.animation.isEnabled = false
        var applies: [WindowID: Int] = [:]
        core.tiler.animation.apply = { id, _, _ in
            applies[id, default: 0] += 1
        }
        return { applies }
    }

    @Test("decodes absent as on and reads its key")
    func storedShape() throws {
        let absent = try JSONDecoder().decode(
            AnimationSettings.self,
            from: Data("{}".utf8)
        )
        #expect(absent.onStateChange)
        let off = try JSONDecoder().decode(
            AnimationSettings.self,
            from: Data(#"{"on_state_change":false}"#.utf8)
        )
        #expect(!off.onStateChange)
        let encoded =
            try JSONSerialization.jsonObject(
                with: JSONEncoder().encode(AnimationSettings())
            ) as? [String: Any]
        #expect(encoded?["on_state_change"] as? Bool == true)
    }

    @Test("the Lua verb sets it")
    func verbSetsIt() {
        let core = makeCore()
        #expect(
            core.execute(
                "animations.set_on_state_change",
                args: [.bool(false)]
            ).isSuccess
        )
        #expect(!core.tiler.settings.animations.onStateChange)
    }

    @Test("a held pass keeps every state change (#3063)")
    func owedMergeKeepsTheWindow() {
        let older = MotionGate.Owed(
            animated: nil,
            pass: .event,
            sizing: .mayInstantSize,
            stateChange: [WindowID(1)]
        )
        let bare = MotionGate.Owed(
            animated: nil,
            pass: .event,
            sizing: .mayInstantSize
        )
        #expect(older.merged(with: bare).stateChange == [WindowID(1)])
        let newer = MotionGate.Owed(
            animated: nil,
            pass: .event,
            sizing: .mayInstantSize,
            stateChange: [WindowID(2)]
        )
        #expect(
            older.merged(with: newer).stateChange
                == [WindowID(1), WindowID(2)]
        )
    }

    @Test(
        "floating follows on_state_change, not on_relayout",
        .enabled(if: NSScreen.main != nil)
    )
    func floatOnFollowsItsToggle() {
        for on in [true, false] {
            let core = makeCore()
            addWindow(core, 1)
            addWindow(core, 2)
            core.focusWindow(WindowID(1), warp: false)
            core.tiler.settings.animations.onRelayout = !on
            core.tiler.settings.animations.onStateChange = on
            let applies = countApplies(core)
            #expect(core.execute("make_floating").isSuccess)
            let moved = applies()[WindowID(1)] ?? 0
            #expect(on ? moved >= 1 : moved == 0)
        }
    }

    @Test(
        "tiling back animates the window, not its neighbour",
        .enabled(if: NSScreen.main != nil)
    )
    func floatOffSplitsTheToggles() {
        let core = makeCore()
        core.execute("set_mode", args: [.string("1"), .string("bsp")])
        addWindow(core, 1)
        addWindow(core, 2)
        core.focusWindow(WindowID(1), warp: false)
        #expect(core.execute("make_floating").isSuccess)
        core.tiler.settings.animations.onRelayout = false
        core.tiler.settings.animations.onStateChange = true
        let applies = countApplies(core)
        #expect(core.execute("make_tiled").isSuccess)
        #expect((applies()[WindowID(1)] ?? 0) >= 1)
        #expect((applies()[WindowID(2)] ?? 0) == 0)
    }

    @Test(
        "maximizing follows on_state_change",
        .enabled(if: NSScreen.main != nil)
    )
    func maximizeFollowsItsToggle() {
        for on in [true, false] {
            let core = makeCore()
            core.execute(
                "set_mode",
                args: [.string("1"), .string("bsp")]
            )
            addWindow(core, 1)
            addWindow(core, 2)
            core.focusWindow(WindowID(1), warp: false)
            core.tiler.settings.animations.onWindowResize = !on
            core.tiler.settings.animations.onStateChange = on
            let applies = countApplies(core)
            #expect(core.execute("toggle_maximized").isSuccess)
            let moved = applies()[WindowID(1)] ?? 0
            #expect(on ? moved >= 1 : moved == 0)
        }
    }

    @Test(
        "a detected float keeps on_relayout",
        .enabled(if: NSScreen.main != nil)
    )
    func detectedFloatKeepsRelayout() {
        let core = makeCore()
        addWindow(core, 1)
        addWindow(core, 2)
        core.tiler.settings.animations.onStateChange = false
        core.tiler.settings.animations.onRelayout = true
        let applies = countApplies(core)
        core.state.apply(
            .windowFloatChanged(WindowID(1), isFloating: true)
        )
        core.placeFloating(WindowID(1))
        #expect((applies()[WindowID(1)] ?? 0) >= 1)
    }

    @Test(
        "a focus that ends a maximize follows on_state_change",
        .enabled(if: NSScreen.main != nil)
    )
    func focusEndedMaximizeFollowsItsToggle() {
        let core = makeCore()
        core.execute("set_mode", args: [.string("1"), .string("bsp")])
        addWindow(core, 1)
        addWindow(core, 2)
        core.focusWindow(WindowID(1), warp: false)
        #expect(core.execute("toggle_maximized").isSuccess)
        core.tiler.settings.animations.onStateChange = false
        core.tiler.settings.animations.onRelayout = true
        core.tiler.settings.animations.onWindowResize = true
        let applies = countApplies(core)
        core.focusWindow(WindowID(2), warp: false)
        #expect((applies()[WindowID(1)] ?? 0) == 0)
        // The control: with the toggle on, the same end animates.
        core.focusWindow(WindowID(1), warp: false)
        #expect(core.execute("toggle_maximized").isSuccess)
        core.tiler.settings.animations.onStateChange = true
        let more = countApplies(core)
        core.focusWindow(WindowID(2), warp: false)
        #expect((more()[WindowID(1)] ?? 0) >= 1)
    }

    @Test("a newcomer's pass promises no state-change spring")
    func newcomerKeepsTheInvariant() {
        let core = makeCore()
        addWindow(core, 1)
        addWindow(core, 2)
        core.tiler.retile(
            state: core.state,
            newlyCreatedWindow: WindowID(2),
            stateChange: [WindowID(1)]
        )
        #expect(!core.tiler.stateChangeSprings)
        core.tiler.retile(state: core.state, stateChange: [WindowID(1)])
        #expect(core.tiler.stateChangeSprings)
    }

    /// A follow's re-point names two windows (#3063): each follows
    /// `on_state_change`, an unnamed one the pass's toggle.
    @Test(
        "every window a pass names follows on_state_change",
        .enabled(if: NSScreen.main != nil)
    )
    func everyNamedWindowFollows() {
        let core = makeCore()
        for raw: UInt32 in 1...3 { addWindow(core, raw) }
        core.tiler.settings.animations.onStateChange = true
        let applies = countApplies(core)
        core.tiler.retile(
            state: core.state,
            animated: false,
            stateChange: [WindowID(1), WindowID(2)]
        )
        #expect((applies()[WindowID(1)] ?? 0) >= 1)
        #expect((applies()[WindowID(2)] ?? 0) >= 1)
        #expect((applies()[WindowID(3)] ?? 0) == 0)
    }

    /// The newcomer is never the state change: it follows the
    /// pass's toggle, never `on_state_change`.
    @Test(
        "a newcomer named as the state change follows the pass",
        .enabled(if: NSScreen.main != nil)
    )
    func newcomerIsNoStateChange() {
        let core = makeCore()
        addWindow(core, 1)
        core.tiler.settings.animations.onStateChange = false
        let applies = countApplies(core)
        core.tiler.retile(
            state: core.state,
            animated: true,
            newlyCreatedWindow: WindowID(1),
            stateChange: [WindowID(1)]
        )
        #expect((applies()[WindowID(1)] ?? 0) >= 1)
    }

    @Test(
        "a held pass replays its state change",
        .enabled(if: NSScreen.main != nil)
    )
    func heldPassKeepsTheWindow() {
        let core = makeCore()
        core.execute("set_mode", args: [.string("1"), .string("bsp")])
        addWindow(core, 1)
        addWindow(core, 2)
        core.focusWindow(WindowID(1), warp: false)
        #expect(core.execute("make_floating").isSuccess)
        core.state.setFloating(WindowID(1), false)
        core.tiler.settings.animations.onRelayout = false
        core.tiler.settings.animations.onStateChange = true
        let applies = countApplies(core)
        core.tiler.motionGate.release(
            MotionGate.Owed(
                animated: nil,
                pass: .event,
                sizing: .mayInstantSize,
                stateChange: [WindowID(1)]
            )
        )
        #expect((applies()[WindowID(1)] ?? 0) >= 1)
        #expect((applies()[WindowID(2)] ?? 0) == 0)
    }

    @Test(
        "a newcomer's spring promises nothing for the state change",
        .enabled(if: NSScreen.main != nil)
    )
    func newcomerSpringIsInstantSized() throws {
        let core = makeCore()
        core.execute("set_mode", args: [.string("1"), .string("bsp")])
        addWindow(core, 1)
        addWindow(core, 2)
        core.tiler.animation.isEnabled = true
        defer { core.tiler.animation.cancelAll(snapToTargets: false) }
        core.tiler.settings.animations.onStateChange = true
        core.tiler.retile(
            state: core.state,
            newlyCreatedWindow: WindowID(2),
            stateChange: [WindowID(1)]
        )
        let spring = try #require(
            core.tiler.animation.removeAnimation(for: WindowID(1))
        )
        #expect(spring.sizing == .mayInstantSize)
    }

    /// The OS focus report path (a click, ⌘-Tab), beside the
    /// commanded focus `focusEndedMaximizeFollowsItsToggle` drives.
    @Test(
        "a focus report that ends a maximize follows its toggle",
        .enabled(if: NSScreen.main != nil)
    )
    func reportEndedMaximizeFollowsItsToggle() {
        for on in [true, false] {
            let core = makeCore()
            core.execute(
                "set_mode",
                args: [.string("1"), .string("bsp")]
            )
            addWindow(core, 1)
            addWindow(core, 2)
            core.focusWindow(WindowID(1), warp: false)
            #expect(core.execute("toggle_maximized").isSuccess)
            core.tiler.settings.animations.onStateChange = on
            core.tiler.settings.animations.onRelayout = !on
            core.tiler.settings.animations.onWindowResize = !on
            let applies = countApplies(core)
            core.handle(.windowFocused(WindowID(2)))
            let moved = applies()[WindowID(1)] ?? 0
            #expect(on ? moved >= 1 : moved == 0)
        }
    }
}
