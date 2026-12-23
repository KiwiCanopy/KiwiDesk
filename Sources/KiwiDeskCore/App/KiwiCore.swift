import AppKit
import Foundation

/// The application core: owns state, event loop, tiler, Lua,
/// and the event bus, and wires them together. The GUI layer
/// (AppDelegate) only handles permissions and windows.
@MainActor
public final class KiwiCore {
    public let eventLoop = EventLoop()
    public internal(set) var state = StateCoordinator()
    public let tiler = TilingEngine()
    public let sleepWake = SleepWakeManager()
    public let bus = EventBus()
    public let keys: KeybindingManager
    public let drag = DragCoordinator()
    public let dragOverlay = DragOverlay()
    public let appBars = AppBarManager()
    public let spaceBars = SpaceBarManager()
    public let otherWindowManagers = OtherWindowManagerWatch()  // #1882
    let shelves = ShelfManager()
    let spaceBarDrop = SpaceBarDropCoordinator()  // Space Bar drop, #372
    let modifierGrab = ModifierGrabState()  // #2447
    let dragCrossing = DragCrossingCoordinator()  // make-room, #504
    /// Glyph-vs-image icon decisions: bars, shortcuts panel (#294).
    public let appFont = AppFontResolver()
    /// Focus rings (#278) and sticky marks (#414), driven by `retile()`.
    public let borders = BorderManager(watch: WindowServerWatch())
    public let stickyMarks = StickyMarkManager()
    public let overflowMarks = OverflowMarkManager()  // "+n", #2235
    public let vision = VisionManager()  // KiwiVision's plates, #2103
    let spaceSlide = SpaceSlideOverlay()  // #1956, #2524
    let briefPocket = BriefPocketOverlay()  // #2680
    let pocketPlate = PocketPlateOverlay()  // #2678
    let plateOverlay = CellPlateOverlay()  // #3808
    let strandDetector = StrandDetector()
    let sizeBoundProbes = SizeBoundProbeFlight()  // #4139
    var configLoading = false  // init.lua: opens no app #3122, declares #3805
    public let mouse = MouseTracker()
    public let profiles: ProfileManager
    public let crash: CrashRecovery
    public internal(set) var lua: LuaInterpreter?
    public let exec = ExecLauncher()
    public private(set) lazy var appleShortcuts = AppleShortcuts(exec: exec)
    /// Following a sync folder (#2324 slice 3, `+SyncFollow`).
    public let sync = SyncFollower()
    /// What `keys` holds, by the apply that installed it (#2482).
    var installedKeybindings: InstalledKeybindings?
    var bundledLooksMemo = BundledLooksMemo()  // #2993
    /// The global window-rule bases (`GlobalRuleBase`).
    var globalRuleBase = GlobalRuleBase()
    /// Holds AX reconciles while `loadConfig` tries candidate rule
    /// states; one pass runs once the final profile wins.
    var defersWindowRuleReconcile = false
    /// Boot's half of the same suppression (#836): raised in
    /// `start()`, lowered where the startup sweep is armed or on
    /// any exit from it; argued at `mayReconcileWindowRulesNow`.
    var defersWindowRuleReconcileToSweep = false
    /// A bound Desktop switch's apply; its sweep follows (#2347).
    var defersRuleSweepToSwitchPass = false
    /// Boot and the startup sweep surface N windows in one burst
    /// (#672): while raised, `handle` skips its structural retile
    /// and the raiser runs one after lowering it.
    var defersEventRetiles = false
    /// A re-sync folded into one pass (`+ResyncFold`).
    var resyncFold: ResyncFold?
    /// A z-order restore is waiting for the current animations
    /// to settle (`runPendingZOrderRestore`).
    var pendingZOrderRestore = false
    /// The float raise owed behind the tiled plane (#2284).
    let floatRaiseDebt = FloatRaiseDebt()
    let raiseHandBack = RaiseHandBack()
    lazy var clipboard: ClipboardRecorder = makeClipboard()  // #4167
    /// A command reordered windows but its paired retile is the
    /// dispatcher's trailing `retile(pass: .apply)` (#153), so
    /// `layoutCommand` arms the z-order restore after it. Set via
    /// `requestZOrderRestoreAfterDispatch`; reset each dispatch.
    var deferredCommandZOrderRestore = false

