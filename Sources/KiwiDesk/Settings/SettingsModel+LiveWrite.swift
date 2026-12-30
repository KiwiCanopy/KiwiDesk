import KiwiDeskCore

/// A write of the live profile from outside Settings, which Core
/// announces through `onLiveProfileWritten` — the tour's look
/// (#1720), a bar menu's row (#1518), a Space added to or removed
/// from the profile by the bar's Delete, `create_space` /
/// `delete_space` with `profile`, or Settings ▸ Spaces' own add
/// button (#1790), and an AI app's `keep_settings` (#1685).
/// profiles-writes.md rules the draft policy.
extension SettingsModel {
    /// A clean draft re-reads. A dirty one takes a `persisted`
    /// edit on both sides of its diff, so the change is neither
    /// lost at the next Save nor counted as the user's — and on a
    /// leaf the draft had itself staged, the write, the newer act,
    /// wins — and an edit no file took, which lasts the session as
    /// the tour's does, as any live change: on its unedited leaves
    /// (`followLive`). A stored profile's draft is another file,
    /// which the write did not reach.
    func adoptLiveWrite(_ edit: LiveProfileEdit, persisted: Bool) {
        guard target == .live else { return }
        guard isDirty else {
            reload()
            return
        }
        guard persisted else {
            // A session-only write is a live change like a verb's
            // (#2262): the rows re-read it, and the draft's unedited
            // leaves follow it (#3098).
            liveSettingsMoved()
            return
        }
        suppressDirty = true
        config.apply(
            edit.inNames(
                spaces: draftLog.spaces.names,
                lineups: draftLog.lineups.names
            )
        )
        cleanConfig.apply(edit)
        // An unedited start value encodes from the stored table, which
        // this write may have moved (#4381).
        rereadRuleReach()
        suppressDirty = false
        recomputeDirty()
        // A keep or a menu row may have saved a live row (#2262).
        refreshUnsavedLive()
    }

    /// A gone Space's shortcuts and gestures left the base and
    /// every profile (#1827, #3870), so a draft of ANY target takes
    /// it: a clean one re-reads, a dirty one drops the rows and
    /// gesture runs on both sides of its diff and re-reads the
    /// stored tables its Save diffs against, or that Save would
    /// write them back.
    func adoptShortcutDrop(_ spaces: Set<SpaceID>) {
        guard isDirty else {
            reload()
            return
        }
        suppressDirty = true
        draftLog.renames.drop(naming: spaces)
        config.layers = config.layers.removingRows(naming: spaces).layers
        cleanConfig.layers =
            cleanConfig.layers.removingRows(naming: spaces).layers
        // The resolved maps lie over the seeds alone, so a dropped
        // run reads as Core's files resolve it (#3870).
        config.gesture = config.gesture.removingRuns(
            naming: spaces,
            over: config.shortcutBase
        )
        cleanConfig.gesture = cleanConfig.gesture.removingRuns(
            naming: spaces,
            over: cleanConfig.shortcutBase
        )
        if profileEditingBaseLayers != nil {
            profileEditingBaseLayers = core.baseKeyLayers()
        }
        rereadRuleReach()
        suppressDirty = false
        recomputeDirty()
    }

    /// A top-up appended rows to the base layer, which every
    /// profile inherits, so a draft of ANY target takes them: a
    /// clean one re-reads, a dirty one adds the rows on both sides
    /// of its diff, or its Save would drop them.
    func adoptShortcutAdd(_ rows: [KeyBinding]) {
        guard isDirty else {
            reload()
            return
        }
        suppressDirty = true
        let names = pageNames.keys
        // A staged base (#2460): the draft's copy of a new row takes
        // it, so Save writes one ladder.
        Self.appendToDefault(
            rows.map { row in
                var row = config.shortcutBase.rebased(row)
                row.lua = names.renamed(row.lua)
                return row
            },
            in: &config.layers
        )
        Self.appendToDefault(rows, in: &cleanConfig.layers)
        if profileEditingBaseLayers != nil {
            profileEditingBaseLayers = core.baseKeyLayers()
        }
        rereadRuleReach()
        suppressDirty = false
        recomputeDirty()
    }

