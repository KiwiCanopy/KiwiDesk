import AppKit
import ApplicationServices
import CoreGraphics

/// Applies calculated layouts to real windows.
///
/// Consumes the current state, runs the layout engine for the
/// active space, and animates windows to their target frames.
/// Everything runs in AX coordinates.
@MainActor
public final class TilingEngine {
    public let animation = AnimationEngine()

    /// Pass-scoped (#1055): true only inside `withForcedPass`,
    /// read by `layoutInput` into
    /// `LayoutContext.probesBeyondBounds`. Written nowhere else
    /// — the probe's whole contract is that only an explicit
    /// apply pays it (`TrackCapPlumbingNeedleTests`).
    var probeBeyondBoundsPass = false

    /// The live tiling settings. The animation engine's two
    /// lengths are app-wide, mirrored onto it by
    /// `KiwiCore.animationPaceChanged` (#3237).
    public var settings = TilingSettings() {
        didSet {
            if settings.mouse != oldValue.mouse {
                onMouseSettings?(settings.mouse)
            }
            if settings.tiling != oldValue.tiling {
                onTilingToggleSettings?()
            }
            if settings.displayAreas != oldValue.displayAreas {
                onAreaSplits?(oldValue.displayAreas)
            } else if settings.areaFloors != oldValue.areaFloors {
                onAreaSplits?(nil)
            }
            if settings.lookWallpaper != oldValue.lookWallpaper {
                onLookWallpaper?(settings.lookWallpaper)
            }
            if settings != oldValue {
                onSettingsMoved?()
                onSettingsChange(settings)
            }
        }
    }

    /// Told when `settings.mouse` changes, by whichever write —
    /// the pointer rest's switch rides it (#1869).
    var onMouseSettings: (@MainActor (MouseSettings) -> Void)?
    /// Told when `settings.tiling` changes: the start mirror (#3008).
    var onTilingToggleSettings: (@MainActor () -> Void)?
    /// Told when `settings.displayAreas` or its floors change, at the
    /// write, before any pin resolves against the placements (#3517).
    /// Handed the previous shares, nil where only the floors moved.
    var onAreaSplits: (@MainActor ([String: ScreenShares]?) -> Void)?
    /// Told when `settings.lookWallpaper` changes, by whichever
    /// install (#3478): the one trigger of a look's wallpaper set.
    var onLookWallpaper: (@MainActor (LookWallpaper?) -> Void)?
    /// Core's own ear on the same change (#3924): `onSettingsChange`
    /// is one slot, and the app's.
    var onSettingsMoved: (@MainActor () -> Void)?
    /// Told when the settings change, by whichever write (#2604).
    var onSettingsChange: @MainActor (TilingSettings) -> Void = { _ in }

    /// Applies frames off the main thread with frame-dropping
    /// and per-app EnhancedUserInterface toggling. Internal,
    /// not private: its echo-pending seams surface from the
    /// sibling extensions (`recentInstantTarget`, #881).
    let applier = FrameApplier()

    /// The core-wide work meter (#1508), homed on the engine
    /// beside the applier it feeds; KiwiCore counts events, bars
    /// and rings into it too. A test hands it a fresh instance.
    var meter = WorkMeter.shared {
        didSet { applier.meter = meter }
    }

    /// A window in an active drag gesture, exempt from ALL frame
    /// application in `retile` — both the main layout loop and
    /// `stashInactive` (#372). The pointer owns a dragged window's
    /// frame, so a retile triggered mid-drag (notably a Space Bar
    /// spring, which reframes the target space's other windows)
    /// must not yank it to its computed slot or stash it into the
    /// corner. The drag handlers set this for the gesture's life
    /// and clear it at drop, when the window's real placement runs
    /// un-exempt: pinned for the duration of the gesture.
    public var dragExemptWindow: WindowID?

    /// The window whose maximize a drag ended (#2448): its gesture
    /// started at the screen-filling frame, which is no slot, so the
    /// drop puts it back rather than reading that frame.
    public var maximizeEndedByDrag: WindowID?

