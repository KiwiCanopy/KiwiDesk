import Foundation

/// Per-Desktop bookkeeping for Space switching (#888) and for
/// the identity each Desktop is filed under (#1147) — the Space
/// memory, the focus a return owes, the compositor seams the away
/// ledger reads through, and the stamp write with its one-attempt
/// ledger.
@MainActor
final class DesktopMemory {
    /// The Desktop switch where macOS refuses the bridge (#3931).
    let keyPress = DesktopKeyPress()
    /// The window move there, a whole app at a time (#3943).
    let appMove = AppDesktopMove()
    /// The Space each Desktop was last showing, keyed by the
    /// Desktop itself (#1147). It was keyed by (main display
    /// UUID, Mission Control number) until a `DesktopKey` could
    /// name the Desktop: the partition existed because a number
    /// means nothing without saying whose numbering it is, and
    /// an identity means the same thing on every arrangement.
    var virtualSpaces: [DesktopKey: SpaceID] = [:]
    /// The Space each area of a split screen showed on each Desktop
    /// (#3517 ruling 17), and each screen's on a shared one (#4423),
    /// keyed by the Desktop, then by the area's `ScreenSlotKey`.
    /// `virtualSpaces` stays the Desktop's own cursor; this map is
    /// filed and read beside it in `KiwiCore+DesktopAreaSpaces.swift`
    /// and `KiwiCore+SharedDesktopScreens.swift`, and shares its
    /// re-key, its discard and its persistence.
    var areaSpaces: [DesktopKey: [String: SpaceID]] = [:]

    /// Whether the map above is the session's own answer yet
    /// (#1230). It becomes durable through `gui.json`, and every
    /// sidecar write stamps it in — so a write taken BEFORE the
    /// config has been read would erase the file's copy with an
    /// empty map that means "nothing established", not "nothing
    /// remembered". Set by the load, by the first departure
    /// filed, and by the discard, which is a cleared memory
    /// rather than an absent one.
    var spaceMemoryEstablished = false
    /// Whether this session has read the stored memory — the load
    /// adopting it, or the discard clearing it (#2324). A memory
    /// established by a departure alone is NOT adopted: written,
    /// it would replace every Desktop the session did not visit.
    var spaceMemoryAdopted = false

    /// The Desktop the last switch arrived on, by its NATIVE id
    /// (#1230) — the same Desktop `KiwiCore.lastDesktop` names by
    /// key. A key is re-keyed at any mint, so anything outliving
    /// one reading compares on this: the 600 ms settle's pending
    /// closure would otherwise stand the whole settle down once
    /// its Desktop was stamped.
    var lastDesktopSpace: SkyLight.SpaceID?

    /// Each space's last honored focus per native Space it was
    /// honored ON (#1207) — written at the focus report, never by
    /// a fold or the switch handler.
    var honoredFocus: [SpaceID: [SkyLight.SpaceID: WindowID]] = [:]

    /// The stack side each Space draws on a Desktop where it was
    /// flipped (#2771), keyed by the Desktop's native Space id —
    /// nil where no SkyLight reading names one — then by Space.
    /// Session state, never a setting: written by the toggle and
    /// the clearing doors in `KiwiCore+StackFlip.swift`, read
    /// through `KiwiCore.stackFlip(of:)` alone.
    var stackFlips: [SkyLight.SpaceID?: SpaceSides] = [:]
    typealias SpaceSides = [SpaceID: StackParams.StackPosition]

    /// The tiling toggles of each Desktop its screen does not show
    /// now (#3008), keyed like `stackFlips`; the shown Desktop's
    /// live in `StateCoordinator.tilingToggles`. Session state:
    /// swapped at each switch by `KiwiCore.refileTilingToggles`.
    var tilingToggles: [SkyLight.SpaceID?: [SpaceID: Bool]] = [:]
    /// The Desktop each Space's state toggle belongs to: the last
    /// one a reading showed it on, kept through a full-screen Space.
    /// KiwiHub's overview reads it as the Desktop the live Spaces
    /// hold, through `KiwiCore.heldDesktop(on:)` (#3486).
    var tilingToggleDesktop: [SpaceID: SkyLight.SpaceID?] = [:]

