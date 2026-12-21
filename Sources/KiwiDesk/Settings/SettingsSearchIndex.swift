import KiwiDeskCore

/// Static settings search index row: ONE row per census
/// `SettingKey`, never per instance (#678). Everything a match
/// needs is resolved at build time — nothing on the search path
/// touches AX, the session, or the filesystem.
struct SettingsSearchIndexRow: Identifiable, Equatable {
    /// nil for a catalog-only anchor row (a mode tab, a drawer
    /// title) — which controls those are is DERIVED, every catalog
    /// control no census label key claims, never a hand-kept list.
    let key: SettingKey?
    let label: String
    let synonyms: [String]
    let destination: SettingsDestination
    /// Navigation anchor pinned in `SettingsSearchIndexTests` (#277).
    let anchor: SettingsAnchor
    let path: [String]
    let tier: SettingTier
    var id: String {
        key.map(\.id) ?? "control/\(anchor.anchor ?? "none")"
    }
}

@MainActor
enum SettingsSearchIndex {
    /// The membership line — the other tiers have no row on any
    /// screen, so a result for one would land nowhere.
    static let indexedTiers: Set<SettingTier> = [
        .atRest, .showMore, .immediate,
    ]

    /// What this Mac can do with Desktops, which decides what the
    /// index offers (#4155). The caller reads it from the core and
    /// passes it in: the index holds no capability of its own.
    struct Reach: Hashable {
        /// The Desktop bridge (#1145): its gated census rows.
        var drive: Bool
        /// A window can move to another Desktop (#3943).
        var move: Bool
        /// KiwiDesk can switch Desktops (#3931).
        var `switch`: Bool

        /// A Mac that can do nothing with Desktops.
        static let noDesktops = Reach(
            drive: false,
            move: false,
            switch: false
        )

        init(drive: Bool, move: Bool, switch: Bool) {
            self.drive = drive
            self.move = move
            self.switch = `switch`
        }

        @MainActor init(core: KiwiCore) {
            self.init(
                drive: core.canDriveDesktops,
                move: core.canMoveToDesktops,
                switch: core.canSwitchDesktops
            )
        }
    }

    private struct CacheKey: Hashable {
        let locale: String
        let reach: Reach
    }

    /// The index, per locale and reach.
    private static var cache = [CacheKey: [SettingsSearchIndexRow]]()

    #if DEBUG
        /// Census rows `indexes` refuses on top of its own
        /// predicate — a test's door for refusing a labelled row
        /// whose catalog control is live on this host, since the
        /// real refusals (glass below macOS 26) cannot be reached
        /// from a 26+ runner. Never read by production; the
        /// `#if` is what keeps it so.
        static var refusedOverride: Set<SettingKey> = [] {
            didSet {
                if oldValue != refusedOverride { cache = [:] }
            }
        }
    #endif

    static func rows(_ reach: Reach) -> [SettingsSearchIndexRow] {
        let key = CacheKey(
            locale: LocalizationManager.shared.effectiveLocale
                ?? "system",
            reach: reach
        )
        if let built = cache[key] { return built }
        let built = build(reach)
        cache[key] = built
        return built
    }

    /// Tests whether key should be indexed on this machine. The
    /// exclusions are data-driven: `.dynamic` labels have no
    /// static text, glass-gated rows ask the renderer's own
    /// predicate (#390), and a `[space]` key is an INSTANCE —
    /// reachable as a link, never a result (spec item 11).
    static func indexes(_ key: SettingKey, reach: Reach) -> Bool {
        #if DEBUG
            if refusedOverride.contains(key) { return false }
        #endif
        guard structurallyIndexes(key) else { return false }
        let placement = key.placement
        let conditions =
            placement.gate?.runtimeConditions ?? []
        if placement.hiddenWithoutGlass { return false }
        // Bridge-gated rows hide with their surface (#1145) — a
        // result for one would land on a row nothing draws.
        if conditions.contains(.desktopBridgeAbsent), !reach.drive {
            return false
        }
        return true
    }

    /// The half of `indexes` no machine changes — an area, an
    /// indexed tier, a static label, not a `[space]` instance. A
    /// What's new row may name only such a key, held at
    /// publication against `scripts/spotlight-setting-ids.txt`
    /// (#2038, `SpotlightScriptParityTests`); glass and the desktop
    /// bridge are left to the runtime drop.
    static func structurallyIndexes(_ key: SettingKey) -> Bool {
        let placement = key.placement
        return placement.area != nil
            && indexedTiers.contains(placement.tier)
            && SettingsCensusLabel.label(for: key) != nil
            && !key.id.contains("[space]")
    }

