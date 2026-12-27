import AppKit

/// Pointer input: left-button presses for gesture
/// classification and display focus (#446, #953), and — through
/// `scroll`, `pointer` and `rest` — the scroll-gesture tap, the
/// pointer tap and the pointer rest, whose lifetimes follow this
/// tracker's `start`/`stop` (#1656, #1519, #2447, #1869).
@MainActor
public final class MouseTracker {
    public struct Press {
        /// Monitor origin of press (global vs local, #953).
        public enum Origin: Sendable {
            case otherApp
            /// Single own window that tiles (#953, #678 item 18).
            case ownWindow
        }

        public let location: CGPoint
        public let downAt: Date
        public let origin: Origin
        /// AppKit's click count for the down: 2 on the second
        /// click of a double-click. A double-click on a window
        /// edge is macOS's expand-to-the-edge, not a drag (#1358).
        public let clickCount: Int
        public var upAt: Date?
    }

    public private(set) var press: Press?
    /// Scroll gestures (#1656, #1519).
    public let scroll = ScrollGestures()
    /// The one pointer tap's consumers: the modifier grab (#2447).
    public let pointer = PointerConsumers()
    /// Trackpad gesture slots through the touch reader (#1873).
    public let trackpad = TouchGestures()
    /// The gesture bindings every front above reads (#3199).
    public let gestures = GestureInputs()
    /// The pointer coming to rest, hover focus's trigger (#1869).
    public let rest = PointerRest()

    /// Which mouse buttons are down, as a mask — the one home
    /// in Core for `NSEvent.pressedMouseButtons` (#1103/#1199).
    /// Live in production; `makeTestCore` pins "nothing held"
    /// on the core's OWN tracker, so a suite's verdict never
    /// follows the developer's hand. That pin reaches no tracker
    /// a suite builds itself — a bare `MouseTracker()` asking
    /// these reads states the mask first.
    var pressedButtons: @MainActor () -> Int = {
        NSEvent.pressedMouseButtons
    }

    /// The left button alone — drags and mouse resizes are
    /// left-button gestures. A modifier grab in flight reads as
    /// held, whether its press was swallowed or it took none
    /// (#2447).
    var leftButtonHeld: Bool {
        pressedButtons() & 1 == 1 || pointer.grabInFlight != nil
    }

    /// Any button — a warp must not yank the pointer out of a
    /// gesture, whichever button started it.
    var anyButtonHeld: Bool {
        pressedButtons() != 0 || pointer.grabInFlight != nil
    }

    /// The screen the pointer is on, nil where no screen holds it
    /// — the screen handoff's gate (#2548). Live in production,
    /// pinned nil by `makeTestCore` the way `pressedButtons` is.
    var pointerDisplay: @MainActor () -> DisplayID? = {
        CGEvent(source: nil).flatMap {
            GeometryUtils.display(at: $0.location)
        }
    }

    /// Whether `pid` has one of its menus open — a pop-up-level
    /// window of its own on a screen. An open menu keeps the bar a
    /// reveal shows up while the pointer sits in it, below the
    /// strip (#2224). Live in production, pinned false by
    /// `makeTestCore` the way `pointerInMenuBarStrip` is.
    var menuOpen: @MainActor (pid_t) -> Bool = { pid in
        let level = Int(CGWindowLevelForKey(.popUpMenuWindow))
        let screens = ScreenList.all.map(\.frame)
        let list =
            WindowListRead.copy("menuOpen", [.optionOnScreenOnly])
            ?? []
        return list.contains { info in
            guard info[kCGWindowOwnerPID as String] as? pid_t == pid,
                info[kCGWindowLayer as String] as? Int == level,
                let bounds = info[kCGWindowBounds as String]
                    as? [String: CGFloat],
                let x = bounds["X"], let width = bounds["Width"]
            else { return false }
            // Off-screen stand-ins (a status bar's parked panels)
            // share the level; a menu lies on a screen.
            return screens.contains {
                x < $0.maxX && x + width > $0.minX
            }
        }
    }

    /// Whether the pointer sits in the strip an auto-hidden menu
    /// bar reveals from (#1532); false outright while the bar
    /// does not auto-hide, and below macOS 27, where the reveal
    /// activates nothing (the #329 row) and the return would be
    /// all cost. Live in production, pinned false by
    /// `makeTestCore` the way `pressedButtons` is.
    var pointerInMenuBarStrip: @MainActor () -> Bool = {
        guard #available(macOS 27, *),
            GeometryUtils.menuBarAutoHides
        else { return false }
        return GeometryUtils.pointerInMenuBarStrip(
            NSEvent.mouseLocation,
            screens: ScreenList.all.map {
                GeometryUtils.MenuBarScreen(
                    frame: $0.frame,
                    band: GeometryUtils.menuBarBand(
                        safeTop: $0.safeAreaInsets.top,
                        reservedTop: $0.frame.maxY
                            - $0.visibleFrame.maxY,
                        barHeight: NSApplication.shared.mainMenu?
                            .menuBarHeight ?? 0
                    )
                )
            }
        )
    }

    private var monitors: [Any] = []

    /// Fired once per left press, in Cocoa screen space, with the
    /// press's origin (#446, #1281). A consumer that must stand
    /// down for an own-window press gates on the origin — the
    /// display follow (#446) — and the click-provenance stamp
    /// hears both. Delivered through `deliverPress`, INLINE from
    /// the local arm: provenance is a press-time fact (#687), and
    /// an enqueued job's order against our own window's AX report
    /// is not guaranteed.
    public var onLeftMouseDown: ((CGPoint, Press.Origin) -> Void)?

