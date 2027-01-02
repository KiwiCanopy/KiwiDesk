import CoreGraphics
import Foundation

/// Applies `KiwiEvent`s to the state managers (`WindowManager`,
/// `WorkspaceManager`). Pure and synchronous write path.
public struct StateCoordinator: Sendable {
    public internal(set) var windows = WindowManager()
    public internal(set) var workspaces = WorkspaceManager()

    /// `app_rules` routing new windows of these apps to a fixed space.
    public var appRules: [String: SpaceID] = [:]

    /// `titled_app_rules`: a new window whose title contains a
    /// rule's fragment opens in its Space, ahead of `appRules`
    /// (#3341).
    public var titledAppRules = TitledSpaceRules()

    /// `new_window_placement` per layout mode, from tiler settings.
    public var spawnPlacements: [LayoutMode: SpawnPlacement] = [
        .bsp: BspParams().newWindowPlacement,
        .stack: StackParams().newWindowPlacement,
        .scrolling: ScrollingParams().newWindowPlacement,
        .grid: GridParams().newWindowPlacement,
    ]

    /// Per-space `new_window_placement_override`.
    public var spawnOverride: [SpaceID: SpawnPlacement] = [:]

    /// Track layout params (#128) governing new tiled track allocations.
    public var trackParams = TrackParams()
    /// Likewise Scrolling's (#4619).
    public var scrollingParams = ScrollingParams()
    /// Per-space fill-then-spill track capacity (#437), geometry-derived.
    public var trackCapacities: [SpaceID: Int] = [:]
    /// Physical display of an arriving window (#1010), consumed on create.
    public var arrivalDisplay: DisplayID?
    /// The area of `arrivalDisplay` the arrival sits in (#3517),
    /// mirrored and consumed with it; nil on an unsplit screen.
    public var arrivalPlacement: PlacementID?
    /// The arrival a `pocket_app` press claims (#2612), likewise.
    public var pocketClaimed: PocketArrivalClaim?
    /// A Desktop return's owed focus (#1207), mirrored likewise.
    public var returningFocus: WindowID?
    /// How the arrival may take the focus (#3122, #3152), likewise.
    public var arrivalFocus = ArrivalFocus.foreground
    /// When the arrival was created, mirrored likewise (#3341): the
    /// stamp a titled rule's late match is judged against.
    public var arrivalStamp: Date?
    /// New windows a titled Space rule may still file once, on
    /// their first matching title (#3341), each with its arrival
    /// stamp. Written by the create fold, consumed by the title
    /// fold, ended by a destroy and a user filing.
    var titledRulePending: [WindowID: Date] = [:]

    /// Last known space per window for native-Space restores.
    var rememberedSpaces: [WindowID: SpaceMemory] = [:]

    /// Where a screen change left a departed window (#4451):
    /// `StateCoordinator+ScreenChangePlacement`. Consumed by the
    /// arrival; ended with the memory above, but kept as its Space
    /// is renumbered or re-filed.
    var screenChangePlacements: [WindowID: ScreenChangePlacement] = [:]

    /// The departed windows whose departure was a CLOSE (#1414,
    /// #1561): written by `rememberClosedDeparture` from the gone
    /// handler's own classification, consumed by the create fold,
    /// which drops the departed memory, the slot record and any
    /// restore filed over them and places the window as NEW — its
    /// app rule, else the active Space, with a new window's focus.
    /// A pocket window's close marks it too (#2867). A set, not a
    /// clock: ended by the arrival, a minimize, the re-key's move
    /// and the #634 reset, and with a departed window's memory.
    var closedDepartures: Set<WindowID> = []

    /// The app that owns each departed window no other record names
    /// one for: a HIDDEN one (#3822), written by the `.windowHidden`
    /// fold, a `vanished` one the away ledger skipped (#4046), a
    /// minimized one (#4236), and one a restart restored (#4042).
    /// The create fold consumes it, a hidden one as
    /// `AppliedEffects.returnedFromHide`, since an unhide's arrival
    /// otherwise reads as a Desktop reveal.
    /// Its lifetime is `closedDepartures`', and the app's exit ends
    /// it with the window's memory, the one door reaching such a
    /// window (#3988).
    var departedOwners: [WindowID: DepartedOwner] = [:]

    /// What a restored window not yet tracked is owed at its
    /// arrival (#1362) — its snapshot frame and a carried hand
    /// float (#1864) — beside its `.restored` Space above; the
    /// arrival fold consumes it once, since a later return is not
    /// the restore's to place. Shares that memory's lifetime and its
    /// #152 exposure; a new `restore` refiles the whole map.
    var restoredFrames: [WindowID: RestoredArrival] = [:]

    /// The cross-session match while it is open (#1385,
    /// `KiwiCore+CrossSession`): a snapshot from another boot or
    /// login paired with reopened windows by app and title. Not
    /// carried by any snapshot; its `pending` records sit in an
    /// array of structs the store census cannot walk.
    var crossSession = CrossSessionMatch()

