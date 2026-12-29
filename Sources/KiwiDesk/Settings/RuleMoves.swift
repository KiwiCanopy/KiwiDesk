import KiwiDeskCore

/// What a draft's moved rows leave the encode (#4419).
struct RuleMoves {
    /// The draft's picks, with the reach of each row on a key that was
    /// another rule's filled in: the release may take what it is read
    /// from.
    var picks: [RuleFamily: [String: RuleReach]]
    /// The trashes that stand, one that waits left out (`isAgain`).
    var removals: [RuleFamily: [String: RuleRemoval]]
    /// The profiles each new key passes by.
    var kept: [ReachSubject: Set<String>] = [:]
}

extension SettingsModel {
    /// Takes out of `snapshot` every stored rule whose key the page
    /// gives another row or none, all of them ahead of the first
    /// encode: two rows may swap their keys.
    func releaseMoved(
        in snapshot: inout RuleReachSnapshot,
        editing: String
    ) -> RuleMoves {
        var moves = RuleMoves(
            picks: reachEdits.reach,
            removals: standingEdits.removal
        )
        var rows = reachEdits.origins.filter { pageHolds($0.key) }
        for (family, removals) in moves.removals {
            for key in removals.keys {
                let row = ReachSubject(family: family, key: key)
                if rows[row] == nil, pageHolds(row) {
                    rows[row] = .some(nil)
                }
            }
        }
        guard !rows.isEmpty else { return moves }
        moves.picks[.gesture] = gesturePicks(
            moves.picks[.gesture] ?? [:],
            over: snapshot,
            editing: editing
        )
        let opened = snapshot
        let renames = renameReach
        var released: Set<ReachSubject> = []
        var reaches: [(ReachSubject, ReachSubject, RuleReach)] = []
        for (row, origin) in rows {
            guard let origin, snapshot.holds(origin, for: editing) else {
                continue
            }
            let reach =
                moves.picks[row.family]?[row.key]
                ?? renamed(
                    storedDefault(row.family, row.key) ?? .listed([editing]),
                    from: origin,
                    to: row,
                    by: renames
                )
            moves.picks[row.family, default: [:]][row.key] = reach
            reaches.append((row, origin, reach))
            released.insert(origin)
        }
        // The encode reads a page with a rule on the key as an edit of
        // the one removed.
        for row in rows.keys {
            guard let removal = moves.removals[row.family]?[row.key]
            else { continue }
            snapshot.remove(row, removal, editing: editing)
            released.insert(row)
        }
        for (row, origin, reach) in reaches {
            moves.kept[row] = snapshot.release(
                origin,
                reach: reach,
                editing: editing
            )
        }
        for row in released where pageHolds(row) {
            let names = snapshot.appRules.profiles
            // A new rule starts on this page alone while another
            // profile still has the old one.
            let isLeft = names.contains { snapshot.holds(row, for: $0) }
            let start: RuleReach =
                isLeft || !reachIsLoaded
                ? .listed([editing]) : .shared(joining: [])
            let pick = moves.picks[row.family]?[row.key] ?? start
            guard case .shared(let joining) = pick else {
                moves.picks[row.family, default: [:]][row.key] = pick
                continue
            }
            // Whoever lost the old rule here gets a shared one.
            let lost = names.filter {
                opened.holds(row, for: $0) && !snapshot.holds(row, for: $0)
            }
            moves.picks[row.family, default: [:]][row.key] =
                .shared(joining: joining.union(lost))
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
}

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

    fileprivate mutating func remove(
        _ subject: ReachSubject,
        _ removal: RuleRemoval,
        editing: String
    ) {
        func apply<V>(_ table: inout RuleReachTable<V>) {
            table.apply(
                subject.key,
                value: nil,
                reach: .listed([editing]),
                removal: removal,
                editing: editing
            )
        }
        switch subject.family {
        case .space: apply(&appRules)
        case .titledSpace: apply(&titledAppRules)
        case .gesture: apply(&gestures)
        default: break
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
                    let had = before.appRules.resolved(key, for: name)
                    appRules.restore(key, for: name, to: had)
                case .titledSpace:
                    let had = before.titledAppRules.resolved(key, for: name)
                    titledAppRules.restore(key, for: name, to: had)
                case .gesture:
                    let had = before.gestures.resolved(key, for: name)
                    gestures.restore(key, for: name, to: had)
                default: break
                }
            }
        }
    }
}

/// The "Shortcuts use" switch moves gestures to other keys, and what
/// the draft holds on them follows.
extension SettingsModel {
    /// The gestures on the page and those stored for its profile.
    var encodedGestures: (page: Set<String>, stored: Set<String>) {
        let page = RuleReachTable<GestureAction>.gestureSeedsUnder(
            config.gesture,
            shortcutBase: config.shortcutBase
        )
        let stored = reachProfile.flatMap {
            layeredReach?.gestures.resolved(for: $0).keys
        }
        return (Set(page.keys), stored.map { Set($0) } ?? [])
    }

    func carryGestures(
        onto base: ShortcutBase,
        from was: (page: Set<String>, stored: Set<String>)
    ) {
        let now = encodedGestures
        func moved(_ key: String, _ was: Set<String>, _ now: Set<String>)
            -> String
        {
            guard was.contains(key), !now.contains(key),
                let at = LayerGestureKey(spelling: key),
                let to = ShortcutBase.moved(at.key, to: base)
            else { return key }
            let target = LayerGestureKey(at.layer, to).spelling
            return now.contains(target) ? target : key
        }
        func page(_ row: ReachSubject) -> ReachSubject {
            guard row.family == .gesture else { return row }
            return ReachSubject(
                family: .gesture,
                key: moved(row.key, was.page, now.page)
            )
        }
        func stored(_ row: ReachSubject) -> ReachSubject {
            guard row.family == .gesture else { return row }
            return ReachSubject(
                family: .gesture,
                key: moved(row.key, was.stored, now.stored)
            )
        }
        var edits = reachEdits
        edits.reach[.gesture] = edits.reach[.gesture].map { picks in
            Dictionary(
                picks.map { (moved($0.key, was.page, now.page), $0.value) }
            ) { $1 }
        }
        edits.removal[.gesture] = edits.removal[.gesture].map { gone in
            Dictionary(
                gone.map { (moved($0.key, was.stored, now.stored), $0.value) }
            ) { $1 }
        }
        edits.origins = Dictionary(
            edits.origins.map { (page($0.key), $0.value.map(stored)) }
        ) { $1 }
        draftLog.entries.move {
            guard $0.family == .gesture else { return $0 }
            let key = moved($0.key, was.page, now.page)
            return .init(.gesture, key, arm: $0.arm)
        }
        reachEdits = edits
    }
}

extension RuleReachEdits {
    /// Whether the draft holds anything on a gesture.
    var hasGestures: Bool {
        reach[.gesture]?.isEmpty == false
            || removal[.gesture]?.isEmpty == false
            || origins.keys.contains { $0.family == .gesture }
    }
}