    public init() {}

    public func start() {
        scroll.start()
        pointer.start()
        trackpad.start()
        rest.start()
        guard monitors.isEmpty else { return }
        let down = NSEvent.addGlobalMonitorForEvents(
            matching: .leftMouseDown
        ) { [weak self] event in
            let location = event.locationInWindow
            let clicks = event.clickCount
            Task { @MainActor in
                self?.deliverPress(at: location, from: .otherApp)
                self?.recordDown(
                    at: location,
                    from: .otherApp,
                    clickCount: clicks
                )
            }
        }
        let up = NSEvent.addGlobalMonitorForEvents(
            matching: .leftMouseUp
        ) { [weak self] _ in
            Task { @MainActor in
                self?.recordUp(from: .otherApp)
            }
        }
        // Local monitor arm for own tiled window presses (#953).
        // The AppKit read happens inline (the event must be handed
        // back synchronously) but the STORE is enqueued exactly
        // like the global arms' — one scheduling discipline orders
        // all four writes, so a queued `up` can never stamp a
        // press recorded after it.
        let localDown = NSEvent.addLocalMonitorForEvents(
            matching: .leftMouseDown
        ) { [weak self] event in
            let location = MainActor.assumeIsolated {
                Self.tilingWindowPress(of: event)
            }
            let clicks = event.clickCount
            if let location {
                MainActor.assumeIsolated {
                    self?.deliverPress(at: location, from: .ownWindow)
                }
                Task { @MainActor in
                    self?.recordDown(
                        at: location,
                        from: .ownWindow,
                        clickCount: clicks
                    )
                }
            }
            return event
        }
        let localUp = NSEvent.addLocalMonitorForEvents(
            matching: .leftMouseUp
        ) { [weak self] event in
            Task { @MainActor in
                self?.recordUp(from: .ownWindow)
            }
            return event
        }
        monitors = [down, up, localDown, localUp]
            .compactMap { $0 }
    }

    private static func tilingWindowPress(
        of event: NSEvent
    ) -> CGPoint? {
        ownPressLocation(
            identifier: event.window?.identifier?.rawValue,
            locationInWindow: event.locationInWindow,
            windowFrame: event.window?.frame
        )
    }

    /// Resolves press location for an own window — per WINDOW,
    /// never per process (#678 item 18): only the one window
    /// carrying `OwnWindowTiling.identifier` takes a layout slot,
    /// and every other own window (bars, tour, panels) would
    /// otherwise overwrite the single press slot with a click the
    /// user aimed at chrome.
    static func ownPressLocation(
        identifier: String?,
        locationInWindow: CGPoint,
        windowFrame: CGRect?
    ) -> CGPoint? {
        guard identifier == OwnWindowTiling.identifier,
            let windowFrame
        else { return nil }
        return CGPoint(
            x: windowFrame.origin.x + locationInWindow.x,
            y: windowFrame.origin.y + locationInWindow.y
        )
    }

    public func stop() {
        for monitor in monitors {
            NSEvent.removeMonitor(monitor)
        }
        monitors = []
        press = nil
        scroll.stop()
        pointer.stop()
        trackpad.stop()
        rest.stop()
    }

    /// The one fan-out (#1281): both arms deliver through it,
    /// the local one inline. Separate from the STORE below, whose
    /// enqueueing orders the four press writes (#953).
    func deliverPress(
        at location: CGPoint,
        from origin: Press.Origin
    ) {
        onLeftMouseDown?(location, origin)
    }

    /// Records mouse down in AX space (#446, #953).
    func recordDown(
        at location: CGPoint,
        from origin: Press.Origin,
        clickCount: Int
    ) {
        press = Press(
            location: GeometryUtils.axPoint(location),
            downAt: Date(),
            origin: origin,
            clickCount: clickCount
        )
    }

    /// Closes the OPEN press, if this arm opened it (#953).
    /// Openness is not implied by provenance: `press` outlives its
    /// gesture (only `stop()` clears it), so re-stamping a CLOSED
    /// press would push its stale location back inside
    /// `isResizeGesture`'s freshness window — a Space Bar click is
    /// itself a retile, which is the resize the pipeline would
    /// then believe in. Dropping an unmatched release is the safe
    /// direction.
    func recordUp(from origin: Press.Origin) {
        guard press?.origin == origin, press?.upAt == nil
        else { return }
        press?.upAt = Date()
    }

    /// Test seam: seeds press in AX coordinates directly.
    /// Deliberately NOT `recordDown` — it skips the flip and the
    /// fan-out, and seeds `.otherApp`, which a `recordUp` must
    /// then name to close.
    func seedPress(
        at location: CGPoint,
        clickCount: Int = 1,
        downAt: Date = Date()
    ) {
        press = Press(
            location: location,
            downAt: downAt,
            origin: .otherApp,
            clickCount: clickCount
        )
    }

    /// Test seam: closes the seeded press at `date`. Stamped
    /// AHEAD by a suite that needs "inside the freshness window"
    /// to hold whatever the runner does (tests-timing.md, #1371).
    func seedRelease(at date: Date) {
        press?.upAt = date
    }
}
