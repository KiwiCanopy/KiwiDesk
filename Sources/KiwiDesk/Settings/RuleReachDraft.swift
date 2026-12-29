import Foundation
import KiwiDeskCore

/// The rule families an "Applies to" checklist edits (#1393).
enum RuleFamily: CaseIterable {
    case space
    /// A titled Space rule, keyed `app:title` through
    /// `AppTitleRule.normalizedRule` (#3341).
    case titledSpace
    case float
    /// A shortcut row, keyed by its id (`KeyBinding.id`): an action
    /// can have several (#4312).
    case key
    /// A scroll-gesture setting, keyed by `ScrollGestureField`
    /// (#1656).
    case scroll
    /// A gesture binding, keyed by `LayerGestureKey.spelling`
    /// (#3225, #3535).
    case gesture
    /// The Space history setting, keyed by
    /// `RuleReachTable.spaceHistoryKey` (#1655).
    case history
    /// The focus-wrap setting, keyed by
    /// `RuleReachTable.focusWrapKey` (#2493).
    case wrap
    /// The layout cycle, keyed by `RuleReachTable.modeCycleKey`
    /// (#453).
    case cycle
    /// A Tile rule, keyed like a float rule (#2173).
    case tile
    /// The Automatic floating switch, keyed by
    /// `RuleReachTable.floatAutomaticallyKey` (#2173).
    case autoFloat
    /// The tiling toggle's start value, keyed by
    /// `RuleReachTable.tilingStartKey` (#3089).
    case tilingStart
    /// The tiling toggle's two hide ticks, keyed by
    /// `offHidesBordersKey` and `offHidesBarsKey` (#3089).
    case tilingOffHides

    /// How a row's subject keys its table: app rules by the
    /// lowercased bundle id — a float rule's app by the engine's
    /// own `AppTitleRule.appKey` (#2345) — a shortcut's row and a
    /// scroll setting verbatim.
    func key(_ subject: String) -> String {
        switch self {
        case .key, .scroll, .gesture, .history, .wrap, .cycle, .autoFloat,
            .tilingStart, .tilingOffHides:
            subject
        case .float: AppTitleRule.appKey(subject)
        case .titledSpace: AppTitleRule.normalizedRule(subject)
        case .space, .tile: subject.lowercased()
        }
    }
}

/// The checklist choices a draft holds over the stored rules
/// (#1393): per family, the reach picked for an app and how a
/// removal reached. Values stay the draft config's; this holds
/// only who they reach, so a later value edit lands on the same
/// profiles.
struct RuleReachEdits: Equatable {
    var reach: [RuleFamily: [String: ReachPick]] = [:]
    var removal: [RuleFamily: [String: RuleRemoval]] = [:]
    /// The shortcut rows whose key the page alone gave up (#4382), by
    /// id. They stay on the page, so neither `isEmpty` nor `keepsTo`
    /// counts them. An answer or a revert takes an id out, never what
    /// the row looks like: Core judges that at the Save.
    var releasedKeys: Set<UUID> = []
    /// Which stored rule a page row is, where its key says another
    /// (#4419): the rule it was opened as, or nil for the draft's own
    /// rule on a stored one's key. Neither `isEmpty` nor `keepsTo`
    /// counts it: a move is a value edit.
    var origins: [ReachSubject: ReachSubject?] = [:]
    /// Layer edits (#2022), keyed by the layer's name on the page.
    var layers: [String: LayerEdit] = [:]
    /// Stored layers the draft deleted, and how far.
    var deletedLayers: [String: RuleRemoval] = [:]
    /// The lens page's draft (#2103), nil while it changes nothing.
    var lenses: LensEdits?

    var isEmpty: Bool {
        reach.values.allSatisfy(\.isEmpty)
            && removal.values.allSatisfy(\.isEmpty)
            && layers.isEmpty && deletedLayers.isEmpty && lenses == nil
    }

    /// Whether every edit stays on `page`: each pick lists `page`
    /// alone, each removal is `.here`, and no layer or lens edit is
    /// staged.
    func keepsTo(_ page: String) -> Bool {
        layers.isEmpty && deletedLayers.isEmpty && lenses == nil
            && reach.values.allSatisfy { picks in
                picks.values.allSatisfy { $0.reach == .listed([page]) }
            }
            && removal.values.allSatisfy { removals in
                removals.values.allSatisfy { $0 == .here }
            }
    }