    /// What the layout sub-API's one trailing `retile` may
    /// promise about this dispatch's sizing (#593). Raised by
    /// the ratio writers where they WRITE — never from a list of
    /// command names, which once missed an `_override` twin —
    /// reset at dispatch ENTRY, since a failed command returns
    /// before the retile, and consumed by `layoutCommand`'s
    /// trailing retile alone; a second reader would observe a
    /// raise left by a dispatch whose retile never ran.
    var commandSizing: BatchSizing = .mayInstantSize

    /// A scrolling focus raise waiting for the pan to settle
    /// (#143); one slot, so only the last target raises.
    var pendingFocusRaise: WindowID?
    /// A `focus` press's raise in flight (#1812).
    var raiseFlight: RaiseFlight?
    /// When KiwiDesk's own AX raise of each window was issued
    /// (#152): a report for a window raised within
    /// `selfRaiseEchoWindow` is our echo, not a user action, and
    /// the #465 sibling distrust ranks by it. Minted ONLY through
    /// `stampSelfRaise`, which prunes by age; NEVER consumed by
    /// an echo (#887, like `zOrderRaiseEchoes`); cleared on
    /// destroy and rekeyed. The classification is
    /// `handleWindowFocused`'s.
    var selfRaiseStamps: [WindowID: Date] = [:]

    /// Last left press, AX coords: the click discriminator for
    /// the cross-display sibling distrust (#496,
    /// `recentClickInside`) and the raise-echo revert's escape
    /// (#687, `recentClickReached`). `reached` is the managed
    /// window the press hit, resolved AT PRESS TIME
    /// (`clickReachedWindow` has the argument). Written only by
    /// `stampLeftClick`, which both press arms take
    /// (`ClickProvenanceWiringTests`, `OwnPressProvenanceSeamTests`).
    var lastLeftClick: (at: Date, point: CGPoint, reached: WindowID?)?
    /// The app a press activated (#3905, `PressedActivation`).
    var pressedActivation = PressedActivation()
    var keyStampGate = KeyStampGate()  // the tap's stamp window

    /// The WindowServer's front-to-back stacking, resolving
    /// which window a left press reached (#687) — overlapping
    /// pile frames make containment alone ambiguous. nil until
    /// `start()` wires it (`ClickProvenanceWiringTests`), so
    /// unit tests never read the host's real windows (the
    /// `frontmostPIDProvider` pattern); nil resolves no provenance.
    var stackingOrderProvider: (@MainActor () -> [WindowID])?

    /// Windows raised purely for z-order (#418 floats, #425 pile restores),
    /// stamped per raise sequence. Their focus echoes carry no self-raise
    /// provenance (#152), so a fresh stamped report that is not the intended
    /// focus is reverted unless it carries click provenance (#687 — the
    /// design-decisions entry owns the ruling). Age-pruned, cleaned on
    /// destroy/rekey, and NEVER consumed by an echo: lazy apps re-report, and
    /// the unstamped duplicate was honored as deliberate focus (#689).
    var zOrderRaiseEchoes: [WindowID: Date] = [:]

    /// The wall clock `Date`-stamped ledgers read; tests freeze it (#1852).
    var wallClock: () -> Date = Date.init

    /// Bumped per z-order raise sequence so a stale sequence's
    /// focus handoff cannot steal focus back; a counter OBJECT
    /// because the drain re-reads it off the main actor between
    /// raises — `ZOrderGeneration` carries the argument.
    let zOrderRaiseGeneration = ZOrderGeneration()
    /// The raise sequence's machine touches; `makeTestCore` pins them.
    var zOrderMachine = ZOrderMachine()

