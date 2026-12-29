import Foundation
import KiwiDeskCore

extension SettingsModel {
    /// The checklist of a Space-list row; nil without a checklist.
    func spaceReach(_ app: String) -> RuleReachReading? {
        guard let reach = encodedReach else { return nil }
        return reading(
            reach.appRules,
            app.lowercased(),
            reach.unreadable,
            picked: picked(
                ReachSubject(family: .space, key: app.lowercased())
            )
        ) { $0.raw }
    }

    /// The checklist of a titled Space row, keyed by its
    /// `app:title` rule (#3341).
    func titledSpaceReach(_ rule: String) -> RuleReachReading? {
        guard let reach = encodedReach else { return nil }
        let key = AppTitleRule.normalizedRule(rule)
        return reading(
            reach.titledAppRules,
            key,
            reach.unreadable,
            picked: picked(ReachSubject(family: .titledSpace, key: key))
        ) { $0.raw }
    }

    /// The checklist of a Float-list row, each other value
    /// described by `describe`.
    func floatReach(
        _ app: String,
        describe: ([String]) -> String
    ) -> RuleReachReading? {
        guard let reach = encodedReach else { return nil }
        return reading(
            reach.floatRules,
            AppTitleRule.appKey(app),
            reach.unreadable,
            picked: reachEdits.reach[.float]?[AppTitleRule.appKey(app)]?.reach,
            describe
        )
    }

    /// The checklist of a scroll-gesture row, keyed by
    /// `ScrollGestureField.rawValue` (#1656).
    func scrollReach(_ field: String) -> RuleReachReading? {
        guard let reach = encodedReach else { return nil }
        return reading(
            reach.scrollGestures,
            field,
            reach.unreadable,
            picked: reachEdits.reach[.scroll]?[field]?.reach,
            ScrollGestureWords.value
        )
    }

    /// The Space history row's checklist (#1655).
    func historyReach() -> RuleReachReading? {
        guard let reach = encodedReach else { return nil }
        let key = RuleReachTable<SpaceHistoryKind>.spaceHistoryKey
        return reading(
            reach.spaceHistory,
            key,
            reach.unreadable,
            picked: reachEdits.reach[.history]?[key]?.reach,
            SpaceHistoryWords.value
        )
    }

    /// Whether the column is drawn at all: a profile loaded, and
    /// a second profile to name or a row that already differs.
    var offersReachColumn: Bool {
        guard reachLoaded != nil,
            let reach = encodedReach, let editing = reachProfile
        else { return false }
        if reach.appRules.profiles.count >= 2 { return true }
        let spaces = reach.appRules.resolved(for: editing).keys
        let floats = reach.floatRules.resolved(for: editing).keys
        let tiles = reach.tileRules.resolved(for: editing).keys
        let automatic = RuleReachTable<Bool>.floatAutomaticallyKey
        return spaces.contains {
            !reach.appRules.reach(of: $0, editing: editing).isShared
        }
            || floats.contains {
                !reach.floatRules.reach(of: $0, editing: editing).isShared
            }
            || tiles.contains {
                !reach.tileRules.reach(of: $0, editing: editing).isShared
            }
            || !reach.floatAutomatically.reach(
                of: automatic,
                editing: editing
            ).isShared
    }

    /// Ticks or unticks "All profiles" on a row.
    func setAllProfiles(
        _ family: RuleFamily,
        _ app: String,
        _ on: Bool
    ) {
        guard let row = reading(family, app), !row.extraKey
        else { return }
        // A row of a layer only some profiles have stays theirs: its
        // All profiles would bring the layer back everywhere (#2022).
        if on && !row.layerShared { return }
        let others = row.users.subtracting([row.editing])
        setReach(
            family,
            app,
            on ? .shared(joining: others) : .listed(row.users)
        )
    }

    /// Ticks or unticks one profile on a row. Under All profiles
    /// only a profile with its own value is tickable, and ticking
    /// it drops that value.
    func setProfile(
        _ family: RuleFamily,
        _ app: String,
        _ profile: String,
        _ on: Bool
    ) {
        guard let row = reading(family, app), !row.extraKey,
            profile != row.editing
        else { return }
        // A box greyed for a missing layer, or for a chord a key
        // sequence clashes on, is refused here too.
        let refused =
            row.lacking.contains(profile) || row.clashing.contains(profile)
        if on && refused { return }
        settleAgain(ReachSubject(family: family, key: family.key(app)))
        switch reach(family, app, row: row) {
        case .shared(let joining):
            // A tick under All profiles is a join the Save has not made
            // yet, so it can be taken back — and a pick equal to the
            // row's own default is no pick at all.
            let now =
                on
                ? joining.union([profile]) : joining.subtracting([profile])
            if storedDefault(family, app) == .shared(joining: now) {
                reachEdits.reach[family]?[family.key(app)] = nil
            } else {
                setReach(family, app, .shared(joining: now))
            }
        case .listed(let members):
            let users =
                on ? members.union([profile]) : members.subtracting([profile])
            setReach(
                family,
                app,
                .listed(users)
            )
        }
    }

