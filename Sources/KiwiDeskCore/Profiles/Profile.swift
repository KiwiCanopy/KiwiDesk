import Foundation

/// Saved KiwiDesk configuration for monitor setups (#36).
public struct Profile: Codable, Sendable, Equatable {
    public var format: Int
    /// Stable across renames (#2324); `ProfileManager.write` keeps
    /// the one on disk and mints a fresh one for a taken id.
    public var id: ProfileID
    public var name: String
    /// Monitor combinations this profile covers, of any screen
    /// counts (#3644). A combination belongs to one profile (#1530),
    /// so it changes only through `upsert` and `release`.
    public private(set) var monitorSets: [MonitorSet]
    /// The screen counts this profile knows with no set of its own —
    /// each count's last set claimed by another profile (#1530,
    /// #3644), ascending. Nil where every count it knows holds a set.
    private(set) var dormantScreenCounts: [Int]?
    /// Screen pins per Space, one per screen count, by the number
    /// its screen holds at that count (#3647, #3644, sparse); the
    /// runtime reads one count's through `ScreenOrder`. Written only
    /// through the doors below, which each name the order the
    /// numbers are in.
    public private(set) var spaceMonitorMap: ScreenPins
    /// The pre-#3805 Main list, kept only while a crossing is owed:
    /// the crossing alone reads it (`Profile+PlanDebt`).
    public internal(set) var planMainSpaces: [SpaceID]?
    /// Screen counts whose #3805 crossing is owed, ascending; nil
    /// where none is. Ended only by the pin-store doors below.
    public internal(set) var planOwed: [Int]?
    /// Marks the starter-setup baseline (#466, #485). Survives
    /// edits (a tweaked mode keeps the identity) but not a "save
    /// as new" — an explicitly named copy is the user's own.
    public var isStarterSetup: Bool
    /// Authoritative display order of this profile's spaces
    /// (#75). Authority split: `gui.json` owns LIVE order across
    /// the session; this owns per-profile order, consulted on
    /// load. They stay in sync because `apply(profile:)` seeds
    /// live order from here and both save paths capture the
    /// resulting live order back.
    public var spaces: [SpaceID]
    /// Designated rehome target when spaces are missing (#68).
    public var fallbackSpace: SpaceID?
    /// Layout mode per space.
    public var spaceModes: [SpaceID: LayoutMode]
    public var settings: TilingSettings
    public var savedAt: Date
    /// Sparse keybinding overrides (#55).
    public var layers: KeyLayerOverride?
    /// Sparse app-to-space rule overrides (#109).
    public var appRules: AppRuleOverride?
    /// Sparse `titled_app_rules` overrides (#3341), keyed through
    /// `AppTitleRule.normalizedRule`.
    public var titledAppRules: AppRuleOverride?
    /// Sparse additions/removals over global `float_rules`.
    public var floatRules: RuleListOverride?
    /// Sparse additions/removals over global `ignore_rules`.
    public var ignoreRules: RuleListOverride?
    /// Sparse scroll-gesture overrides (#1656).
    public var scrollGesture: ScrollGestureOverride?
    /// Sparse gesture bindings per layer (#3199, #3535); nil
    /// follows the base.
    public var gesture: LayerGestures?
    /// Sparse Space history override (#1655); nil follows the base.
    public var spaceHistory: SpaceHistoryKind?
    /// Sparse layout-cycle override (#453); nil follows the base.
    public var modeCycle: [LayoutMode]?
    /// Sparse focus-wrap override (#2493); nil follows the base.
    public var focusWrap: FocusWrap?
    /// Sparse override of `float_automatically` (#2173); nil
    /// follows the base.
    public var floatAutomatically: Bool?
    /// Sparse additions/removals over global `tile_rules` (#2173).
    public var tileRules: RuleListOverride?
    /// Which look this profile wears (#1752): nil is the shared
    /// look in `gui.json`, `.own` the copy in `settings`.
    public var look: LookReference?
    /// Lenses this profile leaves out (#2103 ruling 9), keyed by
    /// `VisionLens.reachKey`, `false` where left out; nil and a
    /// lens it does not name reach it.
    public var lensReach: [String: Bool]?