    /// Resolves the OS foreground app's pid for the focused-command
    /// preflight (#292). nil disables the guard (the unit-test
    /// default); `start()` wires the real reader, and a wired nil
    /// RETURN fails the command closed.
    var frontmostPIDProvider: (@MainActor () -> pid_t?)?

    /// Trusted OS-frontmost focused window id (#1130); nil until
    /// `start()` wires the #442 chain, so tests never read focus.
    var trustedFrontmostProvider: (@MainActor () -> WindowID?)?

    /// The wake heal arm's timestamp (#1130) —
    /// `KiwiCore+WakeFocus.swift` is the one machine mutating it.
    var wakeFocusHealArmedAt: Date?

    /// The desktop's share of the focus (#446): its seam, nil in unit
    /// tests, and the echo the hand-over owes (#3861).
    let desktopYield = DesktopYield()

    /// Open or Focus's machine touches (#673), argued as a bundle in
    /// `KiwiCore+LaunchRestore.swift`; live by default.
    var openOrFocus = OpenOrFocusSeams()
    /// The AX presses behind `new_window` / `close_window` (#1518).
    var windowActions = WindowActionSeams()

    /// The ignored-panel distrust (#21/#244/#951) — the state's
    /// own docs, and the one state machine mutating it, live in
    /// `KiwiCore+IgnoredPanel.swift`.
    var ignoredPanel = IgnoredPanelDistrust()

    /// When each sticky window was last put IN FLIGHT — a carry
    /// or our own switch (#1145/#1213); `KiwiCore+StickyReach` owns it.
    var stickyReachInFlightAt: [WindowID: Date] = [:]
    /// #958 steal debt; `KiwiCore+AccessibilityReturn.swift`.
    var accessibilityReturn: AccessibilityReturnDebt?
    /// #2002 delayed-close debt; `KiwiCore+DelayedCloseReturn`.
    var delayedCloseDebt: DelayedCloseDebt?
    /// #2626 held restore writes' source; `KiwiCore+RestoreHold`.
    var restoreDebt: RestoreDebt?
    /// #1532/#2224 reveal state; `KiwiCore+MenuBarRevealReturn`.
    var menuBarReveal = MenuBarRevealState()

    /// Z-order restores not yet re-asserted (#186): their echoes
    /// lack provenance (#152), so the warp holds while one is in
    /// flight. A count; WARP-scoped (#689) — `warpMouseToFocused`
    /// and `runPendingMouseWarp` alone read it.
    var zOrderRestoresInFlight = 0

    /// The warp a draining restore held (#689), fired when the last
    /// drain ends, staleness-checked as `runPendingFocusRaise` is.
    var pendingMouseWarp: WindowID?

    /// The warp's machine tail (#186); nil until `start()` wires it.
    var pointerWarp: (@MainActor (CGRect) -> Void)?
    /// One-shot settle tasks, keyed so `stop()` cancels all (#49).
    let deferred = DeferredTasks()
    /// The in-flight boot's phase, spans and timestamps (#801).
    let boot = BootRun()
    /// The tunable waits; tests assign milliseconds.
    var timings = CoreTimings()
    /// The Hyper key's `hidutil` host (#1870); tests pin it inert.
    var hyperRemapHost = HyperKeyRemap.Host.live
    /// The key code typing a letter here (#3599); tests pin US.
    var keyCodeTyping: (String) -> UInt32? = LayoutKeyGlyph.keyCode

