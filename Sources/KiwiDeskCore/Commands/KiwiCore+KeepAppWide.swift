import Foundation

/// `keep_settings` for the app-wide values (#4461 ▸ Ruling 4): the
/// named leaves alone reach `gui.json`, through the writer a General
/// row uses; another session change stays unkept.
extension KiwiCore {
    /// Writes `leaves` as `judge` read them live. A write that did not
    /// land shows as the re-judge finding the leaf not stored.
    func keepAppWide(_ leaves: [TouchedLeaf], judge: KeepJudge) {
        var values: [[String]: JSONValue?] = [:]
        var keepsLenses = false
        for path in leaves.compactMap({ KeepPointer.path($0.id) }) {
            values.updateValue(
                KeepPointer.value(at: path, in: judge.live),
                forKey: Array(path.dropFirst())
            )
            if path == KeepJudge.lensPath { keepsLenses = true }
        }
        guard appWideSettled.patched(values) != nil else {
            onLog("keep_settings: app-wide values do not decode")
            return
        }
        var landed = false
        withLensReachHeld {
            let marks = keepsLenses ? clearDeletedLensMarks() : .untouched
            if case .failed = marks {
                values[Array(KeepJudge.lensPath.dropFirst())] = nil
                keepsLenses = false
            }
            guard !values.isEmpty else { return }
            landed = setAppWide(persisting: true, retried: false) {
                $0 = $0.patched(values) ?? $0
            }
            if !landed { restoreLensMarks(marks) }
        }
        // An open lens page takes the stored lenses.
        if keepsLenses, landed { onRulesKept() }
    }

    /// The stored lenses a command deleted from the live list.
    private var deletedLenses: [String] {
        let live = appWide.visionLenses.map(\.name)
        return kiwiVisionStoredLenses.map(\.name).filter { stored in
            !live.contains { AppWideSettings.sameLens($0, stored) }
        }
    }

    /// Whether clearing the deleted lenses' marks would write a
    /// profile a newer build wrote.
    func deletedLensMarksAreNewer() -> Bool {
        let gone = deletedLenses
        guard !gone.isEmpty, let before = ruleReachSnapshot() else {
            return false
        }
        var after = before
        after.deleteLenses(gone)
        return before.lensReach.contains { profile, marks in
            marks != after.lensReach[profile]
                && profileWriteLatch(profile) != nil
        }
    }

    /// What clearing a deleted lens's marks did.
    private enum LensMarks {
        case untouched
        /// The marks as the files held them.
        case cleared([String: [String: Bool]])
        case failed
    }

    /// Clears the "Applies to" marks of each lens a command deleted,
    /// ahead of the list's own write: a lens made later under that name
    /// reaches every profile, and a keep that stops between the two is
    /// finished by the next.
    private func clearDeletedLensMarks() -> LensMarks {
        let gone = deletedLenses
        guard !gone.isEmpty else { return .untouched }
        guard var snapshot = ruleReachSnapshot() else { return .failed }
        let before = snapshot.lensReach
        snapshot.deleteLenses(gone)
        guard snapshot.isEdited else { return .untouched }
        do {
            try saveRuleReach(snapshot, origin: .outside)
            return .cleared(before)
        } catch {
            onLog("keep_settings: lens marks not cleared: \(error)")
            restoreLensMarks(.cleared(before))
            return .failed
        }
    }

    /// Puts the marks back where the lens list did not land: without
    /// them the lens would reach every profile.
    private func restoreLensMarks(_ marks: LensMarks) {
        guard case .cleared(let before) = marks,
            var snapshot = ruleReachSnapshot()
        else { return }
        snapshot.lensReach = before
        guard snapshot.isEdited else { return }
        do {
            try saveRuleReach(snapshot, origin: .outside)
        } catch {
            onLog("keep_settings: lens marks not restored: \(error)")
        }
    }
}