    /// App-enforced size bounds, learned from the engine's own
    /// asks (#677) — see `SizeBoundLearner` for the confirm
    /// ladder and `TilingEngine+SizeBounds` for how `retile`
    /// consults it. Engine-owned, transient, per-window tiling
    /// state, like `stashedFrames` below.
    var boundLearner = SizeBoundLearner()
    /// The unsolicited-resize correction's memo (#1358), a
    /// refusal ledger of the learner's shape; the type argues it.
    var unsolicitedCorrections = UnsolicitedResizeMemo()
    /// Where each window was last placed (#1161) — the type doc
    /// carries the argument; stamped in `applyFrame`/`setFrame`.
    var placements = PlacementLedger.live

    /// Test seam for the observe gate above: whether one of our
    /// own frame-sets for this window is recent enough that its
    /// echo may still be in flight. Production reads the
    /// applier's stamp (`didRecentlySetFrame`); a fixture that
    /// replaces `animation.apply` writes no stamp and injects the
    /// lag directly, pinning either verdict.
    var echoGraceOverride: (@MainActor (WindowID) -> Bool)?

    /// Raised when a retile-channel observation confirms a
    /// bound (#677): the loop cannot retile itself, so the
    /// `KiwiCore.retile` wrapper consumes this
    /// (`takePendingBoundPlacement`) and runs the placement
    /// pass right after.
    var pendingBoundPlacement = false

    /// Corroboration probes this pass issued (#1439), drained by
    /// `KiwiCore.retile` for the log — `pendingBoundPlacement`'s
    /// shape, since the loop cannot narrate.
    var issuedCorroborationProbes: [(WindowID, CGSize)] = []

    /// The tiled member monocle's `park` keeps showing while a
    /// float holds the focus (#881) — engine-owned transient
    /// state, argued in `TilingEngine+MonocleShown`.
    var monocleShownMembers: [SpaceID: WindowID] = [:]
    /// What each Space's scrolled runs drew in the last retile
    /// (#2235): recorded inside the pass, so a reader sees the run
    /// the screen shows, the pass's forced floors included.
    var runCovers: [SpaceID: RunCover] = [:]
    /// Plated cells per Space, and the plate motion (#3808).
    var cellPlates: [SpaceID: [WindowID: CGRect]] = [:]
    var plateLedger = PlateLedger()

    /// Original frames of floating windows parked off-screen by
    /// `stashInactive`, keyed by window. Engine-owned, transient,
    /// per-window tiling state — the `dragExemptWindow` precedent —
    /// NOT a `ManagedWindow` property: a parked frame is a
    /// hide-mechanism artifact, not window identity (#412).
    /// Captured on the first stash only, consumed by
    /// `restoreStashed` when the window's space activates again.
    /// Tiled windows need no entry: their frames are recomputed
    /// by the layout on every retile.
    var stashedFrames: [WindowID: CGRect] = [:]
    /// The capture `restoreStashed` last SENT per window: only a
    /// sent capture may be delivered at its origin alone (#2129),
    /// and its answers away from that origin are counted (#2881).
    var stashSent: [WindowID: StashSend] = [:]
    /// The engine's log seam, wired in `KiwiCore+Bootstrap`.
    var onLog: @MainActor (String) -> Void = CoreLog.write

    /// Which Spaces' parks a re-issuing pass forces (#1508).
    var stashDepartures = StashDepartures()
    /// Windows changing state this pass (#2676, #3063); no newcomer.
    var stateChangeWindows: Set<WindowID> = []
    /// Whether they spring: no promise survives a newcomer (#45).
    var stateChangeSprings = false
    /// Windows a user resized this pass, whose asks lead (#3809).
    var userResizedWindows: Set<WindowID> = []
    /// The input-quiescence gate `KiwiCore.retile` asks (#804).
    let motionGate = MotionGate()

    /// Resolves the AX element of a window (wired to the
    /// event loop's registry).
    public var elementProvider: @MainActor (WindowID) -> AXUIElement? = { _ in
        nil
    }