    /// The intent ledgers; each type's doc argues it (#482…#2478).
    let moveLatch = MoveIntentLatch()
    let followFocus = FollowFocusIntent()
    let pendingSpace = PendingSpaceAssignment()
    /// A crossing's frame write (#3048); tests answer it by hand.
    var awayFrameWrite: AwayFrameWrite?
    let launchFollow = LaunchFollowIntent()
    let arrivals = ArrivalProvenanceDoor()
    let jump = JumpState()
    let layoutHistory = LayoutHistoryLedger()  // #3515
    let plateFit = PlateFitLedger()  // #3822
    /// The MAIN display's current native Desktop (#888): the binding
    /// authority and the Space memory's key (#1147), never a number.
    var lastDesktop: DesktopKey?
    let desktopMemory = DesktopMemory()
    let lookWallpaperSeams = LookWallpaperSeams()  // #3478
    let desktopCue = DesktopCueLedger()
    let cueHooks = CueHooks()
    /// The last native Desktop switch; focus during it changes no space.
    var lastDesktopSwitch: Date = .distantPast
    /// The WindowServer window reads, all pinned by `makeTestCore`: the
    /// raise gate's on-screen flag and shown host (#1345/#1410), and
    /// the front-to-back windows, one door by census (#1788).
    var windowIsOnScreen: (WindowID) -> Bool? = FloatDetection.isOnScreen
    lazy var windowIsOnShownDesktop: (WindowID) -> Bool? = { [unowned self] in
        NativeSpaces.isOnShownDesktop($0, reading: desktopMemory.topology)
    }
    var frontStack: @MainActor () -> [FrontWindow] = liveFrontStack
    /// A move verb's departures, claimed at the vanish (#1345).
    var desktopMoveDepartures: [WindowID: Date] = [:]
    /// A `.returned` window's arrival time (#1345).
    var recentReturns: [WindowID: Date] = [:]
    /// The GUI's fronts of its own windows (#1861, `KiwiCore+OwnFront`).
    var ownFronts: [WindowID: Date] = [:]
    /// The mode each space was last DRAWN in (#1177) — the
    /// entry-into-floating gather's one arm, `KiwiCore+FloatGather`.
    var drawnSpaceModes: [SpaceID: LayoutMode] = [:]
    /// Windows a re-file moved between Spaces since the last
    /// pass — a profile switch's partitioning, a forwarding out
    /// of a dropped Space (#1230) — so each carries another
    /// layout's frame; the next pass gathers the floating space
    /// it SITS in, never one it merely passed through (#1177).
    /// Ruled OUT: a move VERB (`fileMembership`), where the user
    /// chose the destination and a window entering a floating
    /// space by a verb takes the float placement (#1708); and a
    /// window re-filed while AWAY (`refileAway`), which keeps its
    /// Desktop frame; and a swap's trade (#2509), never a float.
    var refiledWindows: Set<WindowID> = []
    /// The live space→monitor fingerprint pins: the active profile's,
    /// edited by the GUI Canvas (#36), which reads them via
    /// `loadGuiConfig` and writes via `applyProfileScopedState`.
    var spacePins: [SpaceID: String] = [:]
    /// Screen-naming calls held until a screen is known (#3640).
    var heldScreenCalls: [HeldScreenCall] = []
    /// The empty-display heal's seed per monitor fingerprint (#1175),
    /// re-pinned rather than re-minted; session state, retired by a
    /// declaration (`retireHealedSpaces`) and by the #634 reset.
    var healedSpaces: [String: SpaceID] = [:]
    /// Settings no profile carries (#1741); `appWideLiveChanged`.
    var appWideLedger = AppWideLedger() {
        didSet { appWideLiveChanged(from: oldValue.live) }
    }
    public var onAppWideChange: @MainActor () -> Void = {}
    /// Space history and its setting (#1655, `KiwiCore+SpaceHistory`).
    var spaceHistory = SpaceHistoryState()
    /// The shared look's state (#1752, `KiwiCore+SharedLook`).
    var sharedLookLedger = SharedLookLedger()
    /// Rehome target (#68): adopted from the active profile, GUI-edited,
    /// saved back; nil falls back to the space order's first survivor.
    var fallbackSpace: SpaceID?
    public internal(set) var lineups = LineupStore()  // #3821
    /// The layouts `cycle_mode` walks (#453, `KiwiCore+ModeCycle`).
    var modeCycle = ModeCycleState()
    /// What a focus key does at an edge (#2493, `KiwiCore+FocusWrap`).
    var focusWrap = FocusWrapState()
    /// The announced in-place restart (#930, `KiwiCore+InPlaceRestart`).
    var inPlaceRestart = InPlaceRestartState()
    /// Profile bound per macOS Desktop, keyed by its stamp (#1147).
    public internal(set) var desktopBindings: [DesktopKey: DesktopBinding] =
        [:]

