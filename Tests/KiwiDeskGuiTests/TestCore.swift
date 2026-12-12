import AppKit
import Foundation

@testable import KiwiDeskCore

/// A `HotkeyRegistrar` that touches no OS state (#565) — the
/// GUI-target twin of the Core test target's fake, for suites
/// that don't assert on registration calls.
final class NoopHotkeyRegistrar: HotkeyRegistrar {
    private var nextID: UInt32 = 1

    func register(
        keyCode: UInt32,
        modifiers: HotkeyModifiers,
        handler: @escaping @MainActor () -> Void
    ) -> UInt32? {
        defer { nextID += 1 }
        return nextID
    }

    func unregister(id: UInt32) {}
}

/// GUI-target twin of `Tests/KiwiDeskCoreTests/TestCore.swift` —
/// test targets cannot see each other, so each carries one copy.
/// `MachineTouchTests` pins the two copies to the same
/// neutralization set, and pins every `KiwiCore(` call in the
/// test trees to these two files, so a new suite cannot
/// re-inherit a live production default by forgetting one
/// argument (#565: the live `CarbonHotkeyCenter` seized the
/// developer's global ⌃⌥ chords; a nil `configDirectory`
/// resolves to the real `~/.config/KiwiDesk`).
///
/// Defaults a test must never inherit, all neutralized here:
/// - `hotkeyRegistrar` — no-op, not the live Carbon center.
/// - `configDirectory` — throwaway temp dir, not `~/.config`.
/// - `machineDirectory` — the config dir's `.machine` child,
///   not the live `MachineLocation` (#2324).
/// - `reduceMotion` — pinned false, not the host's real
///   `NSWorkspace` Reduce-Motion state.
/// - `windowServer.trackingDisabled` — pinned false, not the
///   host's exported `KIWIDESK_NO_WS_TRACKING` QA lever (#596).
/// - `allScreenBounds` — pinned `[]` (the single-screen
///   verdict), not the host's real screen arrangement (#878).
/// - `applier.clock` — frozen, not the host's `systemUptime`,
///   so the echo grace cannot age out under a starved runner
///   (#1456).
/// - `placements.clock` — frozen likewise, so a placement
///   cannot age out of its echo window (#1161).
@MainActor
func makeTestCore(
    configDirectory: URL? = nil,
    hotkeyRegistrar: HotkeyRegistrar = NoopHotkeyRegistrar()
) -> KiwiCore {
    let directory =
        configDirectory
        ?? testTemporaryDirectory
        .appendingPathComponent(
            "kiwi-test-\(UUID().uuidString)"
        )
    let core = KiwiCore(
        configDirectory: directory,
        machineDirectory: directory.appendingPathComponent(".machine"),
        hotkeyRegistrar: hotkeyRegistrar
    )
    core.tiler.animation.reduceMotion = { false }
    // The host's symbolic hotkeys never shape a sequence's pass-
    // through (#3173).
    core.keys.readSymbolicHotkey = { _ in nil }
    // The pocket's Show pinned Hidden, the old One-window default, so
    // no fixture inherits its resting strip; a suite of it states one
    // (#2978).
    core.tiler.settings.kiwishelf.pocketVisibility = .hidden
    // The plate slide (#1956) and brief pocket (#2680) pinned off,
    // their panels and reads inert; a suite of either states them.
    core.spaceSlide.reduceMotion = { true }
    core.briefPocket.reduceMotion = { true }
    core.spaceSlide.present = { _ in }
    core.spaceSlide.stackOrder = { [:] }
    // The focused ring's arrival hold (#1959) reads the render
    // clock, the host's Reduce Motion and a live timer: frozen and
    // inert here, so ring visibility after a switch never depends
    // on how fast the runner is. An arrival suite steps them.
    core.borders.arrivalClock = { 0 }
    core.borders.scheduleArrivalCheck = { _, _ in }
    core.borders.reduceMotion = { true }
    core.windowServer.trackingDisabled = false
    // No live bounds, so floats stay drawn (#2840); restack at once (#2659).
    core.windowServer.readWindowBounds = { _ in nil }
    core.windowServer.atTurnEnd = { $0() }
    // A front-order ring reads its target's level from WindowServer
    // on every sync otherwise (#1868).
    core.borders.windowLevel = { _ in nil }
    core.borders.movePanel = { _, _ in false }
    // Every ring would build a real panel, and every sync read
    // its window's corner radius from WindowServer (#1894); a suite
    // testing the panel builds its own manager.
    core.borders.backendFactory = { InertBorderBackend(orderMode: $0) }
    core.borders.readCornerRadius = { _ in nil }
    // A KiwiVision plate is a real panel per screen (#2103).
    core.vision.plateFactory = { InertVisionPlate() }
    core.vision.reduceMotion = { true }
    // `prepare_restart` reads the developer's real LaunchAgent
    // plist otherwise (#930); a suite that means one injects it.
    core.inPlaceRestart.serviceProgram = { nil }
    // The #1385 measurement reads a real user default otherwise,
    // which `defaults write -g` reaches; a suite opts in itself.
    core.crash.restoreKeys.isOptedIn = { false }
    // The snapshot's login-session stamp reads the host's audit
    // session (#1385); a session suite states its own.
    core.crash.loginSession = { 1 }
    // Same class, third time (#673): `openOrFocus`'s four seams
    // default LIVE, and unlike the two above their touch fires on
    // COMMAND EXECUTION, not on init — so a suite that executes
    // `focus_or_spawn` inherits a real `NSWorkspace` lookup, a real
    // `activate()` and a real app launch without naming any of
    // them. That already shipped once: a command-path test brought
    // the real Finder forward on every run. Making "no app is
    // running" the default means the safe state is what a suite
    // gets by forgetting; a test wanting the branch states a pid.
    core.openOrFocus.runningAppPID = { _ in nil }
    core.openOrFocus.openApp = { _, _ in false }
    core.openOrFocus.bundleIDNamed = { _ in nil }
    // A Space Bar menu pops modally and would hang the run (#1528).
    core.spaceBars.glyphActions.present = { _, _ in }
    // A hover's dwell would open the peek's panel on a live
    // timer (#1946); a peek suite steps its own.
    core.shelves.peek.schedule = { _, _ in }
    // The hold reads the live pointer (#1946): off every screen.
    core.shelves.peek.pointerOnScreen = { CGPoint(x: -1e6, y: -1e6) }
    // The cool-down is age-bounded (#1456): its clock frozen, as
    // the applier's is; a peek suite moves its own.
    core.shelves.peek.now = { 0 }
    // A bar menu's Quit row terminates a real app (#1518).
    core.shelves.contextMenus.terminateApp = { _ in }
    // The layout picker's pointer (#762, #2229): live, it would
    // pick the Space under the developer's mouse.
    core.shelves.contextMenus.pointer = { .zero }
    // New Window and Jump's full-screen raise activate an app (#2939),
    // and both window actions press another app's AX element (#1518).
    core.openOrFocus.activate = { _ in }
    core.openOrFocus.raiseFullScreen = { _, _, _ in false }
    // Open or Focus's first press asks the app's AX-focused
    // window when nothing is stamped yet (#1840).
    core.eventLoop.shadows.focusedWindow = { _ in nil }
    core.windowActions.newWindow = { _, _ in }
    core.windowActions.close = { _, _ in }
    core.windowActions.minimize = { _, _ in }
    // The event taps (#1656, #2601, #2447) are session-wide when live;
    // a suite that means one injects its own.
    core.mouse.scroll.makeTap = { _, _ in nil }
    core.mouse.scroll.host = .unset
    core.mouse.pointer.makeTap = { _, _, _ in nil }
    core.keys.makeKeyboardTap = { _, _, _ in nil }
    // The touch reader reads the host's trackpad (#1873).
    core.mouse.trackpad.makeReader = { _, _ in nil }
    core.mouse.trackpad.readSystemGestures = { .unread }
    // A key sequence's unbound-key beep (#1871) is the host's speaker.
    core.keys.beep = {}
    // The pointer rest's mouse-moved monitor (#1869).
    core.mouse.rest.makeMonitor = { _ in nil }
    // The hiding shelves' pointer monitor (#761) hears the
    // developer's real pointer; a suite moves it by hand.
    core.shelves.reveal.makeMonitor = { _ in nil }
    core.shelves.reveal.location = { CGPoint(x: -10_000, y: -10_000) }
    core.shelves.reveal.macEdges = { .none }
    // Same class, fourth time (#878): the per-retile neighbor
    // scan defaults to the real screen list, so on a
    // multi-screen dev Mac an engine fixture would inherit the
    // host's arrangement and wall a scrolling edge that a
    // single-screen CI runner leaves open — the #523 leak, one
    // hook over, and the focus keys' screen hop (#2493). Pin the
    // single-screen verdict; an adjacency suite injects its own.
    core.tiler.allScreenBounds = { [] }
    core.tiler.displayFrames = { [] }
    // The WindowServer z-order and screen frames the
    // presentation verdict reads (#1787): live, they hand every
    // fixture the host desk.
    core.frontStack = { [] }
    // Jump to window's minimize-record check (#1875) reads every
    // window id on the host otherwise.
    core.jump.knownWindows = { nil }
    // A minimized swap's second half (#2884) runs at once.
    core.jump.afterArrival = { $0() }
    core.tiler.allScreenFrames = { [] }
    core.tiler.applier.separateSpaces = { false }
    // Same class, fifth time (#933): the own-key-window seam
    // reads `NSApplication.shared` live; a runner holding a key
    // window would suppress the focused ring in every suite.
    core.eventLoop.ownKeyWindow = { nil }
    // A runner whose screen is locked keeps every close (#2538).
    core.eventLoop.lockedRemovals.isLocked = { false }
    // A refusal pill's VoiceOver announcement (#2480) defaults to a
    // live post; a suite wanting it states its own sink.
    core.borders.announceRefusal = { _ in }
    // Same class, again (#1785): the process-table and
    // LaunchServices reads behind the ownership gate and the
    // sibling focus gate default LIVE, and a fixture pid can be a
    // real process on the host. Pin "runs, no record"; the
    // identity suites inject their own readings.
    core.eventLoop.processIdentity.runs = { _ in true }
    core.eventLoop.processIdentity.isActive = { _ in nil }
    core.eventLoop.processIdentity.appAt = { _ in nil }
    // No real app is listed, launched or activated into a test
    // core (#2289); a suite that wants one states it.
    core.eventLoop.runningApplications = { [] }
    core.eventLoop.registersWorkspaceObservers = false
    armForeignAppTripwires(core)
    armStartTripwire(core)
    pinDesktopReads(core)
    // The Desktop shortcut mark lives in the app's defaults; a
    // fixture offers nothing unless it states a mark.
    core.desktopMemory.readLegacyShortcutOffer = {
        ShortcutOffer(desktop: .max, generation: .max)
    }
    core.desktopMemory.clearLegacyShortcutOffer = {}
    // No live folder watch, no real Trash (#2324 slice 3).
    core.sync.makeWatch = { _, _ in nil }
    core.sync.watchRequired = false
    core.sync.storedFolder = { nil }
    core.sync.trash = { try FileManager.default.removeItem(at: $0) }
    // Same class, eighth time (#1103/#1199): the mouse-button
    // read defaults LIVE, and three gesture decisions consult
    // it — the warp gate, `isResizeGesture` and the drag
    // pipeline — so a developer holding a button while the
    // suite ran decided whichever test was running. Pin
    // "nothing held"; a test that wants the branch states the
    // mask itself.
    core.mouse.pressedButtons = { 0 }
    // KiwiVision's appearance switch defaults LIVE (#2103): a
    // fixture turning the mode on with an appearance asked would
    // flip the developer's own Mac. Pin the inert machine.
    core.vision.appearanceSwitch = .inert()
    // The motion gate's mouse-quiet read defaults LIVE (#804):
    // pin "the mouse is at rest", so every pass is admitted
    // unless a test states otherwise.
    core.tiler.motionGate.quiescence.sinceMouseMoved = { .infinity }
    // Same class, tenth time (#1532): the reveal-strip read
    // defaults LIVE, so a developer parking the pointer at the
    // top edge with the bar auto-hidden would have every focus
    // suite return foreign reports to an own window. Pin "not in
    // the strip"; the return suite states the reading itself.
    core.mouse.pointerInMenuBarStrip = { false }
    core.mouse.menuOpen = { _ in false }
    core.mouse.pointerDisplay = { nil }
    // Same class, process-wide (#1971's flake): every core hears
    // EVERY key-window change in the test process, so another
    // suite's window or post re-synced this one's rings mid-test.
    // Unhook it; `OwnKeyWindowRefreshTests` re-wires explicitly.
    for token in core.borders.ownKeyWindowObservers {
        NotificationCenter.default.removeObserver(token)
    }
    core.borders.ownKeyWindowObservers = []
    // Same class again (#1665): a bar item's hover is re-read from
    // the resting pointer at every shelf relayout, and a fixture's
    // bar sits at the top of the primary screen, where a hand on
    // the menu bar rests. Pin "off every window".
    BarHoverHit.pointerOverride = { _ in BarHoverHit.offWindow }
    // The Hyper remap rewrites the host's live key mapping and
    // its record lives in the real defaults (#1870).
    core.hyperRemapHost = HyperKeyRemap.Host(
        run: { _ in nil },
        readWritten: { nil },
        writeWritten: { _ in }
    )
    // Real panels outlive a test core (#1894): placed, never shown.
    core.shelves.ordersPanels = false
    core.overflowMarks.ordersPanels = false
    core.plateOverlay.ordersPanels = false
    core.pocketPlate.ordersPanel = false
    core.shelves.handles.ordersHandlePanels = false
    // The drawn-menu-bar read (#1386) lists the host's real
    // WindowServer windows; a test's displays are fake.
    core.eventLoop.displayWatch.readDrawnMenuBars = { [] }
    // A screen-count change settles on a timer in production
    // (#1612); a fixture's reports are final, so it decides now.
    core.timings.monitorSettleDelay = nil
    // Same class, ninth time (#1103) — but PRECAUTIONARY, not
    // load-bearing like the eighth: `wireDrag` also makes the
    // drop-target cursor read live and a run reaches it, yet no
    // assertion today depends on the value, so no hostile cursor
    // flips a verdict (guard-prover, 2026-09-06). Kept for the
    // next drag test that forgets its own pin, which the two
    // pinning it per file are the precedent for.
    core.drag.cursorLocation = { .zero }
    // The host's CLOCK, not its state: frozen, so the applier's
    // echo grace cannot age a stamp out under a starved runner
    // (#1456, tests.md ▸ age-bounded ledgers).
    core.tiler.applier.clock = { 0 }
    // A Desktop move's frame write reaches the AX element of a
    // real app (#3048); a suite that crosses answers it itself.
    core.awayFrameWrite = { _, _, _, _, landed in landed(false) }
    // Same clock class (#1161): the placement ledger's echo window
    // is its own seam; a test wanting the expiry moves this clock.
    core.tiler.placements.clock = { 0 }
    // And the focus-report ledgers' (#1852): a stamp read across
    // a starved runner's second aged out of its echo window.
    let frozen = Date()
    core.wallClock = { frozen }
    // The host's menu-bar setting decides which correction a
    // fixture's usable area takes (#1894): pinned to a drawn bar.
    GeometryUtils.menuBarAutoHidesOverride = false
    // The screen list is a WindowServer round trip on every
    // retile (#1894): read once per process.
    ScreenList.override = {
        if let known = testScreens { return known }
        let live = NSScreen.screens
        testScreens = live
        return live
    }
    // So is the main display's id (#1894): read once per process.
    PositionalDisplays.mainIDOverride = {
        if let known = testMainID { return known }
        let live = DisplayID(CGMainDisplayID())
        testMainID = live
        return live
    }
    // AppKit's screen area is a WindowServer round trip (#1868):
    // read once per screen; the #1386 correction stays live.
    GeometryUtils.appKitVisibleFrameOverride = { screen in
        let key = screen.kiwiDisplayID
        if let key, let known = testAppKitFrames[key] { return known }
        let frame = GeometryUtils.liveAppKitVisibleFrame(of: screen)
        if let key { testAppKitFrames[key] = frame }
        return frame
    }
    core.appleShortcuts.tool = "/usr/bin/false"  // no host shortcut, #3526
    return core
}

/// `makeTestCore`'s per-process memo of the screen list.
@MainActor private var testScreens: [NSScreen]?

/// `makeTestCore`'s per-process memo of the main display's id.
@MainActor private var testMainID: DisplayID?

/// `makeTestCore`'s per-process memo of AppKit's screen areas.
@MainActor private var testAppKitFrames: [DisplayID: CGRect] = [:]