    /// Moves the reach `old` has now to `new`, a tick as a tick and any
    /// other as carried, without what a rename narrowed (#4441); one
    /// equal to `new`'s own default is no pick (#3124). Remembers the
    /// stored rule the row is (#4419);
    /// `target` is `new`'s family where the move changes family
    /// (#3341).
    func carryPick(
        _ family: RuleFamily,
        from old: String,
        to new: String,
        in target: RuleFamily? = nil
    ) {
        let target = target ?? family
        assert(family.canMove && target.canMove)
        guard let row = reading(family, old) else { return }
        let from = ReachSubject(family: family, key: family.key(old))
        // Read now: the page has the row on its old key still.
        let narrowed = renamedReach(from)
        let carried =
            reachEdits.reach[family]?[from.key]
            ?? ReachPick(
                reach: narrowed?.usual
                    ?? reach(family, old, row: row),
                isCarried: true
            )
        let to = ReachSubject(family: target, key: target.key(new))
        settleAgain(from)
        let origin = storedRule(of: from)
        reachEdits.reach[family]?[from.key] = nil
        reachEdits.origins[from] = nil
        draftLog.entries.move(from.place, to: to.place)
        let isHome = origin == to
        if !isHome, origin != nil || isStored(to) {
            reachEdits.origins[to] = .some(origin)
        }
        // A list stays a pick on another key, where the ticks would
        // read every profile with an equal value there. So does a tick a
        // rename would narrow without it (#4441).
        let isDefault =
            plainDefault(target, new) == carried.reach
            && (carried.isCarried || narrowed == nil)
        if isDefault, isHome || carried.reach.isShared {
            reachEdits.reach[target]?[to.key] = nil
        } else {
            reachEdits.reach[target, default: [:]][to.key] = carried
        }
    }

    /// Records how a removal the trash is about to make reaches; a
    /// moved row's is its stored rule's (#4419).
    func recordRemoval(
        _ family: RuleFamily,
        _ app: String,
        _ removal: RuleRemoval
    ) {
        let row = ReachSubject(family: family, key: family.key(app))
        let named = named(
            removal,
            ticked: picked(row) ?? renamedReach(row)?.reach
        )
        // A row the draft added leaves nothing to remove.
        guard family.canMove, storedRule(of: row) != row else {
            reachEdits.removal[family, default: [:]][row.key] = named
            // A rule added here next is not the one ticked (#4419).
            if family.canMove { reachEdits.reach[family]?[row.key] = nil }
            return
        }
        leave(row, named)
    }

    /// `removal` for the profiles the trash's label named: the ticked
    /// ones (#4393, #4418), or those a rename left it (#4441).
    func named(_ removal: RuleRemoval, ticked: RuleReach?) -> RuleRemoval {
        guard removal == .everywhere, let editing = reachProfile else {
            return removal
        }
        return .naming(
            ticked: ticked,
            editing: editing,
            of: encodedReach?.keyLayers.profiles ?? []
        )
    }

    // MARK: - Internals

    private func reading(
        _ family: RuleFamily,
        _ app: String
    ) -> RuleReachReading? {
        switch family {
        case .space: spaceReach(app)
        case .titledSpace: titledSpaceReach(app)
        case .float: floatReach(app) { $0.joined(separator: ", ") }
        case .key: UUID(uuidString: app).flatMap(keyReach)
        case .scroll: scrollReach(app)
        case .gesture: gestureReach(app)
        case .history: historyReach()
        case .wrap: wrapReach()
        case .cycle: cycleReach()
        case .tile: tileReach(app)
        case .autoFloat: autoFloatReach()
        case .tilingStart: tilingStartReach()
        case .tilingOffHides: tilingOffHidesReach(app)
        }
    }

    func reading<V>(
        _ table: RuleReachTable<V>,
        _ app: String,
        _ unreadable: [String],
        picked: RuleReach?,
        _ describe: (V) -> String
    ) -> RuleReachReading? {
        guard let editing = reachProfile else { return nil }
        let key = app
        let value = table.resolved(key, for: editing)
        var own: [String: String] = [:]
        var ownIsShared: Set<String> = []
        for profile in table.profiles where profile != editing {
            guard let other = table.resolved(key, for: profile),
                other != value
            else { continue }
            own[profile] = describe(other)
            if table.follows(key, profile) { ownIsShared.insert(profile) }
        }
        let order = profileMenuOrder.filter(table.profiles.contains)
        var row = RuleReachReading(
            editing: editing,
            loaded: reachLoaded,
            profiles: order + table.profiles.filter { !order.contains($0) },
            unreadable: unreadable,
            shared: table.follows(key, editing),
            hasShared: table.base[key] != nil,
            users: Set(
                table.profiles.filter {
                    value != nil && table.resolved(key, for: $0) == value
                }
            ).union([editing]),
            own: own,
            ownIsShared: ownIsShared,
            // Only the shared rule's own row names who left it out.
            leftOut: table.follows(key, editing)
                ? Set(table.leftOut(key)).subtracting([editing]) : []
        )
        // A picked list the draft has not given a value yet changes
        // nothing in the table, so the ticks read the pick.
        if case .listed(let members) = picked {
            row.shared = false
            row.users = members.union([editing])
            row.leftOut = []
        }
        if case .shared(let joining) = picked { row.joined = joining }
        return row
    }

    /// The reach a row has now: the draft's pick, else the shared
    /// or listed state the draft resolves to.
    private func reach(
        _ family: RuleFamily,
        _ app: String,
        row: RuleReachReading
    ) -> RuleReach {
        let subject = ReachSubject(family: family, key: family.key(app))
        if let picked = picked(subject) {
            return picked
        }
        return row.shared ? .shared(joining: []) : .listed(row.users)
    }

    /// Stores a tick.
    func setReach(
        _ family: RuleFamily,
        _ app: String,
        _ reach: RuleReach
    ) {
        reachEdits.reach[family, default: [:]][family.key(app)] = ReachPick(
            reach: reach
        )
    }
}
