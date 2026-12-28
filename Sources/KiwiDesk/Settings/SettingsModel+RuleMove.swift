import KiwiDeskCore

/// A draft's moved rows (#4419): a Space rule or a gesture under
/// another key is the stored rule it was opened as, and the Save moves
/// it for the profiles ticked by then.
struct RuleMoves {
    /// The draft's picks, each moved row's reach filled in: it is read
    /// before the release, which may take a key it is judged by.
    var picks: [RuleFamily: [String: RuleReach]]
    /// The stored keys the moves gave up.
    var released: [RuleFamily: Set<String>] = [:]
    /// The profiles each new key passes by.
    var kept: [ReachSubject: Set<String>] = [:]
}

extension SettingsModel {
    /// Takes every moved row's stored rule out of `snapshot`, all of
    /// them ahead of the first encode: two rows may swap their keys.
    func releaseMoved(
        in snapshot: inout RuleReachSnapshot,
        editing: String
    ) -> RuleMoves {
        var moves = RuleMoves(picks: reachEdits.reach)
        let origins = reachEdits.origins.filter { row, origin in
            pageHolds(row) && snapshot.holds(origin, for: editing)
        }
        guard !origins.isEmpty else { return moves }
        moves.picks[.gesture] = gesturePicks(
            moves.picks[.gesture] ?? [:],
            over: snapshot,
            editing: editing
        )
        for row in origins.keys
        where moves.picks[row.family]?[row.key] == nil {
            moves.picks[row.family, default: [:]][row.key] =
                storedDefault(row.family, row.key)
        }
        for (row, origin) in origins {
            guard let reach = moves.picks[row.family]?[row.key]
            else { continue }
            moves.released[origin.family, default: []].insert(origin.key)
            moves.kept[row] = snapshot.release(
                origin,
                reach: reach,
                editing: editing
            )
        }
        return moves
    }

    /// The gesture picks as the encode takes them, over `snapshot`.
    func gesturePicks(
        _ picks: [String: RuleReach],
        over snapshot: RuleReachSnapshot,
        editing: String
    ) -> [String: RuleReach] {
        LayerGesturePicks.scoped(
            picks,
            page: gestureEncodeCurrent(
                config.gesture,
                snapshot.gestures,
                editing
            ),
            layers: snapshot.layerTable,
            gestures: snapshot.gestures,
            editing: editing,
            isLoaded: reachIsLoaded
        )
    }

    /// Records that `row` was moved to `target`, keeping the stored
    /// rule the first move left; a row back on its own key was never
    /// moved, and one the draft added has no stored rule.
    func carryOrigin(from row: ReachSubject, to target: ReachSubject) {
        let stored = reachEdits.origins.removeValue(forKey: row)
        let isRow =
            !reachEdits.origins.values.contains(row)
            && reachProfile.map {
                layeredReach?.holds(row, for: $0) == true
            } == true
        guard let origin = stored ?? (isRow ? row : nil), origin != target
        else { return }
        reachEdits.origins[target] = origin
    }

    /// Drops what the draft holds on how far `family`'s rules reach, or
    /// one subject's, as its ↺ put the rules back.
    func forgetReach(_ family: RuleFamily, _ subject: String? = nil) {
        var edits = reachEdits
        for (row, origin) in edits.origins {
            let isRow =
                row.family == family && (subject.map { $0 == row.key } ?? true)
            let isOrigin =
                origin.family == family
                && (subject.map { $0 == origin.key } ?? true)
            guard isRow || isOrigin else { continue }
            edits.origins[row] = nil
            // The new row alone went back, so its old rule is still
            // gone, for the profiles ticked on it.
            if isRow, !pageHolds(origin) {
                edits.removal[origin.family, default: [:]][origin.key] =
                    named(
                        .everywhere,
                        ticked: edits.reach[row.family]?[row.key]
                    )
            }
        }
        if let subject {
            edits.reach[family]?[subject] = nil
            edits.removal[family]?[subject] = nil
        } else {
            edits.reach[family] = nil
            edits.removal[family] = nil
        }
        reachEdits = edits
    }

    /// Whether the page has a rule on `subject`'s key.
    private func pageHolds(_ subject: ReachSubject) -> Bool {
        let holds = { subject.family.key($0) == subject.key }
        switch subject.family {
        case .space: return config.appRules.keys.contains(where: holds)
        case .titledSpace:
            return config.titledAppRules.keys.contains(where: holds)
        case .gesture:
            return LayerGestureKey(spelling: subject.key).map {
                config.gesture[$0.layer][$0.key]?.action != nil
            } == true
        default: return false
        }
    }
}

/// The three families whose rows can move to another key.
extension RuleReachSnapshot {
    func holds(_ subject: ReachSubject, for profile: String) -> Bool {
        let key = subject.key
        return switch subject.family {
        case .space: appRules.resolved(key, for: profile) != nil
        case .titledSpace: titledAppRules.resolved(key, for: profile) != nil
        case .gesture: gestures.resolved(key, for: profile) != nil
        default: false
        }
    }

    fileprivate mutating func release(
        _ subject: ReachSubject,
        reach: RuleReach,
        editing: String
    ) -> Set<String> {
        let key = subject.key
        return switch subject.family {
        case .space:
            appRules.release(key, reach: reach, editing: editing)
        case .titledSpace:
            titledAppRules.release(key, reach: reach, editing: editing)
        case .gesture:
            gestures.release(key, reach: reach, editing: editing)
        default: []
        }
    }

    /// Gives each profile a move passed by what it had on the new key
    /// in `before`, the snapshot between the release and the encode.
    mutating func keepPassedBy(_ moves: RuleMoves, before: Self) {
        for (row, profiles) in moves.kept {
            let key = row.key
            for name in profiles {
                switch row.family {
                case .space:
                    appRules.keep(
                        key,
                        for: name,
                        at: before.appRules.resolved(key, for: name)
                    )
                case .titledSpace:
                    titledAppRules.keep(
                        key,
                        for: name,
                        at: before.titledAppRules.resolved(key, for: name)
                    )
                case .gesture:
                    gestures.keep(
                        key,
                        for: name,
                        at: before.gestures.resolved(key, for: name)
                    )
                default: break
                }
            }
        }
    }
}
