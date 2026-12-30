import KiwiDeskCore

/// How far a row reaches, and who said so: the user with a tick, or a
/// move that carried the row's reach to another key (#4441, ▸ Ruling).
/// A tick wins over a rename. A carried reach is the one the row has
/// without any, narrowed where it is read (`SettingsModel.picked`), so
/// no rename is taken for a tick.
struct ReachPick: Equatable {
    var reach: RuleReach
    var isCarried = false

    static func listed(_ members: Set<String>) -> Self {
        Self(reach: .listed(members))
    }

    static func shared(joining: Set<String>) -> Self {
        Self(reach: .shared(joining: joining))
    }
}

extension SettingsModel {
    /// The reach the draft holds for `row`, nil for none: a tick as it
    /// is, a carried one less the profiles a rename keeps it from. Read a
    /// row that can move here, never from `reachEdits.reach`.
    func picked(_ row: ReachSubject, isBack: Bool = false) -> RuleReach? {
        guard let pick = reachEdits.reach[row.family]?[row.key] else {
            return nil
        }
        return settled(pick, of: row, isBack: isBack)
    }

    /// The ticks of a family whose rows keep their keys.
    func ticks(_ family: RuleFamily) -> [String: RuleReach] {
        (reachEdits.reach[family] ?? [:]).mapValues(\.reach)
    }

    /// `pick` as `picked` reads it.
    func settled(
        _ pick: ReachPick,
        of row: ReachSubject,
        isBack: Bool = false
    ) -> RuleReach {
        guard pick.isCarried, let origin = storedRule(of: row) else {
            return pick.reach
        }
        return renamed(
            pick.reach,
            from: origin,
            to: row,
            by: renameReach,
            isBack: isBack
        )
    }
}
