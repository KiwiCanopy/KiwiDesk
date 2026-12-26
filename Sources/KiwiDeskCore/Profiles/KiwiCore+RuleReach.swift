import Foundation

/// The App Rules families across the shared base and every
/// readable profile (#1393), as the Settings checklist edits them.
public struct RuleReachSnapshot: Equatable, Sendable {
    public var appRules: RuleReachTable<SpaceID>
    /// The titled Space rules, one `app:title` key each (#3341).
    public var titledAppRules: RuleReachTable<SpaceID>
    public var floatRules: RuleReachTable<[String]>
    /// Shortcuts, one action per layer (#1393's second half).
    public var keyLayers: RuleReachTable<String>
    /// The scroll gestures, one field per key (#1656).
    public var scrollGestures: RuleReachTable<ScrollGestureValue>
    public let storedScrollBase: ScrollGestureBase
    /// The gesture bindings, one `LayerGestureKey` per key (#3225,
    /// #3535), the
    /// base map as `gui.json` holds it and the shortcut base its
    /// seeds sit on (#3444) — the files' until the switch's pass
    /// moves them (`moveGestureBase`); `fileGestureBase` stays the
    /// file's, which a save compares against.
    public var gestures: RuleReachTable<GestureAction>
    public internal(set) var storedGestureBase: LayerGestures
    public internal(set) var gestureShortcutBase: ShortcutBase
    public let fileGestureBase: LayerGestures
    /// The shortcut base as the file names it: a save that moved it
    /// writes `gui.json` though no shared row moved (#4077).
    public let fileShortcutBase: ShortcutBase
    /// The profiles whose override the switch's pass moved; a save
    /// writes each.
    public internal(set) var movedGestureProfiles: Set<String> = []
    /// The Space history setting, one key (#1655).
    public var spaceHistory: RuleReachTable<SpaceHistoryKind>
    /// The layout cycle, one key (#453).
    public var modeCycle: RuleReachTable<[LayoutMode]>
    /// The focus-wrap setting, one key (#2493).
    public var focusWrap: RuleReachTable<FocusWrap>
    /// The tiling toggle's start value, one key, and its two hide
    /// ticks, two keys; each base is app-wide (#3089).
    public var tilingStart: RuleReachTable<Bool>
    public var tilingOffHides: RuleReachTable<Bool>
    /// The Tile list and the Automatic floating switch
    /// (#2173).
    public var tileRules: RuleReachTable<[String]>
    public var floatAutomatically: RuleReachTable<Bool>
    public let storedTileBase: [String]
    public let storedTileOverrides: [String: RuleListOverride]
    /// The shortcut base and overrides the key table reads: the
    /// files, with the draft's layer edits laid over them
    /// (`rewriteLayers`, #2022).
    public internal(set) var storedKeyBase: [KeyLayer]
    public internal(set) var storedKeyOverrides: [String: KeyLayerOverride]
    /// The shortcut base and overrides as the files hold them —
    /// what a save compares against to know what it must write.
    public let fileKeyBase: [KeyLayer]
    public let fileKeyOverrides: [String: KeyLayerOverride]
    /// The files' overrides that also repeat shared rows, whole; both
    /// stores above hold them `withoutCopies` (#4299).
    public internal(set) var fileKeyCopies: [String: KeyLayerOverride] = [:]
    /// A row to write for each key, from the stored layers; the
    /// Settings draft adds its own before saving.
    public var keyTemplates: [String: KeyBinding]
    /// The stored bases and float overrides, re-encoded only
    /// where a change reached (`appRuleBase`, `floatRuleOverride`).
    public let storedAppBase: [String: SpaceID]
    public let storedTitledAppBase: [String: SpaceID]
    public let storedFloatBase: [String]
    public let storedFloatOverrides: [String: RuleListOverride]
    /// Profiles whose file could not be read, listed so a shared
    /// rule never looks as if it covered them — save one the draft
    /// carries on (`sources`), which refuses the Save instead.
    public let unreadable: [String]
    /// The profiles the tables were built from, which a later read
    /// carries on for a file that stopped decoding (#4071).
    public internal(set) var sources: [Profile] = []
    /// Each profile's sparse `lens_reach` (#2103 ruling 38), with
    /// the draft's lens edits laid over it (`RuleReachSnapshot+Lenses`).
    public internal(set) var lensReach: [String: [String: Bool]]
    /// The marks as the files hold them, which a save compares
    /// against.
    public let fileLensReach: [String: [String: Bool]]

