import KiwiDeskCore

/// The rows the pill owes for a stored setting changed live and
/// not saved (#2262). Core judges which leaves count and hands over
/// both sides of one reading (`KiwiCore.unsavedLiveSettings`); these
/// rows only narrate them, through the readout every other row
/// takes, and never diff against the draft's own baseline.
extension SettingsDiffRowSource {
    /// The instance discriminator of every live row.
    static let liveInstance = "live"

    /// Saved → live, one row per setting, leaving out a setting
    /// the draft itself edits: the edit is the newer act and its
    /// own row narrates it.
    static func liveRows(
        for model: SettingsModel,
        leaving edited: [SettingKey]
    ) -> [SettingsDiffRow] {
        guard let (saved, live, diff) = liveDiff(for: model) else {
            return []
        }
        let skip = Set(edited)
        guard let unsaved = model.unsavedLive else { return [] }
        let owners = leafOwners(
            unsaved,
            saved: saved,
            order: model.screenOrder
        )
        return SettingKey.summarized(
            diff.changedSettings.filter { !skip.contains($0) },
            in: live,
            apart: skip
        )
        .flatMap { key in
            SettingsValueReadout.rows(
                for: key,
                old: saved,
                new: live,
                screenOrder: model.screenOrder
            ).map { row in
                var row = row
                row.keepIDs = owners[row.id, default: []].sorted()
                row.id += "#" + liveInstance
                row.section = .live
                row.revert = .live
                return row
            }
        }
    }

    /// The settings the live rows narrate, before the draft's own
    /// edits are left out.
    static func liveKeys(for model: SettingsModel) -> [SettingKey] {
        liveDiff(for: model)?.2.changedSettings ?? []
    }

    /// Saved and live as configs, and the diff between them.
    private static func liveDiff(
        for model: SettingsModel
    ) -> (GuiConfig, GuiConfig, SettingsDraftDiff)? {
        guard let unsaved = model.unsavedLive else { return nil }
        var saved = model.cleanConfig
        saved.settings = unsaved.saved
        var live = model.cleanConfig
        live.settings = unsaved.live
        let diff = SettingsDraftDiff.between(
            config: live,
            cleanConfig: saved,
            draftLog: DraftLog()
        )
        return (saved, live, diff)
    }

    /// Which unsaved leaves each row carries, by row id: a leaf
    /// belongs to every row its own change narrates, so one key's
    /// rows (a setting per layout) keep apart.
    private static func leafOwners(
        _ unsaved: UnsavedLiveSettings,
        saved: GuiConfig,
        order: ScreenOrder
    ) -> [String: [String]] {
        var owners: [String: [String]] = [:]
        for (id, settings) in unsaved.leaves {
            var one = saved
            one.settings = settings
            let keys = SettingsDraftDiff.between(
                config: one,
                cleanConfig: saved,
                draftLog: DraftLog()
            ).changedSettings
            // A leaf also belongs to its group's folded row.
            for key in keys + keys.compactMap(\.summaryMaster) {
                for row in SettingsValueReadout.rows(
                    for: key,
                    old: saved,
                    new: one,
                    screenOrder: order
                ) {
                    owners[row.id, default: []].append(id)
                }
            }
        }
        return owners
    }
}

extension SettingsModel {
    /// Keeps a live row's leaves into the live profile through
    /// Core's keep (#2368), then asks Core again; the write moves
    /// an open draft's baseline through `adoptLiveWrite`.
    /// Leaves it could not write stay listed with their reason in
    /// `liveKeepRefusals`.
    @discardableResult
    func keepLive(_ ids: [String]) -> LiveKeepOutcome? {
        guard target == .live, !ids.isEmpty else { return nil }
        let outcome = core.keepUnsavedLive(ids)
        refreshUnsavedLive()
        liveKeepRefusals = outcome.refused
        return outcome
    }

    /// Puts a live row's leaves back to their stored values through
    /// Core's revert (#2411), a user act (#804), then asks Core
    /// again. A revert writes no file, so the draft takes it as
    /// `adoptLiveWrite` takes a session-only write: a clean draft
    /// re-reads, a dirty one's unedited leaves follow (#3098), its
    /// Save laying only its own edits over live.
    @discardableResult
    func revertLive(_ ids: [String]) -> LiveRevertOutcome? {
        guard target == .live, !ids.isEmpty else { return nil }
        let outcome = core.withUserMotion { core.revertUnsavedLive(ids) }
        if !isDirty { reload() }
        liveSettingsMoved()
        return outcome
    }

    /// The save pill's Revert (#2411): every live row back to its
    /// stored value, then the draft discarded. Drift is left alone
    /// by ruling, since re-applying the profile would end a
    /// standing temporary layout (#1179).
    func revertAll() {
        if let leaves = unsavedLive?.leaves.keys, target == .live {
            core.withUserMotion {
                core.revertUnsavedLive(leaves.sorted())
            }
        }
        let was = nav.openRow
        revertingUnderOpenSpace { revert() }
        // Here and not in the reload, which others run too (#4152).
        if was?.id != nav.openRow?.id || was?.well?.id != nav.luaWell?.id {
            dropClickedFocus()
        }
    }

    /// Asks Core again — the one writer of `unsavedLive` and
    /// `liveUnsaved`. Owed wherever the live settings or the
    /// draft's baseline can have moved: the seed, a window-key
    /// return, an outside write the draft adopts; where the live
    /// settings moved, through `liveSettingsMoved` (#3098). Only the live
    /// target lists live rows: a stored profile is another file.
    /// A Keep's refusal stays while its leaf is still unsaved, so an
    /// unrelated live change keeps the reason beside its row.
    func refreshUnsavedLive() {
        unsavedLive =
            target == .live && !editingLua
            ? core.unsavedLiveSettings() : nil
        let unsaved = unsavedLive?.leaves ?? [:]
        liveKeepRefusals = liveKeepRefusals.filter {
            unsaved[$0.key] != nil
        }
        liveUnsaved = !SettingsDiffRowSource.liveRows(
            for: self,
            leaving: []
        ).isEmpty
    }
}
