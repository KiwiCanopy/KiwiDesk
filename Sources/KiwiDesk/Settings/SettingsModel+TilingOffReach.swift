import KiwiDeskCore

/// The Tiling off rows' values and checklists (#3089). The page
/// holds the profile's own value, nil where it follows the shared
/// one, which is `gui.json`'s app-wide base.
extension SettingsModel {
    typealias TilingTable = RuleReachTable<Bool>

    /// The shared start value as stored — the base the tables
    /// encode against and the readout narrates — or the live value
    /// where no checklist reads one (a Lua-owned config).
    var tilingStartBase: Bool {
        ruleReachStored?.tilingStart.tilingBase(
            TilingTable.tilingStartKey,
            fallback: appWide.tilingStartGlobal
        ) ?? appWide.tilingStartGlobal
    }

    /// The shared value of a hide tick, as `tilingStartBase`.
    func tilingOffHidesBase(_ key: String) -> Bool {
        let live =
            key == TilingTable.offHidesBordersKey
            ? appWide.tilingOffHidesBorders : appWide.tilingOffHidesBars
        return ruleReachStored?.tilingOffHides.tilingBase(
            key,
            fallback: live
        ) ?? live
    }

    /// The start row's switch: the page's own value over the base.
    var tilingStartOn: Bool {
        config.settings.tiling.start ?? tilingStartBase
    }

    /// The value the start row's checklist hands on: the switch's
    /// once edited, else the stored one (`tilingStartPage`).
    var tilingStartReached: Bool {
        guard let page = reachProfile else { return tilingStartOn }
        return encodedReach?.tilingStart.resolved(
            TilingTable.tilingStartKey,
            for: page
        ) ?? tilingStartOn
    }

    /// A hide row's switch, as `tilingStartOn`.
    func tilingOffHidesOn(_ key: String) -> Bool {
        config.settings.tiling[keyPath: Self.tilingLeaf(key)]
            ?? tilingOffHidesBase(key)
    }

    /// What a hide row's checklist hands on, as `tilingStartReached`.
    func tilingOffHidesReached(_ key: String) -> Bool {
        guard let page = reachProfile else { return tilingOffHidesOn(key) }
        return encodedReach?.tilingOffHides.resolved(key, for: page)
            ?? tilingOffHidesOn(key)
    }

    /// The profile's own value behind a tiling-off key.
    private static func tilingLeaf(
        _ key: String
    ) -> WritableKeyPath<TilingToggleSettings, Bool?> {
        switch key {
        case TilingTable.offHidesBordersKey: \.offHidesBorders
        case TilingTable.offHidesBarsKey: \.offHidesBars
        default: \.start
        }
    }

    /// The start row's checklist.
    func tilingStartReach() -> RuleReachReading? {
        guard let reach = encodedReach else { return nil }
        let key = TilingTable.tilingStartKey
        return reading(
            reach.tilingStart,
            key,
            reach.unreadable,
            picked: reachEdits.reach[.tilingStart]?[key]?.reach,
            TilingOffWords.onOff
        )
    }

    /// A hide row's checklist, keyed by its tick.
    func tilingOffHidesReach(_ key: String) -> RuleReachReading? {
        guard let reach = encodedReach else { return nil }
        return reading(
            reach.tilingOffHides,
            key,
            reach.unreadable,
            picked: reachEdits.reach[.tilingOffHides]?[key]?.reach,
            TilingOffWords.onOff
        )
    }

    /// The page's values as the tables key them, each over the
    /// stored base, so a page that follows reads as the base. A
    /// value nobody edited reads as stored, a pick or none: the page
    /// follows live (`followLive`), and a `tiling.*` verb's value is
    /// the session's, never what a tick hands on (#4381, #4424).
    func tilingStartPage(
        _ toggle: TilingToggleSettings,
        over table: TilingTable,
        for profile: String
    ) -> [String: Bool] {
        let key = TilingTable.tilingStartKey
        let base = table.tilingBase(key, fallback: tilingStartBase)
        return [key: tilingPage(key, toggle, table, profile, base)]
    }