    public init(
        appRules: RuleReachTable<SpaceID>,
        titledAppRules: RuleReachTable<SpaceID>,
        floatRules: RuleReachTable<[String]>,
        keyLayers: RuleReachTable<String>,
        scrollGestures: RuleReachTable<ScrollGestureValue>,
        storedScrollBase: ScrollGestureBase,
        gestures: RuleReachTable<GestureAction>,
        storedGestureBase: LayerGestures,
        gestureShortcutBase: ShortcutBase,
        spaceHistory: RuleReachTable<SpaceHistoryKind>,
        modeCycle: RuleReachTable<[LayoutMode]>,
        focusWrap: RuleReachTable<FocusWrap>,
        tilingStart: RuleReachTable<Bool> = .tilingStart(
            base: AppWideSettings().tilingStartGlobal,
            overrides: []
        ),
        tilingOffHides: RuleReachTable<Bool> = .tilingOffHides(
            base: (
                AppWideSettings().tilingOffHidesBorders,
                AppWideSettings().tilingOffHidesBars
            ),
            overrides: []
        ),
        tileRules: RuleReachTable<[String]>,
        floatAutomatically: RuleReachTable<Bool>,
        storedTileBase: [String],
        storedTileOverrides: [String: RuleListOverride],
        storedKeyBase: [KeyLayer],
        storedKeyOverrides: [String: KeyLayerOverride],
        keyTemplates: [String: KeyBinding],
        storedAppBase: [String: SpaceID],
        storedTitledAppBase: [String: SpaceID],
        storedFloatBase: [String],
        storedFloatOverrides: [String: RuleListOverride],
        unreadable: [String],
        lensReach: [String: [String: Bool]] = [:]
    ) {
        self.appRules = appRules
        self.titledAppRules = titledAppRules
        self.floatRules = floatRules
        self.keyLayers = keyLayers
        self.scrollGestures = scrollGestures
        self.storedScrollBase = storedScrollBase
        self.gestures = gestures
        self.storedGestureBase = storedGestureBase
        self.gestureShortcutBase = gestureShortcutBase
        self.fileGestureBase = storedGestureBase
        self.fileShortcutBase = gestureShortcutBase
        self.spaceHistory = spaceHistory
        self.modeCycle = modeCycle
        self.focusWrap = focusWrap
        self.tilingStart = tilingStart
        self.tilingOffHides = tilingOffHides
        self.tileRules = tileRules
        self.floatAutomatically = floatAutomatically
        self.storedTileBase = storedTileBase
        self.storedTileOverrides = storedTileOverrides
        self.storedKeyBase = storedKeyBase
        self.storedKeyOverrides = storedKeyOverrides
        self.fileKeyBase = storedKeyBase
        self.fileKeyOverrides = storedKeyOverrides
        self.keyTemplates = keyTemplates
        self.storedAppBase = storedAppBase
        self.storedTitledAppBase = storedTitledAppBase
        self.storedFloatBase = storedFloatBase
        self.storedFloatOverrides = storedFloatOverrides
        self.unreadable = unreadable
        self.lensReach = lensReach
        self.fileLensReach = lensReach
    }

