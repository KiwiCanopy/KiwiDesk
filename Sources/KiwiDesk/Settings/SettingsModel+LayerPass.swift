import Foundation
import KiwiDeskCore

/// The one layer pass (#2022): the draft's deletes, renames and
/// memberships laid over the stored shortcut files, AHEAD of the
/// row encode (`encodedReach`), derived once per draft change.
extension SettingsModel {
    /// The stored rules with the draft's layer edits laid over the
    /// shortcut files — what the key table encodes row edits
    /// against. nil without a checklist.
    var layeredReach: RuleReachSnapshot? {
        let key = layeredReachKey
        if let cache = layeredCache, cache.key == key { return cache.value }
        let value = layeredReach(reachEdits)
        layeredCache = LayeredReachCache(key: key, value: value)
        return value
    }

    /// Every draft input the layer pass reads.
    var layeredReachKey: LayeredReachCache.Key {
        LayeredReachCache.Key(
            edits: reachEdits,
            page: config.layers,
            profile: reachProfile,
            switchedBase: switchedShortcutBase,
            // The switch's gesture pass reads the draft's map (#3444).
            gesture: switchedShortcutBase == nil ? nil : config.gesture,
            spaces: config.spaces,
            // So does its shortcut pass, the renames.
            renames: switchedShortcutBase == nil ? nil : pageRenames
        )
    }

    /// The draft's shortcuts by chord and action, built once per
    /// encode: every shortcut row asks them (#2783).
    var encodedKeyRows: KeyRowIndex? {
        guard let reach = encodedReach else { return nil }
        if let rows = encodedCache?.keyRows { return rows }
        let rows = KeyRowIndex(reach.keyLayers)
        encodedCache?.keyRows = rows
        return rows
    }

    /// Drops every reach memo when a stored input moves.
    func dropReachCaches() {
        layeredCache = nil
        reachBaselineCache = nil
        encodedCache = nil
        layerCache = nil
    }

    /// The pass over `edits`, uncached — for a reading taken
    /// without one of the draft's picks.
    func layeredReach(_ edits: RuleReachEdits) -> RuleReachSnapshot? {
        guard let stored = ruleReachStored else { return nil }
        let switched = switchedShortcutBase
        guard
            !edits.layers.isEmpty || !edits.deletedLayers.isEmpty
                || edits.lenses != nil || switched != nil
        else {
            return stored
        }
        var snapshot = stored
        do {
            // The lens crossings reach every file and need no page:
            // a built-in live has none (#2103).
            if let lenses = edits.lenses {
                try lensPass(&snapshot, lenses)
            }
            // A delete and a rename of a shared layer do likewise
            // (#4371).
            try deletePass(&snapshot, edits, editing: reachProfile)
            try renamePass(&snapshot, edits)
            if let editing = reachProfile {
                for (page, edit) in edits.layers.sorted(by: {
                    $0.key < $1.key
                }) {
                    guard let members = edit.members,
                        let content = config.layers.first(where: {
                            $0.name == page
                        })
                    else { continue }
                    try membershipPass(&snapshot, content, members, editing)
                }
            }
            if let switched { try basePass(&snapshot, onto: switched) }
        } catch {
            assertionFailure("layer pass after a row encode: \(error)")
            return stored
        }
        return snapshot
    }

    /// The base the draft switched the shortcuts onto, nil while it
    /// keeps the stored one (#2460).
    var switchedShortcutBase: ShortcutBase? {
        config.shortcutBase == cleanConfig.shortcutBase
            ? nil : config.shortcutBase
    }

    /// The switch over the files, after the layer edits so it reads
    /// the page's layer names: every shared row moves but one the
    /// page kept on its old chord, and the tombstones follow — the
    /// gesture map's keys likewise (#3444): a key the draft still
    /// binds after the switch is one it kept, a pinned seed
    /// included, and keeps what it resolved to.
    private func basePass(
        _ snapshot: inout RuleReachSnapshot,
        onto base: ShortcutBase
    ) throws {
        let page = config.layers
        // The files still have the names the draft renamed (#4441).
        let renames = pageRenames
        try snapshot.moveShortcutBase(
            onto: base,
            liveSpaces: Set(config.spaces).union(renames.touchedSpaces)
        ) { layer, row in
            page.contains { held in
                held.name == layer
                    && held.bindings.contains {
                        $0.combo == row.combo
                            && renames.unrenamed($0).lua == row.lua
                    }
            }
        }
        let gestures = config.gesture
        try snapshot.moveGestureBase(onto: base) {
            gestures[$0.layer][$0.key]?.action != nil
        }
    }

    /// A delete reaches the edited profile, or every file holding
    /// the layer or a row switching to it, and the base; with no page
    /// always the latter (`deleteLayer`).
    private func deletePass(
        _ snapshot: inout RuleReachSnapshot,
        _ edits: RuleReachEdits,
        editing: String?
    ) throws {
        for (name, removal) in edits.deletedLayers.sorted(by: {
            $0.key < $1.key
        }) {
            let drop = { KeybindingCatalog.deleteLayer(in: $0, named: name) }
            let switchTo = KeybindingCatalog.switchLayerCommand(name).lua
            let alone = removal == .here ? editing : nil
            let reached =
                alone.map { [$0] }
                ?? snapshot.keyLayers.profiles.filter { profile in
                    snapshot.storedKeyLayers(for: profile).contains {
                        $0.name == name
                            || $0.actionBindings.contains {
                                $0.lua == switchTo
                            }
                    }
                }
            try snapshot.rewriteLayers(
                Dictionary(uniqueKeysWithValues: reached.map { ($0, drop) }),
                base: alone == nil ? drop : nil
            )
            // Every profile on a delete everywhere: one holding the
            // layer's gestures alone too (#3535).
            try snapshot.dropGestureLayer(
                name,
                profiles: alone.map { [$0] },
                base: alone == nil
            )
        }
    }