    /// The sizes a resize wrote for each Space on each Desktop
    /// under the arrangement live there (#2921), keyed like
    /// `stackFlips`, then by arrangement; the nil Desktop key is the
    /// one shared entry for a Desktop no reading names. Session state
    /// an in-place restart carries (#930): written and read in
    /// `KiwiCore+SessionRatioWrite.swift` alone, through
    /// `KiwiCore.sessionRatios(of:)`.
    var sessionRatios: [SkyLight.SpaceID?: ArrangementRatios] = [:]
    typealias ArrangementRatios = [HeldOrigin.Arrangement?: SpaceRatios]
    /// Empty-size checks held back by a Desktop switch, or until
    /// their arrangement is live (`KiwiCore.endEmptySizes`, #4236).
    var owedSizeChecks: Set<SizeCheck> = []
    /// The row each window left by a Desktop move, until a reading
    /// shows it elsewhere (`KiwiCore.paySizesLeft`, #4236).
    var sizesLeft: [WindowID: SizeCheck] = [:]
    /// The arrangement an apply in flight is installing, which that
    /// apply's own pass draws and heals under (#2921); nil outside
    /// one. Never a second answer to whose arrangement is live —
    /// `KiwiCore.liveArrangement` keeps that, and moves last
    /// (#1249). Set and cleared by the two apply doors alone, read
    /// by `incomingArrangement` and the drop's switch check.
    var installing: Installing?
    struct Installing {
        let arrangement: HeldOrigin.Arrangement
        /// Whether the apply changes the arrangement: a switch's
        /// prune forgets no sizes, a load's does.
        let switching: Bool
    }
    typealias SpaceRatios = [SpaceID: SessionRatios]

    /// The last honored focus per native Desktop, any Space (#1564)
    /// — filed beside `honoredFocus`, read at the departure.
    var lastHonoredOn: [SkyLight.SpaceID: WindowID] = [:]
    /// The sticky window each Desktop was LEFT with
    /// (#1564), filed at the departure and taken at the return.
    var stickyLeft: [SkyLight.SpaceID: WindowID] = [:]
    /// The focus a return owes that window: paid at the settle, or
    /// at its arrival where the app lists it later (#4233).
    var stickyReturn: StickyReturn?

    struct StickyReturn {
        var window: WindowID
        /// When it was owed, for the commanded-focus stand-down.
        let at: ContinuousClock.Instant
        /// The same moment on the core's wall clock, for the bound
        /// a late payment shares with #1207's.
        let stamped: Date
        /// The Space the settle deferred it in, the window not back.
        var lateIn: SpaceID?
    }

    /// The focus a Desktop return owes its remembered window,
    /// paid at that window's ARRIVAL (#1207) — the #1007 shape,
    /// a second instance: per-window record, bound, rekey.
    let returnFocus = FollowFocusIntent()
    /// When each window LEFT WITH ITS DESKTOP (#1364): filed
    /// through `fileSwitchDeparture`, read against the switch's
    /// own time by `departedWithThisSwitch`, age-bounded, and
    /// re-keyed and retired with `honoredFocus`.
    var switchDepartures: [WindowID: Date] = [:]

    /// Desktops whose stamp write was dispatched and not yet
    /// confirmed by a later snapshot (#1147). Written by
    /// `stampedDesktopSnapshot` alone; the deferred verify is
    /// argued there.
    var stampAttempts: Set<SkyLight.SpaceID> = []

    /// The stamp write (#1147) — live by default and the one
    /// door production writes through, so a test never reaches
    /// the host's real Desktops with a fixture space id. Returns
    /// whether the write was DISPATCHED; whether it landed is
    /// the next snapshot's verdict.
    var writeStamp: @MainActor (SkyLight.SpaceID, DesktopIdentity) -> Bool =
        KiwiCore.liveStampWrite

    /// Desktops that did not keep a stamp this process. One
    /// attempt each: a write the WindowServer dropped is not
    /// retried in a loop, and every consumer falls back to the
    /// Mission Control number for them.
    var unstampable: Set<SkyLight.SpaceID> = []