    /// Log line consumer — the sink every Core seam forwards into.
    public var onLog: @MainActor (String) -> Void = CoreLog.write

    var announcedLook: LookBody?  // `look_change`'s last paint, #3924
    var announcedLayouts = AnnouncedLayouts()  // #3989
    /// Problems from the last config load (#68); empty when clean.
    public internal(set) var configIssues: [ConfigIssue] = []
    /// The load-scoped half of `configIssues` (init.lua, gui.json),
    /// kept so a profile mutation refreshes only the profile half.
    var configLoadIssues: [ConfigIssue] = []
    /// The Spaces the last `init.lua` run asked for (#1509) —
    /// `delete_space` names the script as a re-creator from it.
    var initDeclaredSpaces: Set<SpaceID> = []
    /// The splits `init.lua` left stored (#3573, `LuaAreaSplits`).
    var luaAreaSplits = LuaAreaSplits()
    /// Typo-guard hits from the init.lua chunk currently
    /// running (#39). Armed exclusively by
    /// `recordingTypoIssues`; nil gates runtime hits (a typo
    /// inside a keybinding closure) to log-only.
    var typoIssues: [ConfigIssue]?
    /// Fired whenever `configIssues` changes, back to empty too.
    public var onConfigIssuesChange: ConfigIssuesChanged = { _ in }
    /// Fired on every live-profile write from outside Settings.
    public var onLiveProfileWritten: LiveProfileWrite = { _, _ in }
    public var onShortcutsDropped: ShortcutsDropped = { _ in }
    public var onShortcutsAdded: ShortcutsAdded = { _ in }
    /// A screen change owes a New Screen Setup answer (#3648).
    public var onNewScreenSetup: NewScreenSetupAsked = { _, _ in }
    /// A verb saved or deleted a look (#1685): Settings re-reads.
    public var onLookLibraryChanged: @MainActor () -> Void = {}
    /// An outside rule or shortcut write (#1685): a draft adopts it.
    public var onRulesKept: @MainActor () -> Void = {}
    /// A restore or reset replaced the files (#2517, #4186).
    public var onSetupReplaced: @MainActor () -> Void = {}

    /// The UI-bridge verbs' GUI hooks (#330, #678 item 18), argued
    /// as a bundle in `KiwiCore+LuaAPI`, the `openOrFocus` shape.
    public var uiBridge = UIBridgeHooks()
    /// `~/.config/KiwiDesk/` (created on demand).
    public let configDirectory: URL
    public let machineDirectory: URL  // never synced (#2324)
    public let socket: SocketServer

    public init(
        configDirectory: URL? = nil,
        machineDirectory: URL? = nil,
        hotkeyRegistrar: HotkeyRegistrar = CarbonHotkeyCenter()
    ) {
        let (directory, machine) = Self.resolveDirectories(
            configDirectory,
            machineDirectory
        )
        self.configDirectory = directory
        self.machineDirectory = machine
        self.keys = KeybindingManager(registrar: hotkeyRegistrar)
        self.socket = Self.makeSocketServer(in: machine)
        self.profiles = Self.makeProfileManager(directory, machine)
        self.crash = CrashRecovery(directory: machine)
        bootstrapCoreServices()
    }
}
