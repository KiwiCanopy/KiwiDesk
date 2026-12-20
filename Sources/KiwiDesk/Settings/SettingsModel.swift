import AppKit
import Combine
import KiwiDeskCore
import SwiftUI

/// Dashboard view model: editable `GuiConfig` plus live backend state
/// displayed by settings (#36).
@MainActor
final class SettingsModel: ObservableObject {
    /// The visually edited configuration.
    @Published var config: GuiConfig {
        didSet {
            draftMemo.bump()
            if !suppressDirty { recomputeDirty() }
        }
    }
    /// Raw init.lua when unrepresentable visually or opted into.
    @Published var luaSource = "" {
        didSet {
            draftMemo.bump()
            if !suppressDirty { recomputeDirty() }
        }
    }
    /// True while foreign Lua forces the raw editor.
    @Published var forcedLuaEditor = false
    /// The log query the Advanced export runs (#1209) — a seam so
    /// a GUI test never spawns `/usr/bin/log`.
    var logExport = LogExport()
    /// The export in progress and its problem, on the model so a
    /// user who navigates away mid-run still meets the outcome.
    @Published var isExportingLog = false
    @Published var logExportProblem: LogExportProblem?
    /// Chords the last import or adoption dropped as an action's
    /// second (#1807), named by the Shortcuts header until a reload.
    @Published var droppedChords: [NavigationChords.Dropped] = []
    /// Layers the last import took under a free name (#2022).
    @Published var importRenames: [LayerImportRename] = []
    /// Harmless custom Lua in init.lua (never with `forcedLuaEditor`).
    @Published var hasCustomLua = false
    /// Following the sync folder, as Settings shows it (#2324).
    @Published var sync = SettingsSyncState()
    @Published var showLuaEditor = false  // edit init.lua directly
    /// Live comparison against as-loaded baselines indicating pending edits.
    @Published var isDirty = false
    /// Transient navigation state: reveal request, scroll/flash, tab (#277).
    @Published var nav = SettingsNavigation()
    /// App-wide appearance choice; stored in `AppearancePreference` (#678).
    @Published var appearance: AppearanceChoice = .system
    /// Live auto-start status, refreshed before first paint (#678).
    @Published var autoStart = AutoStartStatus(
        level: .atLogin,
        unavailable: nil,
        requiresApproval: false
    )
    /// False until initial async read lands; controls pending state.
    @Published var autoStartLoaded = false
    /// Write in flight; disables driving auto-start rows.
    @Published var autoStartBusy = false
    /// Last adopted OS auto-start level for live-apply confirmation.
    @Published var autoStartApplied: AutoStartLevel?
    /// Token guarding confirmation fade against rapid changes.
    var autoStartFlashToken = 0
    /// Active navigation destination screen, or nil for Home grid (#678).
    ///
    /// The `didSet` is the one place the input source is
    /// recorded (#991): every navigation path already passes
    /// through this property, and the read is only valid while
    /// the event that caused it is still being dispatched.
    @Published var destination: SettingsDestination? {
        didSet {
            nav.navigationMovesFocus = SettingsInputSource.movesFocus
            onWindowTitle?(SettingsWindowTitle.of(destination))
            // Every page is Advanced's (#2737); shown, not stored.
            if destination != nil { settingsRoot = .advanced }
        }
    }
    /// The root this window shows (#2737). Only the switch stores
    /// it (`pickRoot`); a fresh open re-reads the stored choice.
    @Published var settingsRoot = SettingsRootPreference.firstOpen {
        didSet {
            if settingsRoot == .simple { destination = nil }
            recordConverge(from: oldValue)
        }
    }
    /// Distinct setting changes in draft, recomputed beside `isDirty`.
    @Published var draftChangeCount = 0
    /// The live Spaces the profile does not hold (#1790), pushed by
    /// Core; drawn view-only, never part of the draft.
    @Published var liveOnlySpaces: [LiveOnlySpace] = []
    /// Destructive action behind unsaved-changes dialog (#515).
    @Published var pendingDiscard: PendingDiscard?
    /// The close or quit the unsaved-edits question holds (#2049).
    var draftLeave: DraftLeave?
    /// Asks the footer for its naming prompt (`performPrimarySave`).
    @Published var newProfileNamingRequested = false
    /// A quit answered Save or Discard: the next quit goes ahead
    /// without asking again (#2049).
    var quitAnswered = false
    /// Clean baseline state compared against `isDirty`; set by `apply(_:)`.
    var cleanConfig = GuiConfig() { didSet { draftMemo.bump() } }
    var cleanLuaSource = "" { didSet { draftMemo.bump() } }
    /// Space list as seeded from live/stored state
    /// (`KiwiCore.mergeLiveSpaces`).
    var seedSpaces: [SpaceID] = []