    /// The two marks a build before #2324 kept in this Mac's
    /// defaults, read by the top-ups and carried into `gui.json`
    /// once (`crossLegacyShortcutOffer`); nil where neither is set.
    /// Pinned by both `makeTestCore` twins.
    var readLegacyShortcutOffer: @MainActor () -> ShortcutOffer? = {
        let defaults = AppDefaults.store
        let keys = [shortcutMarkKey, defaultsGenerationKey]
        guard keys.contains(where: { defaults.object(forKey: $0) != nil })
        else { return nil }
        return ShortcutOffer(
            desktop: defaults.integer(forKey: shortcutMarkKey),
            generation: defaults.integer(forKey: defaultsGenerationKey)
        )
    }
    var clearLegacyShortcutOffer: @MainActor () -> Void = {
        AppDefaults.store.removeObject(forKey: shortcutMarkKey)
        AppDefaults.store.removeObject(forKey: defaultsGenerationKey)
    }
    nonisolated static let shortcutMarkKey = "desktopShortcutMark"
    nonisolated static let defaultsGenerationKey =
        "defaultShortcutsGeneration"
    /// The offer the top-ups last read or wrote this session, so a
    /// Desktop switch with nothing new to offer reads no file.
    var knownShortcutOffer: ShortcutOffer?
    /// The highest Desktop a declining setup (Lua-owned, no
    /// sidecar) was asked about this session, so a switch does not
    /// ask again.
    var shortcutTopUpDeclined = 0

    /// Away windows WindowServer reported destroyed, awaiting the
    /// compositor's per-window check (#2660).
    var awayDestroyed: Set<WindowID> = []

    /// Last observed native Space ID per display (`KiwiCore+BootSeams`,
    /// docs/cli.md).
    var lastDisplaySpaces: [String: SkyLight.SpaceID] = [:]

    /// The replug's state (#3860, `KiwiCore+ReturnedScreens`): the
    /// screens back whose memory is not shown yet.
    var returnedScreens: ReturnedScreens?
    /// Each connected screen's UUID, recorded at the display report;
    /// nil before the first.
    var connectedScreens: [DisplayID: String]?
    /// The native Spaces the last screen change filed, until a
    /// Desktop switch reads others. Apart from `lastDisplaySpaces`,
    /// which is filed only behind the sticky carry (#1215).
    var settledSpaces: [String: SkyLight.SpaceID]?
    /// What the next switch is judged against.
    var filedSpaces: [String: SkyLight.SpaceID] {
        settledSpaces ?? lastDisplaySpaces
    }
    /// The Desktop each screen shows, under its stamp, which an unplug
    /// files by. The settle leaves `shownSpaces`, the switch
    /// handler's own baseline, alone.
    var shownDesktops: [String: DesktopKey] = [:]

    /// The per-Desktop census (#1146) against the caller's one
    /// topology reading — live by default, replaced by a test;
    /// the one door production reads it through
    /// (`DesktopCensusSeamTests`).
    var readCensus: @MainActor ([NativeSpace]) -> DesktopCensus? =
        NativeSpaces.desktopCensus(spaces:)

    /// The compositor's word on ONE window at its destroy
    /// (#1146) — the gone classifier's read, live by default and
    /// pinned to `.unavailable` by `makeTestCore`, since a
    /// fixture id can be a real window on the host.
    var readWindowSpace: @MainActor (WindowID) -> WindowSpaceReading =
        NativeSpaces.windowSpaceReading(of:)

    /// The process that owns each window on any Desktop, a hidden
    /// app's included: boot's read of who owns a restored filing
    /// (#4042), pinned empty by `makeTestCore`.
    var readWindowOwners: @MainActor () -> [WindowID: pid_t] =
        AXHelper.allNormalWindowOwners

    /// Whether any of a Space's members sits off every shown
    /// Desktop — the heal stand-down's read (#2907), live by
    /// default and pinned to false by `makeTestCore`.
    lazy var readOffShown: @MainActor ([WindowID]) -> Bool = {
        [unowned self] in
        NativeSpaces.anyOffShownDesktop($0, reading: topology)
    }

    /// Whether a window is on a Desktop some screen showed in an
    /// EARLIER reading, any of its Desktops counting: a hidden app's
    /// Move here, whose unhide may switch Desktops (#4233). Pinned to
    /// nil by `makeTestCore`.
    var readWasShown: @MainActor (WindowID, [NativeSpace]) -> Bool? = {
        window,
        spaces in
        NativeSpaces.isOnShownDesktop(window, in: { spaces })
    }