    /// Builds index in destination order: census settings followed by
    /// catalog-only anchors. A control whose key a census row in
    /// the area carries is that row's — refused with it when
    /// `indexes` refuses the row on this machine (the glass card
    /// below macOS 26) — so `claimed` is read off EVERY labelled census
    /// row of the area, never the indexed subset, or the refusal
    /// resurfaces the control as an extra for a row nothing draws.
    private static func build(
        _ reach: Reach
    ) -> [SettingsSearchIndexRow] {
        let all = SettingKey.allCases.filter {
            indexes($0, reach: reach)
        }
        let ordered =
            SettingsDestination.thisProfile
            + SettingsDestination.wholeApp
        return ordered.flatMap { destination in
            let entries = SettingsCatalog.entries(of: destination)
            let labelled = Set(
                SettingKey.allCases
                    .filter { $0.placement.area == destination.area }
                    .compactMap(labelKey)
            )
            let census = all.filter {
                $0.placement.area == destination.area
            }
            .map { row(for: $0, in: destination, entries) }
            return census
                + extras(
                    in: destination,
                    entries,
                    reach: reach,
                    claimed: Set(
                        entries.filter {
                            $0.control.key.map(labelled.contains)
                                ?? false
                        }
                        .map(\.control.id)
                    )
                )
        }
    }

    private static func labelKey(of key: SettingKey) -> String? {
        guard case .key(let k) = key.text.label else { return nil }
        return k
    }

    /// Catalog declarations whose SURFACE is bridge-gated
    /// (#1125): the census path refuses these at `indexes`, and a
    /// catalog control carries no gate of its own, so the refusal
    /// is spelled here. Data rather than a condition — a third
    /// one joins it with its reason, and its entry is what says
    /// the row would land on a page drawing nothing.
    ///
    /// The moves drawer's title is the ONLY search-reachable name
    /// its families have (the rows are `.dynamic`, #2655), so an
    /// unfiltered entry is not a stray hit: it is the door to a
    /// capability, offered on a Mac that has none. A control a
    /// census row NAMES needs no entry here: `build()` claims it
    /// for that row whether or not the row is indexed.
    static var moveGatedControls: Set<String> {
        [SettingsCatalog.shortcuts.desktopMoves.control.id]
    }

    /// The same for the section's title, which draws wherever a
    /// Desktop switch works, by the bridge or by macOS's own
    /// shortcut (#3931).
    static var switchGatedControls: Set<String> {
        [SettingsCatalog.shortcuts.desktopsSection.id]
    }

    /// Whether this Mac draws the catalog control `id`.
    private static func offers(_ id: String, reach: Reach) -> Bool {
        if moveGatedControls.contains(id) { return reach.move }
        if switchGatedControls.contains(id) { return reach.switch }
        return true
    }

    /// Catalog controls no census row landed on, derived from the
    /// two lists so a control is a search row exactly once however
    /// it is declared.
    private static func extras(
        in destination: SettingsDestination,
        _ entries: [SettingsIndexEntry],
        reach: Reach,
        claimed: Set<String>
    ) -> [SettingsSearchIndexRow] {
        entries.filter { !claimed.contains($0.control.id) }
            .filter { offers($0.control.id, reach: reach) }
            .map { entry in
                var path = [destination.title]
                if let surface =
                    entry.control.surface.displayName,
                    surface != entry.control.text
                {
                    path.append(surface)
                }
                if let parent = entry.parent {
                    path.append(parent.text)
                }
                return SettingsSearchIndexRow(
                    key: nil,
                    label: entry.control.text,
                    synonyms: SettingsSearchSynonyms.catalogTerms(
                        for: entry.control.id
                    ),
                    destination: destination,
                    anchor: SettingsAnchor(
                        destination: destination,
                        surface: entry.control.surface,
                        anchor: entry.control.id
                    ),
                    path: path,
                    tier: .atRest
                )
            }
    }

    private static func row(
        for key: SettingKey,
        in destination: SettingsDestination,
        _ entries: [SettingsIndexEntry]
    ) -> SettingsSearchIndexRow {
        let labelKey = labelKey(of: key)
        let hit = entries.first { $0.control.key == labelKey }
        let surface =
            hit?.control.surface ?? fallbackSurface(for: key)
        var path = [destination.title]
        if let name = surface.displayName {
            path.append(name)
        }
        if let parent = hit?.parent {
            path.append(parent.text)
        }
        return SettingsSearchIndexRow(
            key: key,
            label: SettingsCensusLabel.label(for: key) ?? key.id,
            synonyms: SettingsSearchSynonyms.terms(for: key),
            destination: destination,
            anchor: SettingsAnchor(
                destination: destination,
                surface: surface,
                anchor: hit?.control.id
            ),
            path: path,
            tier: key.placement.tier
        )
    }

    /// Derives layout tab surface for anchorless layout mode settings.
    private static func fallbackSurface(
        for key: SettingKey
    ) -> SettingsSurface {
        guard case .layout = key else { return .main }
        let segments = key.id.split(separator: ".")
        guard segments.count >= 2,
            segments[0] == "settings",
            let mode = LayoutMode(
                rawValue: String(segments[1])
            ),
            LayoutMode.placementTabs.contains(mode)
        else { return .main }
        return .layoutMode(mode)
    }
}

extension SettingsSurface {
    @MainActor var displayName: String? {
        switch self {
        case .main: return nil
        case .layoutMode(let mode): return mode.displayName
        // Only a bar menu lands on a Space card or a rule row, and
        // only KiwiHub on the add-lens popover; search never does.
        case .space, .appRule, .newLens: return nil
        }
    }
}