    /// The slot a departed window held (#1207): a return re-inserts
    /// by this rank, so a Desktop's row comes back in the order it
    /// left rather than in re-track order. Kept after the return;
    /// written at each departure and at a restart (#2907).
    /// ONE value with the track head-ness the return re-applies
    /// (#1387), so every ender and the re-key carry both or neither.
    var departedSlots: [WindowID: DepartedSlot] = [:]

    /// Windows the compositor hosts on a Desktop nobody shows
    /// (#1146) — the away LEDGER, beside the visible-only state:
    /// written on a `vanished` the compositor confirmed or a
    /// follow's verb named (#3052) and by the boot census, ended
    /// by the return, a census that no longer
    /// hosts the id, the app's exit, the #634 reset, and moved by
    /// a re-key. Its space and rank are the two records above.
    var awayWindows: [WindowID: AwayWindow] = [:]

    /// What each PROFILE's Spaces held when it was last live
    /// (#1230) — the record the three above cannot make, because
    /// a profile switch moves no window out of state. Reached
    /// only through `KiwiCore+ProfileSpaces.swift`; its enders
    /// are a profile deleted, a profile renamed, and #634.
    var profilePartitioning = ProfilePartitioning()

    /// Spaces carried onto a remaining screen when their own was
    /// unplugged (#1507), by live id — session state that no
    /// Keep, Save or partitioning record captures; written and
    /// ended in `KiwiCore+HeldSpaces.swift`.
    var heldSpaces: [SpaceID: HeldOrigin] = [:]
    /// The temporary Spaces (#1790) that have held something, so
    /// emptying one deletes it. Whether a Space IS temporary is
    /// derived (`KiwiCore.isTemporary`); only this is stored.
    var temporaryArmed: Set<SpaceID> = []
    /// This session's tiling toggles and the start values (#3008).
    var tilingToggles: [SpaceID: Bool] = [:]
    public internal(set) var tilingStart = TilingStart()
    /// Temporary or held Spaces that ended and whose shortcuts are
    /// still to go (#1827, `KiwiCore+SpaceShortcutDrop`); a number
    /// here is taken until they have.
    var owedShortcutDrops: Set<SpaceID> = []
    /// Restored filings boot could not judge (#1646): the
    /// WindowServer did not answer whether they still exist, so
    /// the snapshot does not carry them again and a closed window
    /// holds a Space across one restart at most.
    var unjudgedFilings: Set<WindowID> = []
    /// What the first report of a screen-count change read before
    /// its fold (#1507, #3644): each Space's screen, which the
    /// report's own resolve erases for an unpinned Space, and the
    /// focus a vanished screen owes. Written whole by the event arm,
    /// cleared whole by the settle and its supersede.
    var settling = SettlingReading()
    /// Each Space's screen at that report, read by the hold.
    var settlingScreens: [SpaceID: String] { settling.screens }

    /// Recency per window (#1840) and per app (#3135), one tick.
    var focusRecency: [WindowID: FocusStamp] = [:]
    var appRecency: [pid_t: UInt64] = [:]
    var focusTick: UInt64 = 0

    /// Minimized windows in order (#40, #673; `MinimizeOrderTests`).
    var minimizeOrder: [MinimizedWindow] = []

    /// Windows the user floated (#1810): a Float records one, a
    /// Tile clears it and hands the window back to detection.
    /// There is no manual tile.
    var userFloated: Set<WindowID> = []

    /// Per-window `override_sticky_reach` verdicts (#1145): absent =
    /// the global `sticky.desktop_reach` toggle rules. Session
    /// state of a tracked window; `keptIntents` holds a gone one's.
    var stickyReachOverrides: [WindowID: Bool] = [:]

    /// The frame each window last had while floating, written when
    /// it is tiled and consumed when it floats again (#1675):
    /// session state, ended where the window ends — a close's gone
    /// verdict, an away window's retirement, its app's exit, the
    /// pid covering a hidden or minimized window no fold lists.
    var floatFrames: [WindowID: FloatFrame] = [:]
    /// Windows a Tile keeps tiled over a float rule, by pid (#2975):
    /// `floatFrames`' lifetime, carried by the in-place stop alone.
    var tiledOverRule: [WindowID: pid_t] = [:]
    /// The frame a maximized float returns to (#3036), the same.
    var maximizedFloatReturn: [WindowID: FloatFrame] = [:]

    /// A float's judged aspect lock (#2973): session state, which a
    /// close, a gone-for-good retire and the app's exit end.
    var floatAspects: [WindowID: FloatAspect] = [:]
    var floatAspectFlight: FloatAspectFlight?

    /// Each returned or departed window's own float, sticky scope
    /// and reach pin (#3846): `StateCoordinator+KeptIntents`, with
    /// `floatFrames`' lifetime.
    var keptIntents: [WindowID: KeptIntent] = [:]

