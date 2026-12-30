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
        // A staged base (#2460): the draft's copy of a new row takes
        // it, so Save writes one ladder.
        Self.appendToDefault(
            rows.map {
                draftLog.renames.take(config.shortcutBase.rebased($0))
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
        // With no profile loaded the page draws the shared values alone,
        // which a name no profile has resolves to.
        let page = reachPage ?? ""
        if let stored = ruleReachStored {
            let old = cleanConfig
            var none = RenameRecord()
            Self.takeKeptRules(
                stored,
                page: page,
                over: old,
                renames: &draftLog.renames,
                into: &config
            )
            Self.takeKeptRules(
                stored,
                page: page,
                over: old,
                renames: &none,
                into: &cleanConfig
            )
        }
        if let before, let stored = ruleReachStored {
            let moved = Self.movedShortcuts(before, stored, page: page)
            let filed = stored.storedKeyLayers(for: page)
            let opened = cleanConfig.layers
            // Matched under the files' names, which the draft may have
            // renamed (#4477).
            var renames = draftLog.renames
            let mine = followingDrops(moved, &renames)
            let drafted = renames.inFileNames(config.layers)
            var layers = drafted
            Self.takeShortcuts(
                mine,
                page: filed,
                opened: opened,
                drafted: drafted,
                typing: nav.luaWell?.id,
                into: &layers
            )
            layers = renames.inPageNames(layers, of: config.layers)
            layers = renames.freeing(layers, from: config)
            draftLog.renames = renames
            config.layers = layers
            Self.takeShortcuts(
                moved,
                page: filed,
                opened: opened,
                drafted: drafted,
                into: &cleanConfig.layers
            )
            if !moved.isEmpty { fileShortcuts() }
        }
        if profileEditingBaseLayers != nil {
            profileEditingBaseLayers = core.baseKeyLayers()
        }
        suppressDirty = false
        recomputeDirty()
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