    /// Tee off every animated frame (AX coords), fired per tick
    /// from `AnimationEngine.apply`. Wired to the focus border
    /// overlays so a ring stays glued to its window mid-slide:
    /// mid-animation this commanded frame is the leading truth —
    /// the WindowServer stream and AX echo both trail it on
    /// slow-AX apps (#594) — so it drives the ring even under
    /// healthy WS tracking. A no-op by default. The instant
    /// `setFrame` path does not tee; its AX or WindowServer
    /// geometry event updates the ring.
    public var onFrameApplied: @MainActor (WindowID, CGRect) -> Void =
        { _, _ in }

    /// A layout ask written instantly, its ask already recorded —
    /// the stand-in for `AnimationEngine.onWindowSettled`, which
    /// that write never reaches (#2187). A no-op by default.
    var onInstantLayoutAsk: @MainActor (WindowID) -> Void = { _ in }

    /// Where display *size* enters layout: the AX-coordinate
    /// visible frame of one screen. Every slot the layout
    /// calculates, every track capacity and every resize span
    /// reads its bounds through this hook, so a fixture can
    /// state the display it means instead of inheriting whatever
    /// the host happens to have (#531). Internal, not public:
    /// production never writes it — only tests do, through
    /// `@testable`.
    ///
    /// **It pins size, not topology.** The screen-list facts —
    /// which screens exist and where — enter through the
    /// `allScreenBounds` hook below (#878) — whole frames through
    /// `allScreenFrames` (#1787) — and screen
    /// *resolution* (which `NSScreen` a space lands on) still
    /// comes from the three static `screen(…)` resolvers, so a
    /// fixture can shrink the display it lays out against and
    /// fabricate an arrangement, but cannot redirect which
    /// screen object is picked. Subsuming all three under one
    /// display-resolver value is a larger change, and
    /// pre-release nothing blocks it later (§5).
    ///
    /// **What stays outside it lives in one executable place** —
    /// `VisibleBoundsRoutingTests.allowed`, which names every
    /// exempt file and its reason and fails on a new direct call.
    /// Prose copies of that list drifted apart on their first
    /// outing, so this comment does not keep one. The shape of
    /// the exemptions: `static` sites with no instance in hand,
    /// and sites that resolve *several* screens (parking picks
    /// each window's own screen, re-anchor compares two) where
    /// one rect would collapse the distinction.
    ///
    /// So a fixture that pins bounds and calls `calculatedFrames`,
    /// `trackCapacity` or a resize is fully pinned; one that
    /// drives a whole `retile` is not — the per-window screen
    /// pick and bar geometry still run against the real display
    /// (the parking corner's CHOICE follows `allScreenBounds`).
    var visibleBounds: @MainActor (NSScreen) -> CGRect = {
        GeometryUtils.axVisibleFrame(of: $0)
    }

    /// The AX visible frames of every connected screen, for the
    /// per-retile neighbor scan (#878). Separate from
    /// `visibleBounds` because that hook pins the SIZE of one
    /// screen while this one pins TOPOLOGY — which screens
    /// exist and where. The `makeTestCore` factories pin it to
    /// `[]` (no neighbors: the single-screen verdict) so engine
    /// fixtures don't inherit the host's arrangement — the
    /// #523 leak, one hook over — and adjacency suites inject a
    /// fabricated list instead. Production never writes it.
    var allScreenBounds: @MainActor () -> [CGRect] = {
        ScreenList.all.map {
            GeometryUtils.axVisibleFrame(of: $0)
        }
    }

    /// The area a Space lays out in — its rect in its screen's own
    /// points, top-left origin — its stored key, and whether it is
    /// its screen's lead area (area 0, where the Pocket rests), nil
    /// where its screen is not split (#3517); wired by `KiwiCore`
    /// from the placement list. An unsplit screen keeps every bound
    /// exactly as it was.
    var spaceArea:
        @MainActor (SpaceID) -> (rect: CGRect, key: String?, lead: Bool)? = {
            _ in nil
        }