    /// Whether a screen no Desktop reading filed shows a user
    /// Desktop — the shelf stand-down's live read (#2937), pinned
    /// to true by `makeTestCore`.
    lazy var liveSpaceIsUser: (String) -> Bool = { [unowned self] in
        NativeSpaces.liveSpaceIsUser($0, reading: topology)
    }

    #if DEBUG
        /// A test's pin of the whole user-Desktop verdict per
        /// display, asked ahead of the filed and live reads (#4056).
        var userSpaceVerdict: (@MainActor (DisplayID) -> Bool)?
    #endif

    /// A display's SkyLight UUID — Core's one read of the live
    /// CoreGraphics lookup, which `makeTestCore` memoizes per
    /// process (#3442).
    var readDisplayUUID: @MainActor (DisplayID) -> String? =
        NativeSpaces.displayUUID(for:)

    /// The screen a CG frame stands on, by the rule `stageArrival`
    /// reads an arrival's by: the two are compared (#4451).
    var readScreen: @MainActor (CGRect) -> DisplayID? = {
        TilingEngine.screen(containing: $0)?.kiwiDisplayID
    }

    /// Whether the active Space is a user Desktop — a full
    /// WindowServer Space list per read, so `makeTestCore` answers
    /// true; a test wanting another answer pins it per core (#4156).
    lazy var readActiveSpaceIsUser: @MainActor () -> Bool = {
        [unowned self] in
        NativeSpaces.activeSpaceIsUser(reading: topology)
    }

    /// Core's one door to the WindowServer's Space topology, this
    /// core's alone; a test pins it here, never process-wide (#4171).
    var topology = SpaceTopology()

    /// Core's one Desktop reading — `stampedDesktopSnapshot`'s, whose
    /// filed verdicts hang on it, and every query's. A test prefers a
    /// pin on `topology`.
    lazy var readDesktops: () -> DesktopSnapshot = { [unowned self] in
        topology.desktopSnapshot()
    }

    /// The apps a no-follow Desktop move's one reap still owes a
    /// reconcile (#2888).
    var moveReapPIDs: Set<pid_t> = []

    /// The away windows whose crossing write a move still waits on
    /// (#3048); a second Desktop move of one is refused until it
    /// lands. Desktop-move bookkeeping, beside `moveReapPIDs`; no
    /// lifecycle door owes it, since the landing clears its own id
    /// (`DesktopMemoryStoreParityTests`' `exempt`).
    var crossingsInFlight: Set<WindowID> = []

    /// The crossing's deadline and read-back timer; tests fire it by
    /// hand.
    var scheduleCrossing:
        @MainActor (TimeInterval, @escaping @MainActor () -> Void)
            -> Void = { delay, work in
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    MainActor.assumeIsolated { work() }
                }
            }

    /// The native Space each screen shows, filed at the HEAD of
    /// every Desktop switch so the switch's own rings read it
    /// (#2149); `lastDisplaySpaces` is filed at the tail (#1215).
    var shownSpaces: [String: SkyLight.SpaceID] = [:]
    /// Whether each screen's shown Space is a user Space, filed
    /// from every Desktop reading taken where the shown Space can
    /// change and dropped at a display change; the shelf's
    /// stand-down reads it rather than two WindowServer round
    /// trips per pass (#2667).
    var shownUserSpaces: [String: Bool] = [:]

    /// Files the native Space each screen shows from `snapshot`.
    func fileShown(_ snapshot: DesktopSnapshot) {
        shownSpaces = snapshot.currentSpaces
        shownDesktops = snapshot.currentDesktops
        fileShownUserSpaces(snapshot)
    }

    /// Files only the verdict, for a reading that must leave
    /// `shownSpaces` to the switch handler (#1215).
    func fileShownUserSpaces(_ snapshot: DesktopSnapshot) {
        shownUserSpaces = snapshot.currentSpacesAreUser
    }

    /// Seeds display space readings from desktop snapshot at boot.
    func seed(_ snapshot: DesktopSnapshot) {
        lastDisplaySpaces = snapshot.currentSpaces
        // A restarted session's screens and settle are gone (#3860).
        returnedScreens = nil
        connectedScreens = nil
        settledSpaces = nil
        fileShown(snapshot)
    }
}