    /// User floats remembered across close/reopen (#160, #1810).
    /// Keyed by app + title, not `WindowID`: a reopened window
    /// gets a fresh id, and old ids can be recycled onto unrelated
    /// windows. Last close wins, first reopen consumes.
    var rememberedFloating: Set<WindowIdentity> = []

    /// Sticky intent remembered across window close/reopen (#414, #445).
    var rememberedSticky: [WindowIdentity: StickyScope] = [:]

    /// The pocket (#2446, #2678), in put-in order:
    /// `StateCoordinator+Pocket`.
    public internal(set) var pocket: [PocketSlot] = []

    /// KiwiVision's maximize (#3064): `StateCoordinator+VisionFill`.
    public internal(set) var visionFill = VisionFillState()

    /// A seed planted unasked so state is never spaceless before a
    /// config loads — by `init`, and by the #634 reset for a
    /// Lua-owned config; nil once a load has ruled on it (#1526,
    /// `retirePlaceholderSpace`).
    var placeholderSpace: SpaceID?

    public init(defaultSpace: SpaceID = placeholderID) {
        workspaces.ensureSpace(defaultSpace)
        placeholderSpace = defaultSpace
    }

    /// Folds an event into state and returns side-effect facts (#166).
    @discardableResult
    public mutating func apply(
        _ event: KiwiEvent
    ) -> AppliedEffects {
        var effects = AppliedEffects()
        switch event {
        case .appLaunched:
            break

        case .appTerminated(let pid):
            effects.closedAtExit = goneAtExit(of: pid)
            for window in windows.windows(pid: pid) {
                parkIntent(of: window)
            }
            for slot in pocket where windows[slot.window]?.pid == pid {
                emptyPocket(slot.window)
            }
            for id in windows.removeAll(pid: pid) {
                workspaces.remove(id)
                titledRulePending[id] = nil  // #3341
            }
            endWindowRecords(pid: pid)
            forgetRecency(of: pid)
            forgetMinimized(pid: pid)
            // The app's exit ends its departed windows for good
            // (#1146, #3988), and a head's hand-off with them (#1387).
            for departed in effects.closedAtExit {
                forgetGoneForGood(departed.id)
            }

        case .windowCreated(let window):
            effects.keyBefore = workspaces.lastFocused
            applyWindowCreated(window, effects: &effects)

        case .windowDestroyed(let id, let wasMinimized):
            applyWindowDestroyed(
                id,
                wasMinimized: wasMinimized,
                effects: &effects
            )

        // Hides fold as non-minimized destroys to remember space (#913).
        case .windowHidden(let id):
            let owner = windows[id].map(DepartedOwner.hidden)  // #3988
            applyWindowDestroyed(
                id,
                wasMinimized: false,
                effects: &effects
            )
            if departedToReturn(id) { departedOwners[id] = owner }

        case .windowMoved(let id, let frame):
            windows.updateFrame(id, frame: frame)

        case .windowResized(let id, let frame):
            windows.updateFrame(id, frame: frame)

        case .windowFocused(let id):
            effects.focusBefore = workspaces.activeSpace
                .flatMap { workspaces[$0]?.focused }
            effects.keyBefore = workspaces.lastFocused
            effects.candidateBefore = workspaces.focusReturnCandidate
            if let space = workspaces.space(of: id) {
                if space != workspaces.activeSpace {
                    effects.trackersBefore = workspaces.trackers(of: space)
                }
                workspaces.reportFocus(id, in: space)
            }

        case .windowTitleChanged(let id, let title):
            let floatBefore = windows[id]?.isFloating
            windows.updateTitle(id, title: title)
            effects.lateTitledRule = consumeTitledRule(id, title: title)
            // Retry lazy-title app overrides once real title lands (#160).
            if let window = windows[id], pocketPhase(of: id) == nil {
                restoreReopenMemory(of: window)
            }
            if let floatBefore,
                windows[id]?.isFloating != floatBefore
            {
                effects.floatFlipped = true
            }

        case .windowFloatChanged(let id, let floating):
            // A pocket window always floats (#2446).
            if pocketPhase(of: id) != nil { break }
            // A user float beats a TILE verdict (#160); where
            // detection floats the window, no record stands (#1810),
            // or removing the rule later would not tile it.
            if floating {
                userFloated.remove(id)
            } else if userFloated.contains(id) {
                break
            }
            // Clears stale overlay flag on return to tiled (#300).
            windows.setFloating(id, floating)

        case .windowFullscreenChanged(let id, let fullscreen):
            windows.setFullscreen(id, fullscreen)

        case .windowSubroleChanged(let id, let subrole):
            windows.setSubrole(id, subrole)

        case .windowOverlayChanged(let id, let overlay):
            windows.setTransientOverlay(id, overlay)

        case .windowRekeyed(let old, let new):
            rekey(old, to: new)

        case .displaysChanged(let displays):
            reconcile(displays: displays)

        case .desktopChanged:
            break
        }
        return effects
    }
}
