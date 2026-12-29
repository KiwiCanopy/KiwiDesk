import KiwiDeskCore

/// Which stored rule a page row is (#4419): a Space rule or a gesture
/// under another key is the one it was opened as, and the Save moves it
/// for the profiles ticked by then.
extension SettingsModel {
    /// The stored rule `row` is, nil for one the draft added.
    func storedRule(of row: ReachSubject) -> ReachSubject? {
        if let origin = reachEdits.origins[row] { return origin }
        return isStored(row) && !isForeign(row) ? row : nil
    }

    /// Whether the files have a rule on `row`'s key that is not `row`:
    /// one another row is, or one that was trashed.
    func isForeign(_ row: ReachSubject) -> Bool {
        reachEdits.origins.values.contains(row)
            || reachEdits.origins[row] != nil && isStored(row)
            || reachEdits.removal[row.family]?[row.key] != nil
                && pageHolds(row) && !isAgain(row)
    }

    /// Whether `row` is a trashed rule added back as it was: the stored
    /// rule again, its trash waiting for another value (#4419).
    func isAgain(_ row: ReachSubject) -> Bool {
        guard reachEdits.origins[row] == nil,
            !reachEdits.origins.values.contains(row),
            let stored = layeredReach, let editing = reachProfile
        else { return false }
        // A rename since says nothing of the value (#4441).
        let renames = renameReach
        switch row.family {
        case .space, .titledSpace:
            let page = pageSpace(row)
            let had = stored.spaceRule(row, for: editing)
            return page != nil
                && (page == had
                    || renames.explains(had, page, at: row.place))
        case .gesture:
            let page = pageGesture(row.key)
            let had = stored.gestures.resolved(row.key, for: editing)
            return page != nil
                && (page == had || renames.explains(had, page, at: row.key))
        default: return false
        }
    }

    /// A tick or a move on a rule added back as it was answers for the
    /// stored rule, so its trash goes.
    func settleAgain(_ row: ReachSubject) {
        guard row.family.canMove, isAgain(row) else { return }
        reachEdits.removal[row.family]?[row.key] = nil
    }

    /// The draft's edits less each trash that waits (`isAgain`), a
    /// carried reach as it is without a rename.
    var storedEdits: RuleReachEdits {
        var edits = reachEdits
        for (family, removals) in edits.removal where family.canMove {
            edits.removal[family] = removals.filter {
                !isAgain(ReachSubject(family: family, key: $0.key))
            }
        }
        return edits
    }

    /// `storedEdits` with each reach as `picked` reads it.
    var standingEdits: RuleReachEdits {
        var edits = storedEdits
        for (family, picks) in edits.reach where family.canMove {
            for (key, pick) in picks {
                edits.reach[family]?[key]?.reach = settled(
                    pick,
                    of: ReachSubject(family: family, key: key)
                )
            }
        }
        return edits
    }

    /// Whether the page's profile has a stored rule on `row`'s key.
    func isStored(_ row: ReachSubject) -> Bool {
        guard let editing = reachProfile else { return false }
        return layeredReach?.holds(row, for: editing) == true
    }

    /// `row` goes off the page. Its stored rule, on another key, goes
    /// as far as `removal` says; a rule of the draft's own has none.
    func leave(_ row: ReachSubject, _ removal: RuleRemoval) {
        let origin = reachEdits.origins.removeValue(forKey: row) ?? nil
        reachEdits.reach[row.family]?[row.key] = nil
        guard let origin else { return }
        reachEdits.removal[origin.family, default: [:]][origin.key] = removal
    }

    /// `stored` is on its own key again, so the rows that were it are
    /// the draft's own, as far as they read by now; returns them.
    @discardableResult
    func putBack(_ stored: ReachSubject) -> [ReachSubject] {
        let rows = reachEdits.origins.filter { $0.value == stored }.map(\.key)
        for row in rows {
            if pageHolds(row) { holdReach(row) }
            reachEdits.origins[row] = isStored(row) ? .some(nil) : nil
        }
        return rows
    }

    /// Files the reach a moved `row` reads now, before its ↺ takes away
    /// the page's row or the origin a rename is read from (#4441).
    func holdReach(_ row: ReachSubject) {
        guard reachEdits.origins[row] != nil,
            let reach = picked(row) ?? renamedReach(row)?.reach
        else { return }
        reachEdits.reach[row.family, default: [:]][row.key] =
            ReachPick(reach: reach)
    }

    /// Drops what the draft holds on how far `family`'s rules reach, or
    /// one subject's, as its ↺ put the rules back.
    func forgetReach(_ family: RuleFamily, _ subject: String? = nil) {
        let isBack = { (row: ReachSubject) in
            row.family == family && (subject ?? row.key) == row.key
        }
        for case let stored? in reachEdits.origins.values
        where isBack(stored) {
            putBack(stored)
        }
        // A new row that went back leaves its old rule gone, for the
        // profiles ticked on it.
        for row in reachEdits.origins.keys.filter(isBack) {
            let ticked = picked(row) ?? renamedReach(row)?.reach
            leave(row, named(.everywhere, ticked: ticked))
        }
        if let subject {
            reachEdits.reach[family]?[subject] = nil
            reachEdits.removal[family]?[subject] = nil
        } else {
            reachEdits.reach[family] = nil
            reachEdits.removal[family] = nil
        }
    }

    /// Whether the page has a rule on `subject`'s key.
    func pageHolds(_ subject: ReachSubject) -> Bool {
        let holds = { subject.family.key($0) == subject.key }
        switch subject.family {
        case .space: return config.appRules.keys.contains(where: holds)
        case .titledSpace:
            return config.titledAppRules.keys.contains(where: holds)
        case .gesture:
            // Seeds too: a row equal to one is stored as no entry.
            return RuleReachTable<GestureAction>.gestureSeedsUnder(
                config.gesture,
                shortcutBase: config.shortcutBase
            )[subject.key] != nil
        default: return false
        }
    }
}

extension RuleFamily {
    /// Whether a row of the family can move to another key. One that
    /// starts to joins every switch over the three (#4419).
    var canMove: Bool {
        switch self {
        case .space, .titledSpace, .gesture: true
        case .float, .key, .scroll, .history, .wrap, .cycle, .tile,
            .autoFloat, .tilingStart, .tilingOffHides:
            false
        }
    }
}