    /// These edits with every pick of profile `old` naming `new`
    /// instead: a Save as New off the Starter hands the page's
    /// picks to the profile it made (#3644).
    func handing(_ old: String, to new: String) -> Self {
        func swap(_ names: Set<String>) -> Set<String> {
            names.contains(old)
                ? names.subtracting([old]).union([new]) : names
        }
        var edits = self
        edits.reach = reach.mapValues { rules in
            rules.mapValues { picked in
                var picked = picked
                switch picked.reach {
                case .shared(let joining):
                    picked.reach = .shared(joining: swap(joining))
                case .listed(let names):
                    picked.reach = .listed(swap(names))
                }
                return picked
            }
        }
        edits.removal = removal.mapValues { rules in
            rules.mapValues { removal in
                guard case .from(let names) = removal else {
                    return removal
                }
                return .from(swap(names))
            }
        }
        edits.layers = layers.mapValues { edit in
            var edit = edit
            if let held = edit.members?.profiles {
                edit.members?.profiles = swap(held)
            }
            return edit
        }
        edits.lenses?.reach = (lenses?.reach ?? [:]).mapValues(swap)
        return edits
    }
}

extension RuleRemoval {
    /// The trash's answer for every profile its label names
    /// (`RuleReachWords.removeEverywhere`): the ticked ones, where the
    /// draft picked a list.
    static func naming(
        ticked: RuleReach?,
        editing: String,
        of profiles: [String]
    ) -> Self {
        guard case .listed(let members)? = ticked else {
            return .everywhere
        }
        let named = members.union([editing])
        if named == [editing] { return .here }
        return named.isSuperset(of: profiles) ? .everywhere : .from(named)
    }
}

/// One layer's draft edit (#2022): the name it is stored under,
/// nil for a layer the draft created, and the profiles picked to
/// hold it.
struct LayerEdit: Equatable {
    var stored: String?
    var members: LayerMembers?

    /// Whether the edit changes nothing a Save would write.
    func isInert(at name: String) -> Bool {
        members == nil && (stored == nil || stored == name)
    }
}

/// Who holds a layer: the shared base (every profile created later
/// too) or not, and the profiles that have it.
struct LayerMembers: Equatable {
    var shared: Bool
    var profiles: Set<String>
}

/// Pure encoding of a draft onto the stored table: every app the
/// draft touched is re-applied from the edited profile's page.
enum RuleReachDraft {
    /// The reach an app has before the user picks one: its stored
    /// reach, or for a NEW rule, shared on the loaded profile and
    /// the edited profile alone on a stored one.
    static func defaultReach<V>(
        of key: String,
        in stored: RuleReachTable<V>,
        editing: String,
        isLoaded: Bool
    ) -> RuleReach {
        stored.defaultReach(of: key, editing: editing, isLoaded: isLoaded)
    }

    /// `stored` with the draft applied: `current` is the edited
    /// profile's values as the page holds them; `renamed` narrows a
    /// default reach where a rename turned the stored value into the
    /// page's (`RenameReach.reach`).
    static func encode<V>(
        _ stored: RuleReachTable<V>,
        current: [String: V],
        editing: String,
        isLoaded: Bool,
        reach: [String: RuleReach],
        removal: [String: RuleRemoval],
        renamed: (RuleReach, V?, V?, String) -> RuleReach = {
            reach,
            _,
            _,
            _ in reach
        }
    ) -> RuleReachTable<V> {
        var table = stored
        let keys = Set(current.keys)
            .union(stored.resolved(for: editing).keys)
            .union(reach.keys)
            .union(removal.keys)
        for key in keys.sorted() {
            let value = current[key]
            let picked = reach[key]
            guard
                picked != nil || removal[key] != nil
                    || value != stored.resolved(key, for: editing)
            else { continue }
            table.apply(
                key,
                value: value,
                reach: picked
                    ?? renamed(
                        defaultReach(
                            of: key,
                            in: stored,
                            editing: editing,
                            isLoaded: isLoaded
                        ),
                        stored.resolved(key, for: editing),
                        value,
                        key
                    ),
                removal: removal[key]
                    ?? .naming(
                        ticked: picked,
                        editing: editing,
                        of: stored.profiles
                    ),
                editing: editing
            )
        }
        return table
    }
}
