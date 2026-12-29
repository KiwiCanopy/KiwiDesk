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
        withLensReachHeld {
            if keepsLenses, !clearDeletedLensMarks() {
                values[Array(KeepJudge.lensPath.dropFirst())] = nil
            }
            guard !values.isEmpty else { return }
            setAppWide(persisting: true, retried: false) {
                $0 = $0.patched(values) ?? $0
            }
        }
        // An open lens page lists the stored lenses.
        onRulesKept()
    }

    /// Clears the "Applies to" marks of each stored lens a command
    /// deleted, ahead of the list's own write: a lens made later under
    /// that name reaches every profile. False where it did not land.
    private func clearDeletedLensMarks() -> Bool {
        let live = appWide.visionLenses.map(\.name)
        let gone = kiwiVisionStoredLenses.map(\.name).filter { stored in
            !live.contains { AppWideSettings.sameLens($0, stored) }
        }
        guard !gone.isEmpty else { return true }
        guard var snapshot = ruleReachSnapshot() else { return false }
        snapshot.deleteLenses(gone)
        guard snapshot.isEdited else { return true }
        do {
            try saveRuleReach(snapshot, origin: .outside)
            return true
        } catch {
            onLog("keep_settings: lens marks not cleared: \(error)")
            return false
        }
    }
}
