import Foundation

/// `keep_settings` for what a profile may own (`KeepFamily`, #4461) and
/// the tiling toggle's shared values: the leaves a change report named,
/// written through the App Rules page's own door, `saveRuleReach`, and
/// moving nothing live (#1685 ▸ Ruling 6c).
extension KiwiCore {
    /// Whether a leaf is one this door writes.
    static func isRuleLeaf(_ leaf: TouchedLeaf) -> Bool {
        KeepPointer.path(leaf.id).map(isRulePath) ?? false
    }

    static func isRulePath(_ path: [String]) -> Bool {
        KeepFamily.leaf(at: path) != nil || KeepTilingBase(path: path) != nil
    }

    /// Writes `leaves` as `judge` read them live; answers every
    /// profile whose resolved value the write changed. A refused write
    /// shows as the re-judge finding the leaf not stored.
    func keepRules(_ leaves: [TouchedLeaf], judge: KeepJudge) -> [String] {
        guard var snapshot = ruleReachSnapshot() else { return [] }
        let page = profiles.currentName
        let before = snapshot
        let named = leaves.compactMap { KeepPointer.path($0.id) }
        let paths = named + judge.unsettled(by: named)
        var edits: [String: (family: KeepFamily, edits: [KeepEdit])] = [:]
        for path in paths {
            guard let (family, edit) = judge.edit(of: path) else { continue }
            edits[family.root, default: (family, [])].edits.append(edit)
        }
        for (family, edits) in edits.values {
            // The shared value first: a profile's own one is written
            // against it.
            let shared = edits.filter { $0.place == .shared }
            family.write(&snapshot, shared, page)
            family.write(
                &snapshot,
                edits.filter { $0.place != .shared },
                page
            )
        }
        let tiling = paths.compactMap(KeepTilingBase.init(path:))
        for base in tiling {
            let path = KeepTilingBase.group + [base.rawValue]
            if let on = KeepPointer.value(at: path, in: judge.live)?.boolValue
            {
                base.write(on, into: &snapshot)
            }
        }
        // A base settled by a write that failed is no edit of the
        // snapshot, which reads the ledger: write what it owes.
        let bases = [snapshot.tilingStart, snapshot.tilingOffHides]
        if !tiling.isEmpty,
            bases.allSatisfy(\.baseTouched.isEmpty)
        {
            setAppWide(persisting: true, retried: false) { _ in }
        }
        do {
            try saveRuleReach(snapshot, origin: .outside)
        } catch {
            onLog("keep_settings: rule write failed: \(error)")
            return []
        }
        var reached: Set<String> = []
        for (family, edits) in edits.values {
            reached.formUnion(family.reached(before, snapshot, edits))
        }
        for base in tiling {
            reached.formUnion(base.reached(from: before, to: snapshot))
        }
        return reached.sorted()
    }
}