    /// An AI app's keep wrote rules (#1685 ▸ Ruling 6c), or setup a
    /// shortcut (#3952) — the shared base or a profile's own — so a
    /// draft of ANY target re-reads the stored tables its Save diffs
    /// against: a clean draft re-reads whole, and a dirty one takes
    /// each rule the keep changed on its page on both sides of its
    /// diff, the newer act winning, as `adoptLiveWrite` does — or its
    /// Save would encode the old rule back over the keep.
    func adoptRuleKeep() {
        guard isDirty else {
            reload()
            return
        }
        suppressDirty = true
        let before = ruleReachStored
        rereadRuleReach()
        if let page = reachPage, let stored = ruleReachStored {
            let old = cleanConfig
            Self.takeKeptRules(
                stored,
                page: page,
                over: old,
                names: pageNames.rules.spaces,
                into: &config
            )
            Self.takeKeptRules(
                stored,
                page: page,
                over: old,
                names: [:],
                into: &cleanConfig
            )
        }
        if let before, let stored = ruleReachStored {
            // With no profile loaded the page draws the base alone,
            // which a name no profile has resolves to.
            let moved = Self.movedShortcuts(
                before,
                stored,
                page: reachPage ?? ""
            )
            let page = stored.storedKeyLayers(for: reachPage ?? "")
            let opened = cleanConfig.layers
            // Matched under the files' names, which the draft may have
            // renamed (#4477).
            let renames = draftLog.renames
            let drafted = renames.inFileNames(config.layers)
            var layers = drafted
            Self.takeShortcuts(
                moved,
                page: page,
                opened: opened,
                drafted: drafted,
                into: &layers
            )
            config.layers = renames.inPageNames(
                layers,
                of: config.layers,
                names: pageNames.keys
            )
            Self.takeShortcuts(
                moved,
                page: page,
                opened: opened,
                drafted: drafted,
                into: &cleanConfig.layers
            )
        }
        if profileEditingBaseLayers != nil {
            profileEditingBaseLayers = core.baseKeyLayers()
        }
        suppressDirty = false
        recomputeDirty()
    }

    /// The draft's renames, the files' name → the page's, for text from
    /// the files (#4477). Rules that landed alone have newer names there.
    private var pageNames: (rules: PageRenames, keys: PageRenames) {
        let stored = Set(cleanConfig.spaces)
        let spaces = draftLog.spaces.names.filter { stored.contains($0.key) }
        return (
            PageRenames(
                spaces: draftLog.renames.spacesSinceLanding ?? spaces
            ),
            PageRenames(spaces: spaces, lineups: lineupRenames.names)
        )
    }

    /// Lays `page`'s rules as the files hold them now over `config`
    /// wherever they differ from `old`, the draft's last read; `names`
    /// are the Spaces `config` calls otherwise than the files.
    static func takeKeptRules(
        _ stored: RuleReachSnapshot,
        page: String,
        over old: GuiConfig,
        names: [SpaceID: SpaceID],
        into config: inout GuiConfig
    ) {
        let apps = stored.appRules.resolved(for: page)
        for app in Set(old.appRules.keys).union(apps.keys)
        where old.appRules[app] != apps[app] {
            config.appRules[app] = apps[app].map { names[$0] ?? $0 }
        }
        let titled = stored.titledAppRules.resolved(for: page)
        for rule in Set(old.titledAppRules.keys).union(titled.keys)
        where old.titledAppRules[rule] != titled[rule] {
            config.titledAppRules[rule] = titled[rule].map {
                names[$0] ?? $0
            }
        }
        let was = Set(old.floatRules.map(AppTitleRule.normalizedRule))
        let now = Set(stored.floatRules.resolved(for: page).values.joined())
        let gone = was.subtracting(now)
        var floats = config.floatRules.filter {
            !gone.contains(AppTitleRule.normalizedRule($0))
        }
        floats += now.subtracting(was)
            .subtracting(floats.map(AppTitleRule.normalizedRule)).sorted()
        config.floatRules = floats
        let auto =
            stored.floatAutomatically.resolved(
                RuleReachTable<Bool>.floatAutomaticallyKey,
                for: page
            ) ?? stored.floatAutomatically.floatAutomaticallyBase
        if auto != old.floatAutomatically {
            config.floatAutomatically = auto
        }
        let wrap =
            stored.focusWrap.resolved(
                RuleReachTable<FocusWrap>.focusWrapKey,
                for: page
            ) ?? stored.focusWrap.focusWrapBase
        if wrap != old.focusWrap { config.focusWrap = wrap }
    }

    /// Appends `rows` to the default layer, skipping a row whose
    /// action that layer already runs.
    private static func appendToDefault(
        _ rows: [KeyBinding],
        in layers: inout [KeyLayer]
    ) {
        guard let index = layers.firstIndex(where: { $0.isDefault }) else {
            return
        }
        let bound = Set(layers[index].bindings.map(\.lua))
        layers[index].bindings.append(
            contentsOf: rows.filter { !bound.contains($0.lua) }
        )
    }
}