    // `recomputeDirty()` and `draftDiff` live in `+Dirty` (§2.1).
    var draftMemo = DraftDiffMemo()

    /// `UserDefaults` seam for non-config preferences; tests inject one.
    let preferences: UserDefaults

    /// Active saved profile, or nil for a transient state.
    @Published var activeProfile: String?
    /// Built-in Standard resolving when no saved profile covers screens (#53).
    @Published var activeStandard: String?
    /// The live Standard's starter title (#1662).
    @Published var activeStandardTitle: StarterTitle?
    /// True when live state diverged from saved profile.
    @Published var profileDirty = false
    /// Core's unsaved live settings and their row (#2262); written
    /// by `refreshUnsavedLive` alone.
    @Published var unsavedLive: UnsavedLiveSettings?
    @Published var liveUnsaved = false
    /// Live leaves the last Keep could not write, by keep id (#2368).
    @Published var liveKeepRefusals: [String: NotKeepable] = [:]
    /// Dashboard edit target: live config or stored profile (#18, #64).
    @Published var target: EditTarget = .live
    /// Whether screen placement canvas is editable for current target (#18).
    @Published var placementEditable = true
    /// The target's screen numbers and the draft's renumber (#3647).
    @Published var screenNumbering = ScreenNumbering()
    @Published var draftLog = DraftLog()
    @Published var profiles: [String] = []
    /// `isGuiManaged`, sidecar and latch, read per refresh (#1392).
    @Published var guiManaged = true
    @Published var sidecarExists = true
    @Published var writeLatch: NewerFormatOnDisk?
    @Published var profileLatch: NewerFormatOnDisk?  // #3993
    /// Saved profiles' rows: setups, screen count, matches (#36).
    @Published var profileSummaries: [ProfileSummary] = []
    /// The screen count `profileSummaries` was read against (#3648).
    @Published var connectedScreenCount = 0
    /// Every stored screen setup, Core's order (#3324).
    @Published var knownSetups: [KnownMonitorSet] = []
    /// Un-decodable profiles, greyed with reveal and delete (#171).
    @Published var brokenProfiles: [BrokenProfile] = []
    /// The user palettes, the ONE in-memory copy of
    /// `palettes.json` (#805): the shelf draws it and search
    /// matches its names, so neither reads the disk per keystroke,
    /// and `refreshPalettes` is its one writer.
    @Published var userPalettes: [ColorPalette] = []
    /// The user looks, the one in-memory copy of `looks.json`
    /// (#1684) — `refreshLooks` is its one writer.
    @Published var userLooks: [ShelfLook] = []
    @Published var lookCopies = LookCopies()  // #3925

    /// Profile resolution summary snapshot refreshed by `refreshProfiles`
    /// (#678).
    @Published var profileResolution = ProfileResolution(
        verdict: .none,
        screens: 0
    )
    /// Dismissible warning from profile actions (e.g. screen overlap).
    @Published var profileWarning: String?

    /// Main screen user Desktops by Mission Control number (#888).
    @Published var mainDesktops: [Int] = []
    /// The Desktop the main screen is showing, as a key (#1147) —
    /// what the *current* badge is decided by. The number below
    /// cannot decide it: a dormant record and a live Desktop can
    /// carry the same one, and both rows then claim to be current
    /// (owner device QA, 2026-09-04).
    @Published var currentDesktopKey: DesktopKey?
    /// Active native Space Mission Control number, or nil without SkyLight.
    @Published var currentDesktop: Int?