    public init(
        format: Int = Profile.currentFormat,
        id: ProfileID = .fresh(),
        name: String,
        monitorSets: [MonitorSet],
        screenCounts: Set<Int> = [],
        spaceMonitorMap: ScreenPins = ScreenPins(),
        planOwed: Set<Int> = [],
        planMainSpaces: [SpaceID] = [],
        isStarterSetup: Bool = false,
        spaces: [SpaceID] = [],
        fallbackSpace: SpaceID? = nil,
        spaceModes: [SpaceID: LayoutMode],
        settings: TilingSettings,
        savedAt: Date = .now,
        layers: KeyLayerOverride? = nil,
        appRules: AppRuleOverride? = nil,
        titledAppRules: AppRuleOverride? = nil,
        floatRules: RuleListOverride? = nil,
        ignoreRules: RuleListOverride? = nil,
        scrollGesture: ScrollGestureOverride? = nil,
        gesture: LayerGestures? = nil,
        spaceHistory: SpaceHistoryKind? = nil,
        modeCycle: [LayoutMode]? = nil,
        focusWrap: FocusWrap? = nil,
        floatAutomatically: Bool? = nil,
        tileRules: RuleListOverride? = nil,
        look: LookReference? = nil,
        lensReach: [String: Bool]? = nil
    ) {
        self.format = format
        self.id = id
        self.name = name
        self.monitorSets = monitorSets
        self.dormantScreenCounts = Self.dormant(
            screenCounts,
            beside: monitorSets
        )
        self.spaceMonitorMap = spaceMonitorMap
        (self.planOwed, self.planMainSpaces) = Self.planDebt(
            owed: planOwed,
            main: planMainSpaces
        )
        self.isStarterSetup = isStarterSetup
        self.spaces = SpaceID.deduplicated(spaces)
        self.fallbackSpace = fallbackSpace
        self.spaceModes = spaceModes
        self.settings = settings
        self.savedAt = savedAt
        self.layers = layers
        self.appRules = appRules
        self.titledAppRules = titledAppRules
        self.floatRules = floatRules
        self.ignoreRules = ignoreRules
        self.scrollGesture = scrollGesture
        self.gesture = gesture
        self.spaceHistory = spaceHistory
        self.modeCycle = modeCycle
        self.focusWrap = focusWrap
        self.floatAutomatically = floatAutomatically
        self.tileRules = tileRules
        self.look = look
        self.lensReach = lensReach
    }

    /// Lenient where safe (missing flags default), strict where
    /// the profile would be meaningless: zero valid monitor sets
    /// is a decoding error (#31) unless `screen_counts` names a
    /// count a dormant profile keeps (#1530, #3644).
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(
            keyedBy: CodingKeys.self
        )
        try Self.refuseNewerFormat(in: container)
        format = Self.currentFormat
        id = try container.decode(ProfileID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        monitorSets = try container.decode(
            [MonitorSet].self,
            forKey: .monitorSets
        )
        let counts = try container.decodeIfPresent(
            [Int].self,
            forKey: .dormantScreenCounts
        )
        dormantScreenCounts = Self.dormant(
            Set(counts ?? []),
            beside: monitorSets
        )
        guard !monitorSets.isEmpty || dormantScreenCounts != nil
        else {
            throw DecodingError.dataCorruptedError(
                forKey: .monitorSets,
                in: container,
                debugDescription:
                    "profile has no valid monitor set"
            )
        }
        spaceMonitorMap =
            try container.decodeIfPresent(
                ScreenPins.self,
                forKey: .spaceMonitorMap
            ) ?? ScreenPins()
        (planOwed, planMainSpaces) = Self.planDebt(
            owed: Set(
                try container.decodeIfPresent([Int].self, forKey: .planOwed)
                    ?? []
            ),
            main: try container.decodeIfPresent(
                [SpaceID].self,
                forKey: .planMainSpaces
            ) ?? []
        )
        // Lenient: absent on every profile authored before #485
        // (and on user-authored copies), decoding to `false`.
        isStarterSetup =
            try container.decodeIfPresent(
                Bool.self,
                forKey: .isStarterSetup
            ) ?? false
        // Lenient: missing key on legacy profiles → empty,
        // which `orderedSpaces` converts to the derived order.
        spaces = SpaceID.deduplicated(
            try container.decodeIfPresent(
                [SpaceID].self,
                forKey: .spaces
            ) ?? []
        )
        // Lenient: absent on pre-#68 profiles; a dangling
        // reference is tolerated here and ignored at use.
        fallbackSpace = try container.decodeIfPresent(
            SpaceID.self,
            forKey: .fallbackSpace
        )
        spaceModes = try container.decode(
            [SpaceID: LayoutMode].self,
            forKey: .spaceModes
        )
        settings = try container.decode(
            TilingSettings.self,
            forKey: .settings
        )
        savedAt = try container.decode(
            Date.self,
            forKey: .savedAt
        )
        try decodeOverrides(from: container)
    }