    /// Whether a change reached any file.
    public var isEdited: Bool {
        !appRules.baseTouched.isEmpty || !floatRules.baseTouched.isEmpty
            || !titledAppRules.baseTouched.isEmpty
            || !keyLayers.baseTouched.isEmpty
            || !scrollGestures.baseTouched.isEmpty
            || !gestures.baseTouched.isEmpty
            || !spaceHistory.baseTouched.isEmpty
            || !modeCycle.baseTouched.isEmpty
            || !focusWrap.baseTouched.isEmpty
            || !tilingStart.baseTouched.isEmpty
            || !tilingOffHides.baseTouched.isEmpty
            || !tileRules.baseTouched.isEmpty
            || !floatAutomatically.baseTouched.isEmpty
            || !RuleReachTable<String>.sameShortcuts(keyBase, fileKeyBase)
            || storedKeyOverrides != fileKeyOverrides
            || storedGestureBase != fileGestureBase
            || gestureShortcutBase != fileShortcutBase
            || !movedGestureProfiles.isEmpty
            || appRules.touched.values.contains { !$0.isEmpty }
            || titledAppRules.touched.values.contains { !$0.isEmpty }
            || floatRules.touched.values.contains { !$0.isEmpty }
            || keyLayers.touched.values.contains { !$0.isEmpty }
            || scrollGestures.touched.values.contains { !$0.isEmpty }
            || gestures.touched.values.contains { !$0.isEmpty }
            || spaceHistory.touched.values.contains { !$0.isEmpty }
            || modeCycle.touched.values.contains { !$0.isEmpty }
            || focusWrap.touched.values.contains { !$0.isEmpty }
            || tilingStart.touched.values.contains { !$0.isEmpty }
            || tilingOffHides.touched.values.contains { !$0.isEmpty }
            || tileRules.touched.values.contains { !$0.isEmpty }
            || floatAutomatically.touched.values.contains { !$0.isEmpty }
            || lensReach != fileLensReach || loadedPageMoved
    }

    /// The loaded page's gui.json layers, when the draft is that
    /// page (`keyLayerBase(page:)`) — set by the Settings draft so
    /// the rule write and the globals write read ONE base.
    public var pageKeyBase: [KeyLayer]?
    /// That page's own layers, which its profile's file is written
    /// from whole (#4302): the key table files one value per action,
    /// and a page can show more.
    public var loadedPage: LoadedKeyPage?

    /// The base layers the key table now holds: the page's shape
    /// on the loaded page, else the stored base with each touched
    /// key rebuilt.
    public var keyBase: [KeyLayer] {
        pageKeyBase
            ?? keyLayers.keyLayerBase(
                original: storedKeyBase,
                templates: keyTemplates
            )
    }
}

