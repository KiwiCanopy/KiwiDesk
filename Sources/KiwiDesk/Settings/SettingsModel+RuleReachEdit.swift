import KiwiDeskCore

extension SettingsModel {
    /// The checklist of a Space-list row; nil without a checklist.
    func spaceReach(_ app: String) -> RuleReachReading? {
        guard let reach = encodedReach else { return nil }
        return reading(
            reach.appRules,
            app.lowercased(),
            reach.unreadable,
            picked: reachEdits.reach[.space]?[app.lowercased()]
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
            picked: reachEdits.reach[.titledSpace]?[key]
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
            picked: reachEdits.reach[.float]?[AppTitleRule.appKey(app)],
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
            picked: reachEdits.reach[.scroll]?[field],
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
            picked: reachEdits.reach[.history]?[key],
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
    /// `keyValue` says which row of a shortcut (`keyReach`).
    func setAllProfiles(
        _ family: RuleFamily,
        _ app: String,
        _ on: Bool,
        keyValue: String? = nil
    ) {
        guard let row = reading(family, app, keyValue), !row.extraKey
        else { return }
        // A row of a layer only some profiles have stays theirs: its
        // All profiles would bring the layer back everywhere (#2022).
        if on && !row.layerShared { return }
        let others = row.users.subtracting([row.editing])
        setReach(
            family,
            app,
            on ? .shared(joining: others) : .listed(row.users),
            ownKey: row.ownKey ? keyValue : nil
        )
    }

    /// Ticks or unticks one profile on a row. Under All profiles
    /// only a profile with its own value is tickable, and ticking
    /// it drops that value.
    func setProfile(
        _ family: RuleFamily,
        _ app: String,
        _ profile: String,
        _ on: Bool,
        keyValue: String? = nil
    ) {
        guard let row = reading(family, app, keyValue), !row.extraKey,
            profile != row.editing
        else { return }
        // A box greyed for a missing layer, or for a chord a key
        // sequence clashes on, is refused here too.
        let refused =
            row.lacking.contains(profile) || row.clashing.contains(profile)
        if on && refused { return }
        switch reach(family, app, row: row) {
        case .shared(let joining):
            // A tick under All profiles is a join the Save has not made
            // yet, so it can be taken back — and a pick equal to the
            // row's own default is no pick at all.
            let now =
                on
                ? joining.union([profile]) : joining.subtracting([profile])
            // The default is the shared key's, never a row's of the
            // profile's own (#4302).
            let isOwn =
                family == .key
                && (encodedReach?.promotedKeys.contains(app) == true
                    || encodedReach?.carriedReach[app] != nil)
            if !isOwn, storedDefault(family, app) == .shared(joining: now) {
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
                .listed(users),
                ownKey: row.ownKey ? keyValue : nil
            )
        }
    }

    /// Moves the reach `old` has now — picked or stored — to `new`,
    /// a pick equal to `new`'s own default being no pick (#3124);
    /// `target` is `new`'s family where the move changes family
    /// (#3341).
    func carryPick(
        _ family: RuleFamily,
        from old: String,
        to new: String,
        in target: RuleFamily? = nil
    ) {
        let target = target ?? family
        guard let row = reading(family, old) else { return }
        let carried = reach(family, old, row: row)
        reachEdits.reach[family]?[family.key(old)] = nil
        reachEdits.removal[family]?[family.key(old)] = nil
        if storedDefault(target, new) == carried {
            reachEdits.reach[target]?[target.key(new)] = nil
        } else {
            setReach(target, new, carried)
        }
    }

    /// Records how a removal the trash is about to make reaches.
    func recordRemoval(
        _ family: RuleFamily,
        _ app: String,
        _ removal: RuleRemoval
    ) {
        reachEdits.removal[family, default: [:]][family.key(app)] = removal
    }

    // MARK: - Internals

    private func reading(
        _ family: RuleFamily,
        _ app: String,
        _ keyValue: String? = nil
    ) -> RuleReachReading? {
        switch family {
        case .space: spaceReach(app)
        case .titledSpace: titledSpaceReach(app)
        case .float: floatReach(app) { $0.joined(separator: ", ") }
        case .key: keyReach(app, value: keyValue)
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
        held: V? = nil,
        _ describe: (V) -> String
    ) -> RuleReachReading? {
        guard let editing = reachProfile else { return nil }
        let key = app
        let value = held ?? table.resolved(key, for: editing)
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
        if !row.ownKey, let picked = reachEdits.reach[family]?[family.key(app)]
        {
            return picked
        }
        return row.shared ? .shared(joining: []) : .listed(row.users)
    }

    func setReach(
        _ family: RuleFamily,
        _ app: String,
        _ reach: RuleReach,
        ownKey: String? = nil
    ) {
        // A pick made on another row takes the place of an own row's.
        let staysOwn = encodedReach?.promotedKeys.contains(app) == true
        reachEdits.reach[family, default: [:]][family.key(app)] = reach
        guard family == .key else { return }
        if let ownKey {
            noteOwnKeyRow(app, value: ownKey)
        } else if !staysOwn {
            reachEdits.ownKeyRows[app] = nil
        }
    }
}
