import Foundation

/// A profile's screen numbers gain its screen count (#3644,
/// `SlotsOntoCountsMigrationTests`): one profile may now keep an
/// arrangement per count, so every number-keyed value names the count
/// it belongs to. A file's numbers belong to its one count C — its
/// first set's screens, else its `monitor_count` — and `N` becomes
/// `C/N`, `N#id` `C/N#id`; a number past C names the setup of exactly
/// N screens, where it would first show. Reached: the Screen pins,
/// each wrapped in a list of one; `settings.display_areas`; the
/// bars' and the pocket's six per-screen maps; and `monitor_count`
/// renamed `screen_counts: [C]`. Reaches a profile root and a
/// bundle's `profiles[]`; `gui.json` stores neither pins nor
/// settings. Gated on the format, since the keys keep their names.
extension ConfigMigration {
    /// The formats this step introduced, per shape, spelled as
    /// history.
    static let slotCountsProfileFormat = 47
    static let slotCountsBundleFormat = 59
    /// The keys it rewrites, spelled as history.
    static let slotCountsSetsKey = "monitor_sets"
    static let slotCountsMonitorsKey = "monitors"
    static let slotCountsRetiredCountKey = "monitor_count"
    static let slotCountsCountsKey = "screen_counts"
    static let slotCountsPinsKey = "space_monitor_map"
    static let slotCountsSettingsKey = "settings"
    static let slotCountsSplitsKey = "display_areas"
    static let slotCountsProfilesKey = "profiles"
    /// The six per-screen maps under `settings`, as format 45 named
    /// them.
    static let slotCountsMapPaths: [[String]] = [
        ["space_bar", "edge_override"],
        ["app_bar", "edge_override"],
        ["kiwishelf", "pocket_edge_override"],
        ["space_bar", "visibility_override"],
        ["layout", "monocle", "app_bar", "visibility_override"],
        ["layout", "scroll", "app_bar", "visibility_override"],
    ]

    @Sendable
    static func migratingSlotsOntoCounts(_ data: Data) -> Data? {
        surgicallyApplying(
            data,
            gate: { data in
                stampBelow(
                    data,
                    file: slotCountsProfileFormat,
                    bundle: slotCountsBundleFormat
                )
            },
            rewriting: withSlotsOnCounts,
            editing: { _ in nil }
        )
    }

    /// The root, where it is a profile, and a bundle's inline
    /// profiles.
    static func withSlotsOnCounts(_ node: Any) -> (Any, Bool) {
        guard var root = node as? [String: Any] else {
            return (node, false)
        }
        switch shape(of: root) {
        case .profile:
            let changed = slotsOnCounts(&root)
            return (root, changed)
        case .bundle:
            guard
                var profiles = root[slotCountsProfilesKey]
                    as? [[String: Any]]
            else { return (root, false) }
            var changed = false
            for index in profiles.indices
            where slotsOnCounts(&profiles[index]) {
                changed = true
            }
            if changed { root[slotCountsProfilesKey] = profiles }
            return (root, changed)
        case .gui, .palettes, .looks:
            return (root, false)
        }
    }

    /// One profile's numbers onto its count; true where one moved.
    static func slotsOnCounts(_ profile: inout [String: Any]) -> Bool {
        let sets = profile[slotCountsSetsKey] as? [[String: Any]] ?? []
        let first = sets.lazy
            .compactMap { $0[slotCountsMonitorsKey] as? [String] }
            .first { !$0.isEmpty }?.count
        let dormant = profile.removeValue(forKey: slotCountsRetiredCountKey)
        var changed = dormant != nil
        guard let count = first ?? (dormant as? Int), count > 0 else {
            return changed
        }
        if dormant != nil, first == nil {
            profile[slotCountsCountsKey] = [count]
        }
        if let pins = profile[slotCountsPinsKey] as? [String: Any],
            !pins.isEmpty
        {
            profile[slotCountsPinsKey] = pins.mapValues { pin -> Any in
                guard let raw = pin as? String else { return pin }
                return [counted(raw, count: count)]
            }
            changed = true
        }
        guard var settings = profile[slotCountsSettingsKey] as? [String: Any]
        else { return changed }
        var settingsChanged = rekey(
            &settings,
            at: [slotCountsSplitsKey][...],
            count: count
        )
        for path in slotCountsMapPaths
        where rekey(&settings, at: path[...], count: count) {
            settingsChanged = true
        }
        if settingsChanged { profile[slotCountsSettingsKey] = settings }
        return changed || settingsChanged
    }

    /// The map at `path` under `node` with its keys on `count`; true
    /// where one stood.
    private static func rekey(
        _ node: inout [String: Any],
        at path: ArraySlice<String>,
        count: Int
    ) -> Bool {
        guard let head = path.first else { return false }
        if path.count == 1 {
            guard let map = node[head] as? [String: Any], !map.isEmpty
            else { return false }
            var out: [String: Any] = [:]
            for key in map.keys.sorted() {
                out[counted(key, count: count)] = map[key]
            }
            node[head] = out
            return true
        }
        guard var child = node[head] as? [String: Any],
            rekey(&child, at: path.dropFirst(), count: count)
        else { return false }
        node[head] = child
        return true
    }

    /// Format 46's `N` or `N#id` at `count` screens; a number past
    /// `count` at its own; anything else as it stood, for the
    /// decoder to refuse as before.
    static func counted(_ raw: String, count: Int) -> String {
        guard let typed = ScreenSlotKey.typed(raw),
            let key = ScreenSlotKey(
                count: max(count, typed.number),
                number: typed.number,
                areaID: typed.areaID
            )
        else { return raw }
        return key.description
    }
}
