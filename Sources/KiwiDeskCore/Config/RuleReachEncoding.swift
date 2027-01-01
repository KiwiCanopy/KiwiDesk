import Foundation

extension RuleRemoval {
    /// The trash's answer for every profile its label names
    /// (`RuleReachWords.removeEverywhere`): the ticked ones, where the
    /// draft picked a list.
    public static func naming(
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

    /// `naming` for a rule table, whose files may have the rule on
    /// another ground than the ticks (#4448): a shared tick goes with
    /// the removal (#4590), and a ticked list of every profile names
    /// them, since some may follow the base and others own the value.
    public static func namingRule(
        ticked: RuleReach?,
        editing: String,
        of profiles: [String]
    ) -> Self {
        if case .shared(let joining)? = ticked {
            return .shared(joining: joining)
        }
        let removal = naming(ticked: ticked, editing: editing, of: profiles)
        guard removal == .everywhere, ticked != nil else { return removal }
        return .from(Set(profiles))
    }
}

/// Pure encoding of a draft onto the stored table: every app the
/// draft touched is re-applied from the edited profile's page.
public enum RuleReachDraft {
    /// The reach an app has before the user picks one: its stored
    /// reach, or for a NEW rule, shared on the loaded profile and
    /// the edited profile alone on a stored one.
    public static func defaultReach<V>(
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
    public static func encode<V>(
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
                    ?? .namingRule(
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