extension KiwiCore {
    /// The shared rules and every profile's overrides, or nil
    /// where `gui.json` does not own the base (a hand-written
    /// `init.lua` authors it, so no shared write is possible).
    /// `reading` is a profile the caller already read, taken in place
    /// of a second read of its file; `leavingOut` names a profile no
    /// write through it may reach — the Starter a Save as New left
    /// (#3644). `carrying` is the draft's table a re-read replaces: a
    /// profile it holds whose file no longer decodes stays in, so a
    /// Save that reaches it refuses instead of skipping it (#4071).
    public func ruleReachSnapshot(
        reading live: Profile? = nil,
        leavingOut: String? = nil,
        carrying previous: RuleReachSnapshot? = nil
    ) -> RuleReachSnapshot? {
        guard isGuiManaged, let sidecar = guiConfigStore.load() else {
            return nil
        }
        // One scan: a file repaired between two would be in the tables
        // as read and as carried.
        var readable: [Profile] = []
        var broken: [String] = []
        for (name, result) in profiles.scan() {
            switch result {
            case .success(let profile): readable.append(profile)
            case .failure: broken.append(name)
            }
        }
        let carried = (previous?.sources ?? []).filter { profile in
            broken.contains(profile.name)
                && !readable.contains { $0.name == profile.name }
        }
        let stored = (readable + carried).filter {
            $0.name != leavingOut
        }.map { profile in
            live.flatMap { $0.name == profile.name ? $0 : nil } ?? profile
        }
        var floats: [String: RuleListOverride] = [:]
        var tiles: [String: RuleListOverride] = [:]
        var keys: [String: KeyLayerOverride] = [:]
        var copies = keys
        var templates: [String: KeyBinding] = [:]
        let keyBase = sidecar.layers
        // The base's own rows first, so a row the save writes takes
        // the shared label and kind over any one profile's.
        RuleReachTable<String>.collectTemplates(keyBase, into: &templates)
        for profile in stored {
            floats[profile.name] = profile.floatRules
            tiles[profile.name] = profile.tileRules
            keys[profile.name] = profile.layers?.withoutCopies(of: keyBase)
            if keys[profile.name] != profile.layers {
                copies[profile.name] = profile.layers
            }
            RuleReachTable<String>.collectTemplates(
                profile.layers?.resolved(onto: keyBase) ?? keyBase,
                into: &templates
            )
        }
        var snapshot = RuleReachSnapshot(
            appRules: .appRules(
                base: sidecar.appRules,
                overrides: stored.map { ($0.name, $0.appRules) }
            ),
            titledAppRules: .titledAppRules(
                base: sidecar.titledAppRules,
                overrides: stored.map { ($0.name, $0.titledAppRules) }
            ),
            floatRules: .floatRules(
                base: sidecar.floatRules,
                overrides: stored.map { ($0.name, $0.floatRules) }
            ),
            keyLayers: .keyLayers(
                base: keyBase,
                overrides: stored.map { ($0.name, keys[$0.name]) }
            ),
            scrollGestures: .scrollGestures(
                base: sidecar.scrollGesture,
                overrides: stored.map { ($0.name, $0.scrollGesture) }
            ),
            storedScrollBase: sidecar.scrollGesture,
            gestures: .gestures(
                base: sidecar.gesture,
                overrides: stored.map { ($0.name, $0.gesture) },
                shortcutBase: sidecar.shortcutBase
            ),
            storedGestureBase: sidecar.gesture,
            gestureShortcutBase: sidecar.shortcutBase,
            spaceHistory: .spaceHistory(
                base: sidecar.spaceHistory,
                overrides: stored.map { ($0.name, $0.spaceHistory) }
            ),
            modeCycle: .modeCycle(
                base: sidecar.modeCycle,
                overrides: stored.map { ($0.name, $0.modeCycle) }
            ),
            focusWrap: .focusWrap(
                base: sidecar.focusWrap,
                overrides: stored.map { ($0.name, $0.focusWrap) }
            ),
            tilingStart: .tilingStart(
                base: appWideSettled.tilingStartGlobal,
                overrides: stored.map { ($0.name, $0.settings.tiling.start) }
            ),
            tilingOffHides: .tilingOffHides(
                base: (
                    appWideSettled.tilingOffHidesBorders,
                    appWideSettled.tilingOffHidesBars
                ),
                overrides: stored.map { ($0.name, $0.settings.tiling) }
            ),
            tileRules: .tileRules(
                base: sidecar.tileRules,
                overrides: stored.map { ($0.name, $0.tileRules) }
            ),
            floatAutomatically: .floatAutomatically(
                base: sidecar.floatAutomatically,
                overrides: stored.map { ($0.name, $0.floatAutomatically) }
            ),
            storedTileBase: sidecar.tileRules,
            storedTileOverrides: tiles,
            storedKeyBase: keyBase,
            storedKeyOverrides: keys,
            keyTemplates: templates,
            storedAppBase: sidecar.appRules,
            storedTitledAppBase: sidecar.titledAppRules,
            storedFloatBase: sidecar.floatRules,
            storedFloatOverrides: floats,
            unreadable: broken.filter { name in
                !carried.contains { $0.name == name }
            },
            lensReach: Dictionary(
                uniqueKeysWithValues: stored.map {
                    ($0.name, $0.lensReach ?? [:])
                }
            )
        )
        snapshot.sources = stored
        snapshot.fileKeyCopies = copies
        return snapshot
    }
}
