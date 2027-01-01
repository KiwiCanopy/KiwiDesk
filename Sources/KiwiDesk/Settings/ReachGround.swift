import KiwiDeskCore

/// What a rule family's table says of a key whatever its value type: on
/// which ground a profile has it, and whose files an edit of it moved.
struct ReachGround {
    /// Whether the profile follows the shared value (#4448).
    let follows: (_ key: String, _ profile: String) -> Bool
    /// Whether the draft moved the key for no profile but this one, the
    /// shared value included.
    let staysWith: (_ key: String, _ profile: String) -> Bool

    init<V>(_ table: RuleReachTable<V>) {
        follows = { table.follows($0, $1) }
        staysWith = { key, profile in
            !table.baseTouched.contains(key)
                && table.touched.allSatisfy {
                    $0.key == profile || !$0.value.contains(key)
                }
        }
    }
}

extension RuleReachSnapshot {
    /// `family`'s ground; nil for the shortcuts, whose copies follow
    /// (#4299).
    func ground(of family: RuleFamily) -> ReachGround? {
        switch family {
        case .key: nil
        case .space: ReachGround(appRules)
        case .titledSpace: ReachGround(titledAppRules)
        case .float: ReachGround(floatRules)
        case .scroll: ReachGround(scrollGestures)
        case .gesture: ReachGround(gestures)
        case .history: ReachGround(spaceHistory)
        case .wrap: ReachGround(focusWrap)
        case .cycle: ReachGround(modeCycle)
        case .tile: ReachGround(tileRules)
        case .autoFloat: ReachGround(floatAutomatically)
        case .tilingStart: ReachGround(tilingStart)
        case .tilingOffHides: ReachGround(tilingOffHides)
        }
    }
}