    /// Bindable user Desktops snapshot (`KiwiCore.bindableDesktops`, #888).
    @Published var bindableDesktops: [Int] = []

    /// The screen setups a Desktop binding can be scoped to, per
    /// screen count, with their holders (#1609) — Core's list,
    /// read once per refresh.
    @Published var bindableSetups: [Int: [ClaimableMonitorSet]] = [:]

    /// What each DRAFT binding loads on the connected screens
    /// (#1609) — Core's reading, re-read by
    /// `refreshBindingReadings` rather than per render, since the
    /// gate reads profile files.
    /// Keyed by the RECORD, so a row reads the reading of the
    /// record it resolved, under whichever key.
    @Published var bindingReadings: [DesktopBinding: BoundReading] = [:]
    @Published var bindingResolutions: BindingResolutions = [:]  // #2324
    @Published var activeProfileID: ProfileID?

    /// Each present Desktop's durable key by its Mission Control
    /// number (#1147), from the same snapshot as `mainDesktops`;
    /// a number absent here names no Desktop, so its binding is
    /// dormant.
    @Published var desktopKeys: [Int: DesktopKey] = [:]
    /// Every key the topology answers to (#1147) — Core's
    /// presence verdict as data.
    @Published var presentDesktopKeys: Set<DesktopKey> = []
    /// Each present Desktop's screen name by key (#1438); a
    /// dormant row reads its record instead.
    @Published var desktopScreens: [DesktopKey: String] = [:]
    /// Where each Desktop number a shortcut takes lands (#2792).
    @Published var desktopLandings: [Int: ScreenLabel] = [:]

    /// The Desktop bridge (#1145), read once from the core; gates the
    /// sticky-reach and Desktop cue rows (hide, never grey —
    /// `KiwiCore.canDriveDesktops`' ruling). A test flips it.
    var canDriveDesktops: Bool
    var canMoveToDesktops: Bool  // its move rows (#3943)

    /// Transient warning for newly introduced keybinding conflicts.
    @Published var keybindingWarning: String?

    /// Injectable live read of one symbolic hotkey's entry (#1105,
    /// #3319); nil = no plist entry, shipped default applies.
    /// `makeTestModel` injects `{ _ in nil }` so no suite reads the
    /// host's `com.apple.symbolichotkeys`.
    var readSymbolicHotkey: (Int) -> SymbolicHotkeyEntry? =
        SystemShortcutEnablement.liveRead

    /// Injectable live read of one Mac Checklist setting (#1365);
    /// `makeTestModel` injects `.absent` so no suite reads the
    /// host's Desktop & Dock preferences.
    var readMacSetting: (MacSetting) -> MacSettingRaw =
        MacSettingRead.liveRead

    /// Injectable login-item write (#2092). The live one registers
    /// the CALLING process with `SMAppService` — in a test run,
    /// the test helper — so `makeTestModel` injects an inert one.
    var writeLoginItem: (Bool) async -> AutoStartStatus =
        AutoStartManager.setLoginItem

    /// Injectable auto-start read (#2092): the live one asks
    /// `SMAppService` and spawns `launchctl`, so `makeTestModel`
    /// injects a fixed answer.
    var readAutoStart: () async -> AutoStartStatus =
        AutoStartManager.current

    /// The checklist's last read, one snapshot so the Home card
    /// and the section count the same rows
    /// (`SettingsModel+MacChecklist`).
    @Published var macChecklistStates: [MacSetting: MacSettingState] = [:]
    /// Rows the user ticked because macOS would not answer — the
    /// published mirror of `UserDefaults.mac_checklist.ticks`,
    /// seeded at init and written beside the store
    /// (`setMacChecklistTick`), the `appearance` shape.
    @Published var macChecklistTicks: Set<MacSetting> = []
    /// The boxed-in offer's live state (#2756, `+ScreenShift`).
    @Published var screenShift = ScreenShiftState()