    /// Adds the set, or keeps the one covering the same screens
    /// with its stored order (#3647) — `reordering`, a renumber's
    /// write, stores `set`'s order instead. A set of any screen count
    /// joins (#3644), and its count stops being dormant.
    public mutating func upsert(
        _ set: MonitorSet,
        reordering: Bool = false
    ) {
        if let at = monitorSets.firstIndex(where: { $0.matches(set) }) {
            if reordering { monitorSets[at] = set }
        } else {
            monitorSets.append(set)
        }
        dormantScreenCounts = Self.dormant(
            Set(dormantScreenCounts ?? []),
            beside: monitorSets
        )
    }

    /// Numbers the runtime's `pins` through `order` — the set this
    /// profile holds for the screens, else the live order a new set
    /// stores — as `order`'s count's pins, every other count's kept
    /// (#3647, #3644).
    mutating func storePins(
        _ pins: [SpaceID: String],
        through order: ScreenOrder
    ) {
        spaceMonitorMap = order.storing(runtime: pins, over: spaceMonitorMap)
        endPlanDebt(count: order.count)
    }

    /// Takes `view`, pins already numbered in `order` — a draft
    /// seeded from this profile's own order — as that count's pins,
    /// every other count's kept (#3644).
    mutating func takePins(
        _ view: [SpaceID: ScreenSlotKey],
        through order: ScreenOrder
    ) {
        spaceMonitorMap = order.storing(view: view, over: spaceMonitorMap)
        endPlanDebt(count: order.count)
    }

    /// Pins `space` to `slot`, a number in this profile's own order,
    /// at `slot`'s count alone.
    mutating func pin(_ space: SpaceID, to slot: ScreenSlotKey) {
        spaceMonitorMap.pin(space, to: slot)
    }

    /// Takes `pins` whole, every count: a Space replace's, which
    /// built them over this profile's own (`replaceSpaces`).
    mutating func replacePins(with pins: ScreenPins) {
        spaceMonitorMap = pins
    }

    /// Carries the pins of every Space a draft renamed (old id →
    /// new id) to its new id at every count, ahead of
    /// `unpinUnlisted` (#3644).
    mutating func carryPins(renamed: [SpaceID: SpaceID]) {
        spaceMonitorMap = spaceMonitorMap.renaming(renamed)
        renamePlanMain(renamed)
    }

    /// Drops every pin of `space`, whatever its count: a Space the
    /// profile no longer holds.
    mutating func unpinAll(_ space: SpaceID) {
        spaceMonitorMap.removeAll(of: space)
        dropPlanMain(space)
    }

    /// Removes the set covering `monitors`, keeping its count, so a
    /// count left with no set goes dormant (#1530, #3644). False when
    /// no set covers them.
    @discardableResult
    mutating func release(_ monitors: [String]) -> Bool {
        guard
            let index = monitorSets.firstIndex(where: {
                $0.matches(monitors)
            })
        else { return false }
        let count = monitorSets[index].monitors.count
        monitorSets.remove(at: index)
        admit(count: count)
        return true
    }

    /// Keeps `count` known with no set of its own: a released set's
    /// count, or a Save on screens another profile holds (#3644).
    mutating func admit(count: Int) {
        dormantScreenCounts = Self.dormant(
            Set(dormantScreenCounts ?? []).union([count]),
            beside: monitorSets
        )
    }

    /// Forgets `count`'s arrangement where no set of it is left
    /// (#3644 ▸ data-model ruling 7): its pins, its number-keyed
    /// splits, and the count itself, which the profile stops knowing
    /// — unless it is the only count left, which stays dormant with
    /// its arrangement (#1530). False where nothing was dropped. The
    /// bars' per-screen maps follow through the caller's edge scope.
    @discardableResult
    mutating func forgetArrangement(count: Int) -> Bool {
        guard sets(count: count).isEmpty, screenCounts != [count]
        else { return false }
        spaceMonitorMap.drop(count: count)
        endPlanDebt(count: count)
        settings.dropAreas(count: count)
        dormantScreenCounts = Self.dormant(
            Set(dormantScreenCounts ?? []).subtracting([count]),
            beside: monitorSets
        )
        return true
    }
}
