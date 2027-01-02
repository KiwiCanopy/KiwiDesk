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
            // A delete here looks its trashed rows up in it (#4604).
            opened: reachEdits.deletedLayers.isEmpty
                ? nil : cleanConfig.layers,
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
                    try snapshot.setLayerMembers(
                        content,
                        shared: members.shared,
                        profiles: members.profiles.union([editing]),
                        order: config.layers.map(\.name)
                    )
                }
            }
            // After the layer edits, so it reads the page's layer names;
            // the files still have the names the draft renamed (#4441).
            if switched != nil {
                let renames = pageRenames
                try snapshot.moveBases(
                    with: config,
                    for: reachProfile,
                    moved: renames.touchedSpaces,
                    stored: renames.unrenamed
                )
            }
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

    /// A delete reaches the edited profile, or every file; with no
    /// page always the latter (`deleteLayer`).
    private func deletePass(
        _ snapshot: inout RuleReachSnapshot,
        _ edits: RuleReachEdits,
        editing: String?
    ) throws {
        let here = edits.deletedLayers.filter { $0.value.removal == .here }
            .keys
        let gone = Set(edits.deletedLayers.keys)
        try snapshot.deleteLayers(gone.subtracting(here), from: nil)
        try snapshot.deleteLayers(
            Set(here),
            from: editing,
            leaving: trashedRows(edits, in: snapshot)
        )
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
        try snapshot.renameLayers(map)
    }
}

/// The last layer pass and the draft it read.
struct LayeredReachCache {
    struct Key: Equatable {
        let edits: RuleReachEdits
        let page: [KeyLayer]
        let opened: [KeyLayer]?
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