    /// Why window management is not running, if it is not; drives
    /// the paused and not-started banners and the save gates
    /// (#516, #2050).
    @Published var coreHold: CoreHold = .running
    /// Routes the idle banner's Start Tiling.
    var onStartTiling: () -> Void = {}
    /// The way back to a hidden What's new after a spotlight row's
    /// "Show me"; drives `WhatsNewTrailBanner` (#2038).
    @Published var whatsNewTrail: WhatsNewTrail?
    /// Routes paused banner button to macOS System Settings pane.
    var onResolvePermission: () -> Void = {}
    /// Reveals profile file in Finder (`AppDelegate+Onboarding`, #246).
    var onRevealProfile: (String) -> Void = { _ in }
    /// Routes banner button to voluntary welcome tour replay.
    var onShowTour: () -> Void = {}
    /// Receives the window title on every area navigation and
    /// language change (#2059), and once when set; wired by
    /// `SettingsWindowTitle.follow`.
    var onWindowTitle: ((String) -> Void)? {
        didSet { onWindowTitle?(SettingsWindowTitle.of(destination)) }
    }
    /// The update channel the Home footer and About read (#1536);
    /// inert until `AppDelegate` hands over the status item's.
    var updater: any AppUpdating = NoUpdater()

    let core: KiwiCore
    /// Guards `config.didSet` during reload; written only by `apply(_:)`.
    var suppressDirty = false
    /// Sidecar baseline deciding if save regenerates global files
    /// (`SettingsModel+Profiles`). The OVERLAID draft, so on the
    /// loaded page it holds resolved rules; a write takes
    /// `sidecarConfig`, never this (#1393).
    var savedSidecar: GuiConfig?
    /// Base key layers diff baseline for profile shortcuts editing (#55).
    var profileEditingBaseLayers: [KeyLayer]?
    /// The App Rules families across the shared base and every
    /// profile, as stored (#1393); nil where no checklist is
    /// offered. Re-read by `reload()` and the outside-write adopters.
    var ruleReachStored: RuleReachSnapshot? {
        didSet { dropReachCaches() }
    }
    /// The last layer pass and what it read (#2022).
    var layeredCache: LayeredReachCache?
    /// The last draft encode over it (`encodedReach`).
    var encodedCache: EncodedReachCache?
    /// The layer readings over that pass (`layerReach`, #2783).
    var layerCache: LayerReachCache?
    let shortcutsPage = ShortcutsPageState()
    /// The profile whose page the draft is — pinned by `reload()`,
    /// because the loaded name can move under an open draft (a
    /// Save as New makes its profile current mid-save; a Desktop
    /// switch loads another), and encoding the page against the
    /// new name would bake its own rules into the shared base.
    var reachPage: String? {
        didSet { dropReachCaches() }
    }
    /// The draft's checklist choices over `ruleReachStored`.
    @Published var reachEdits = RuleReachEdits() {
        didSet {
            if !suppressDirty { recomputeDirty() }
        }
    }
    /// Whether each stored profile follows the shared look (#1752),
    /// as last read — the "Look applies to" checklist's baseline.
    var lookReachStored: [String: Bool] = [:]
    /// The checklist's ticks over `lookReachStored`, staged until a
    /// Save (`SettingsModel+LookReach`).
    @Published var lookReachEdits: [String: Bool] = [:] {
        didSet {
            if !suppressDirty { recomputeDirty() }
        }
    }

    /// Injected preferences seam allowing scratch domain in tests.
    init(
        core: KiwiCore,
        preferences: UserDefaults = AppDefaults.store
    ) {
        self.core = core
        self.config = GuiConfig()
        self.preferences = preferences
        self.canDriveDesktops = core.canDriveDesktops
        self.canMoveToDesktops = core.canMoveToDesktops
        // Process-constant, mirrored for the search filter (#1145).
        SettingsSearchIndex.canDriveDesktops = core.canDriveDesktops
        SettingsSearchIndex.canMoveToDesktops = core.canMoveToDesktops
        SettingsSearchIndex.canSwitchDesktops = core.canSwitchDesktops
        self.macChecklistTicks = Self.storedTicks(in: preferences)
        self.appearance = AppearancePreference.read(from: preferences)
        self.settingsRoot = SettingsRootPreference.read(from: preferences)
        reload()
    }

    /// Unapplied settings from last restore, or nil if complete (#606).
    @Published var lastRestoreOutcome: RestoreOutcome?
}