    /// A screen's whole frame in AX coordinates, the origin an
    /// area's rect is laid from; pinned by tests that split a
    /// screen, since the live flip reads the host's main screen.
    var screenFrameAX: @MainActor (NSScreen) -> CGRect = {
        GeometryUtils.flip(
            $0.frame,
            primaryHeight: GeometryUtils.primaryHeight
        )
    }

    /// The AX frames of every area of every SPLIT screen (#3517),
    /// for the neighbour scan's edge flags; empty while no screen
    /// is split.
    var splitAreaBounds: @MainActor () -> [CGRect] = { [] }

    /// Every screen's AX visible frame by its display, for the focus
    /// keys' screen hop (#2493); `allScreenBounds`' sibling, pinned
    /// the same way.
    var displayFrames: @MainActor () -> [(id: DisplayID, frame: CGRect)] = {
        ScreenList.all.compactMap { screen in
            screen.kiwiDisplayID.map {
                ($0, GeometryUtils.axVisibleFrame(of: screen))
            }
        }
    }

    /// macOS's Displays arrangement for these displays (#2756),
    /// nil when one has no UUID; `allScreenBounds`' sibling, pinned
    /// to none by the `makeTestCore` factories.
    var readArrangement: @MainActor ([DisplayID]) -> [DisplayReading]? = {
        DisplayArrangement.read($0)
    }

    /// Writes origins into macOS's Displays arrangement for good
    /// (#2756), true once they landed. Pinned to a refusal by the
    /// `makeTestCore` factories, so no suite moves the host's
    /// screens.
    var writeArrangement: @MainActor ([DisplayID: CGPoint]) -> Bool = {
        DisplayArrangement.configure($0)
    }

    /// Every screen's WHOLE AX frame, menu bar and Dock included
    /// (#1787); `allScreenBounds`' sibling, pinned the same way.
    var allScreenFrames: @MainActor () -> [CGRect] = {
        ScreenList.all.map(KiwiCore.axFrame(of:))
    }

    /// The key a screen's bar values resolve under — its Screen N
    /// (#3647) — which `bootstrapCoreServices` wires to
    /// `KiwiCore.screenSlot(of:)` so the engine and the bars read
    /// one key; nil for a screen with no number or no display, which
    /// takes the bars' own values.
    var screenSlot: @MainActor (NSScreen) -> String? = { _ in nil }

    /// The side a Space draws on the Desktop shown now, where it
    /// was flipped there (#2771); `bootstrapCoreServices` wires it
    /// to `KiwiCore.stackFlip(of:)`, the one door.
    var stackFlip: @MainActor (SpaceID) -> StackParams.StackPosition? = {
        _ in nil
    }
    /// The sizes a resize wrote for a Space on the Desktop shown
    /// now (#2921); `bootstrapCoreServices` wires it to
    /// `KiwiCore.sessionRatios(of:)`, the one door.
    var sessionRatios: @MainActor (SpaceID) -> SessionRatios = { _ in
        SessionRatios()
    }

    public init() {
        applier.elementProvider = { [weak self] id in
            self?.elementProvider(id)
        }
        animation.apply = { [weak self, applier] id, frame, setSize in
            applier.apply(id, frame, setSize: setSize)
            self?.onFrameApplied(id, frame)
        }
        animation.applySizeOnly = { [weak self, applier] id, frame in
            applier.apply(id, frame, setSize: true, sizeOnly: true)
            self?.onFrameApplied(id, frame)
        }
        applier.resendStandsDown = { [weak self] id in
            self?.dragExemptWindow == id
        }
        applier.screenFrames = { [weak self] in
            self?.allScreenFrames() ?? []
        }
        applier.separateSpaces = { NSScreen.screensHaveSeparateSpaces }
        animation.onAnimationStart = { [applier] id in
            applier.beginAnimating(id)
        }
        animation.onAnimationEnd = { [applier] id in
            applier.endAnimating(id)
        }
    }
}