    /// The hide family's page values, as `tilingStartPage`.
    func tilingOffHidesPage(
        _ toggle: TilingToggleSettings,
        over table: TilingTable,
        for profile: String
    ) -> [String: Bool] {
        var page: [String: Bool] = [:]
        for key in [
            TilingTable.offHidesBordersKey, TilingTable.offHidesBarsKey,
        ] {
            let base = table.tilingBase(
                key,
                fallback: tilingOffHidesBase(key)
            )
            page[key] = tilingPage(key, toggle, table, profile, base)
        }
        return page
    }

    private func tilingPage(
        _ key: String,
        _ toggle: TilingToggleSettings,
        _ table: TilingTable,
        _ profile: String,
        _ base: Bool
    ) -> Bool {
        guard tilingEdited(key, toggle) else {
            return table.resolved(key, for: profile) ?? base
        }
        return toggle[keyPath: Self.tilingLeaf(key)] ?? base
    }

    /// The page's own tiling-off values as the encoded tables
    /// leave them, nil where it follows: what the sidecar carries.
    /// The tables are Core's to write (`saveRuleReach`), so this
    /// reads their entries and decides nothing.
    func encodedTilingToggle(
        _ settings: TilingToggleSettings,
        in reach: RuleReachSnapshot,
        for profile: String
    ) -> TilingToggleSettings {
        var toggle = settings
        let start = reach.tilingStart
        let hides = reach.tilingOffHides
        toggle.start = start.tilingOwn(
            TilingTable.tilingStartKey,
            for: profile
        )
        toggle.offHidesBorders = hides.tilingOwn(
            TilingTable.offHidesBordersKey,
            for: profile
        )
        toggle.offHidesBars = hides.tilingOwn(
            TilingTable.offHidesBarsKey,
            for: profile
        )
        return toggle
    }

    /// Whether the draft edits the page's own value of `key`.
    private func tilingEdited(
        _ key: String,
        _ toggle: TilingToggleSettings
    ) -> Bool {
        let leaf = Self.tilingLeaf(key)
        return toggle[keyPath: leaf]
            != cleanConfig.settings.tiling[keyPath: leaf]
    }

    /// Whether a Save ends a verb's session value of `key`: the draft
    /// edits it or whom it reaches. A pick that changes no table
    /// counts as none (#4398).
    func savesStoredTiling(_ key: String) -> Bool {
        let family: KeyPath<RuleReachSnapshot, TilingTable> =
            key == TilingTable.tilingStartKey
            ? \.tilingStart : \.tilingOffHides
        guard let stored = ruleReachStored?[keyPath: family],
            let encoded = encodedReach?[keyPath: family]
        else { return false }
        return tilingEdited(key, config.settings.tiling)
            || encoded.base[key] != stored.base[key]
            || encoded.entries.mapValues { $0[key] }
                != stored.entries.mapValues { $0[key] }
    }

    private static let tilingOffKeys = [
        TilingTable.tilingStartKey, TilingTable.offHidesBordersKey,
        TilingTable.offHidesBarsKey,
    ]

    /// The tiling-off values a Save writes to the page's file.
    var savedTilingKeys: Set<String> {
        Set(Self.tilingOffKeys.filter(savesStoredTiling))
    }

    /// `committing` with the tiling-off values live holds now: with
    /// a checklist those are the tables', which `saveRuleReach`
    /// writes and live then follows, so the commit takes none of the
    /// page's (#3089). Where `savesStoredTiling`, a value is the
    /// page's STORED entry (#4398) — never the encoded one, whose
    /// base moves only after this commit is live.
    func keepingLiveTilingToggle(
        _ committing: TilingToggleSettings
    ) -> TilingToggleSettings {
        guard encodedReach != nil else { return committing }
        let live = core.tiler.settings.tiling
        var toggle = committing
        for key in Self.tilingOffKeys {
            let leaf = Self.tilingLeaf(key)
            toggle[keyPath: leaf] = live[keyPath: leaf]
            guard savesStoredTiling(key), let page = reachProfile
            else { continue }
            let stored =
                key == TilingTable.tilingStartKey
                ? ruleReachStored?.tilingStart
                : ruleReachStored?.tilingOffHides
            toggle[keyPath: leaf] = stored?.tilingOwn(key, for: page)
        }
        return toggle
    }
}