    /// Every rename as ONE stored → page name map, applied at once,
    /// so a chain or a swap cannot merge two layers.
    private func renamePass(
        _ snapshot: inout RuleReachSnapshot,
        _ edits: RuleReachEdits
    ) throws {
        var map: [String: String] = [:]
        for (page, edit) in edits.layers {
            if let stored = edit.stored, stored != page { map[stored] = page }
        }
        guard !map.isEmpty else { return }
        let rename = { Self.renaming($0, map) }
        let holders = snapshot.keyLayers.profiles.filter { profile in
            snapshot.storedKeyLayers(for: profile).contains {
                map[$0.name] != nil
            }
        }
        let inBase = snapshot.storedKeyBase.contains { map[$0.name] != nil }
        try snapshot.rewriteLayers(
            Dictionary(uniqueKeysWithValues: holders.map { ($0, rename) }),
            base: inBase ? rename : nil
        )
        try snapshot.renameGestureLayers(map)
    }

    /// `layers` with each layer it holds renamed by `map`, through a
    /// placeholder per name so the renames land simultaneously.
    static func renaming(
        _ layers: [KeyLayer],
        _ map: [String: String]
    ) -> [KeyLayer] {
        let held = map.filter { from, _ in
            layers.contains { $0.name == from }
        }.sorted { $0.key < $1.key }
        var result = layers
        for (at, rename) in held.enumerated() {
            result = KeybindingCatalog.renameLayer(
                in: result,
                from: rename.key,
                to: "\u{1F}\(at)"
            )
        }
        for (at, rename) in held.enumerated() {
            result = KeybindingCatalog.renameLayer(
                in: result,
                from: "\u{1F}\(at)",
                to: rename.value
            )
        }
        return result
    }

    private func membershipPass(
        _ snapshot: inout RuleReachSnapshot,
        _ content: KeyLayer,
        _ members: LayerMembers,
        _ editing: String
    ) throws {
        let name = content.name
        let table = snapshot.layerTable
        let order = config.layers.map(\.name)
        let add = {
            KeybindingCatalog.insertLayer(content, into: $0, order: order)
        }
        let drop = { KeybindingCatalog.deleteLayer(in: $0, named: name) }
        var transforms: [String: ([KeyLayer]) -> [KeyLayer]] = [:]
        var leaving: [String] = []
        for profile in table.profiles {
            let has = table.resolved(name, for: profile) != nil
            let wants =
                members.profiles.contains(profile) || profile == editing
            if wants && !has { transforms[profile] = add }
            if !wants && has {
                transforms[profile] = drop
                leaving.append(profile)
            }
        }
        let inBase = table.base[name] != nil
        let base: (([KeyLayer]) -> [KeyLayer])? =
            members.shared == inBase ? nil : (members.shared ? add : drop)
        guard !transforms.isEmpty || base != nil else { return }
        try snapshot.rewriteLayers(transforms, base: base)
        // A profile leaving the layer leaves its own gestures there
        // too; the shared base stays for the members (#3535).
        try snapshot.dropGestureLayer(name, profiles: leaving, base: false)
    }
}

/// The last layer pass and the draft it read.
struct LayeredReachCache {
    struct Key: Equatable {
        let edits: RuleReachEdits
        let page: [KeyLayer]
        let profile: String?
        let switchedBase: ShortcutBase?
        let gesture: LayerGestures?
        let spaces: [SpaceID]
        let renames: RenameRecord?
    }

    let key: Key
    let value: RuleReachSnapshot?
}

/// The last draft encode and what it read; dropped with
/// `layeredCache`, whose stored inputs it sits on. `Key` lists
/// every input `encodeReach` reads: a read it omits is served
/// stale (`EncodedReachCacheTests`).
struct EncodedReachCache {
    struct Key: Equatable {
        let edits: RuleReachEdits
        let appRules: [String: SpaceID]
        let titledAppRules: [String: SpaceID]
        let floatRules: [String]
        let layers: [KeyLayer]
        let opened: [KeyLayer]
        let scrollGesture: ScrollGestureBase
        let gesture: LayerGestures
        let renames: RenameRecord
        let spaceHistory: SpaceHistoryKind
        let focusWrap: FocusWrap
        let modeCycle: [LayoutMode]
        let tileRules: [String]
        let floatAutomatically: Bool
        let tilingStart: Bool?
        let openedTilingStart: Bool?
        let tilingOffHides: [Bool?]
        let openedTilingOffHides: [Bool?]
        let profile: String?
        let isLoaded: Bool
        let switchedBase: ShortcutBase?
        let spaces: [SpaceID]
    }

    let key: Key
    let value: RuleReachSnapshot?
    /// The value's shortcuts by chord and action, built at the first
    /// row's ask (`encodedKeyRows`, #2783).
    var keyRows: KeyRowIndex?
    /// The Shortcuts page's profile column by layer
    /// (`shortcutReachWidth(layer:)`), asked on every page pass.
    var shortcutWidths: [String: CGFloat] = [:]
}
