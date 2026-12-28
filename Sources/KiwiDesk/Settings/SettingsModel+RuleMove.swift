import KiwiDeskCore

/// Which stored rule a page row is (#4419): a Space rule or a gesture
/// under another key is the one it was opened as, and the Save moves it
/// for the profiles ticked by then.
extension SettingsModel {
    /// The stored rule `row` is, nil for one the draft added.
    func storedRule(of row: ReachSubject) -> ReachSubject? {
        if let origin = reachEdits.origins[row] { return origin }
        return isStored(row) && !isClaimed(row)
            && reachEdits.removal[row.family]?[row.key] == nil ? row : nil
    }

    /// Whether the files have a rule on `row`'s key that is not `row`.
    func isForeign(_ row: ReachSubject) -> Bool {
        isClaimed(row) || reachEdits.origins[row] != nil && isStored(row)
    }

    /// Whether the page's profile has a stored rule on `row`'s key.
    func isStored(_ row: ReachSubject) -> Bool {
        guard let editing = reachProfile else { return false }
        return layeredReach?.holds(row, for: editing) == true
    }

    /// Whether another row is the stored rule on `row`'s key.
    private func isClaimed(_ row: ReachSubject) -> Bool {
        reachEdits.origins.values.contains(row)
    }

    /// `row` goes off the page. Its stored rule, on another key, goes
    /// as far as `removal` says; a rule of the draft's own has none.
    func leave(_ row: ReachSubject, _ removal: RuleRemoval) {
        let origin = reachEdits.origins.removeValue(forKey: row) ?? nil
        reachEdits.reach[row.family]?[row.key] = nil
        guard let origin else { return }
        reachEdits.removal[origin.family, default: [:]][origin.key] = removal
        // The row the page has there now is not the one that went.
        if reachEdits.origins[origin] == nil, pageHolds(origin) {
            reachEdits.origins[origin] = .some(nil)
        }
    }

    /// `stored` is on its own key again, so the rows that were it are
    /// the draft's own; returns them.
    @discardableResult
    func putBack(_ stored: ReachSubject) -> [ReachSubject] {
        let rows = reachEdits.origins.filter { $0.value == stored }.map(\.key)
        for row in rows {
            reachEdits.origins[row] = isStored(row) ? .some(nil) : nil
        }
        return rows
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
            let ticked = reachEdits.reach[row.family]?[row.key]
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
