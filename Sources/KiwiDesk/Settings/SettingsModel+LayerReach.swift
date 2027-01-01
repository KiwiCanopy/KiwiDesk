import KiwiDeskCore

/// Which profiles a keyboard layer belongs to (#2022): the draft's
/// layer edits laid over the stored files, and the "Applies to"
/// reading of one layer. A layer's tick IS membership.
extension SettingsModel {
    /// The "Applies to" reading of the page's layer `name`.
    func layerReach(
        _ name: String,
        edits: RuleReachEdits? = nil
    ) -> RuleReachReading? {
        if let edits { return layerReach(name, in: layeredReach(edits)) }
        let key = LayerReachCache.Key(
            layered: layeredReachKey,
            order: profileMenuOrder,
            loaded: reachLoaded,
            isLoaded: reachIsLoaded
        )
        if layerCache?.key != key { layerCache = LayerReachCache(key: key) }
        if let hit = layerCache?.readings[name] { return hit }
        let value = layerReach(name, in: layeredReach)
        layerCache?.readings[name] = value
        return value
    }

    /// The reading of `name` over the pass `reach`, uncached.
    private func layerReach(
        _ name: String,
        in reach: RuleReachSnapshot?
    ) -> RuleReachReading? {
        guard let reach, let editing = reachProfile else { return nil }
        let table = reach.layerTable
        let everyone = table.profiles
        let order = profileMenuOrder.filter(everyone.contains)
        let known =
            table.base[name] != nil
            || everyone.contains { table.resolved(name, for: $0) != nil }
        // A name no file holds reads where the add would record it
        // (`recordCreated`), from the same default.
        let start: RuleReach? =
            known
            ? nil
            : RuleReachDraft.defaultReach(
                of: name,
                in: table,
                editing: editing,
                isLoaded: reachIsLoaded
            )
        let shared = start.map(\.isShared) ?? (table.base[name] != nil)
        let users: Set<String>
        switch start {
        case nil:
            users = Set(
                everyone.filter { table.resolved(name, for: $0) != nil }
            )
        case .shared?:
            users = Set(everyone)
        case .listed(let profiles)?:
            users = profiles
        }
        let page = config.layers.first { $0.name == name }
        var own: [String: String] = [:]
        for profile in users where profile != editing {
            let theirs = reach.storedKeyLayers(for: profile)
                .first { $0.name == name }
            if !Self.sameRows(theirs, page) {
                own[profile] = L(
                    "shortcuts.layer_reach.differs",
                    "⚠ Some shortcuts differ"
                )
            }
        }
        return RuleReachReading(
            editing: editing,
            loaded: reachLoaded,
            profiles: order + everyone.filter { !order.contains($0) },
            unreadable: reach.unreadable,
            shared: shared,
            hasShared: shared,
            users: users.union([editing]),
            own: own,
            ownIsShared: [],
            leftOut: shared
                ? Set(everyone).subtracting(users).subtracting([editing])
                : []
        )
    }

    /// Ticks or unticks one profile: it gains the layer, or the
    /// layer leaves it at Save.
    func setLayerProfile(_ name: String, _ profile: String, _ on: Bool) {
        guard let row = layerReach(name), profile != row.editing else {
            return
        }
        let users =
            on ? row.users.union([profile]) : row.users.subtracting([profile])
        pickMembers(name, LayerMembers(shared: row.shared, profiles: users))
    }

    /// Ticks or unticks All profiles: every profile, and every one
    /// created later — or the profiles that have it now, alone.
    func setLayerAllProfiles(_ name: String, _ on: Bool) {
        guard let row = layerReach(name) else { return }
        pickMembers(
            name,
            LayerMembers(
                shared: on,
                profiles: on ? Set(row.profiles) : row.users
            )
        )
    }

    // MARK: - Internals

    private func pickMembers(_ name: String, _ members: LayerMembers) {
        var edits = reachEdits
        var edit = edits.layers[name] ?? LayerEdit(stored: storedLayer(name))
        edit.members = nil
        edits.layers[name] = edit
        // A pick equal to what the layer has without it is no pick, but
        // the reading counts the page's profile in, which may have
        // joined the layer in this draft (#4575).
        let before = layerReach(name, edits: edits)
        let isJoined = reachProfile.map {
            layeredReach(edits)?.layerTable.resolved(name, for: $0) == nil
        }
        if edit.stored == nil || isJoined == true
            || before?.shared != members.shared
            || before?.users != members.profiles
        {
            edit.members = members
        }
        edits.layers[name] = edit.isInert(at: name) ? nil : edit
        let holders = (edit.members?.profiles ?? before?.users ?? [])
            .union(reachProfile.map { [$0] } ?? [])
        let shared = edit.members?.shared ?? before?.shared ?? true
        LayerRowPicks.keep(
            &edits,
            rows: config.layers.first { $0.name == name }?.bindings ?? [],
            holders: holders,
            shared: shared
        )
        LayerGesturePicks.keep(
            &edits,
            layer: name,
            holders: holders,
            shared: shared
        )
        reachEdits = edits
    }

    /// The name `name` is stored under: its edit's, else its own
    /// where a profile or the base holds it and no edit or delete of
    /// the draft already claims that stored layer. nil for a layer
    /// the draft created — a new layer is always new.
    func storedLayer(_ name: String) -> String? {
        if let edit = reachEdits.layers[name] { return edit.stored }
        guard reachEdits.deletedLayers[name] == nil,
            !reachEdits.layers.values.contains(where: { $0.stored == name }),
            let table = ruleReachStored?.layerTable
        else { return nil }
        let held =
            table.base[name] != nil
            || table.profiles.contains { table.resolved(name, for: $0) != nil }
        return held ? name : nil
    }

    /// Whether a stored page leaves `name` to the loaded page: it
    /// is shared, judged on the STORED files so a tick in the open
    /// popover cannot lock the control under the user.
    func layerLockedHere(_ name: String) -> Bool {
        guard editingProfile != nil else { return false }
        guard let table = ruleReachStored?.layerTable else {
            return profileEditingBaseLayers?.contains { $0.name == name }
                ?? false
        }
        guard let stored = storedLayer(name) else { return false }
        let holders = table.profiles.filter {
            table.resolved(stored, for: $0) != nil
        }
        return table.base[stored] != nil || holders.count > 1
    }

    /// Whether two copies of a layer bind the same combos to the
    /// same actions, whatever their order; a key sequence compares
    /// its name and whole tree (#1871).
    static func sameRows(_ a: KeyLayer?, _ b: KeyLayer?) -> Bool {
        func shape(_ row: KeyBinding) -> String {
            row.isSequence
                ? row.shortcutShape : row.combo + "\u{1F}" + row.lua
        }
        func rows(_ layer: KeyLayer?) -> [String] {
            (layer?.bindings ?? []).map(shape).sorted()
        }
        return rows(a) == rows(b)
    }
}

/// The layer readings taken over one layer pass (#2783). `Key`
/// lists every input `layerReach` reads beyond the
/// pass's stored tables, which `dropReachCaches` covers
/// (`LayerReachCacheTests`).
struct LayerReachCache {
    struct Key: Equatable {
        let layered: LayeredReachCache.Key
        let order: [String]
        let loaded: String?
        let isLoaded: Bool
    }

    let key: Key
    var readings: [String: RuleReachReading?] = [:]
}
