import Foundation

/// The last argument of a command whose value a profile may keep for
/// itself (#4424): the live profile alone, or the shared value every
/// profile without its own follows.
public enum SettingReach: String, CaseIterable, Sendable {
    case profile
    case shared
}

/// Where a command's `reach` may stand.
struct ReachSlot: Sendable, Equatable {
    /// The first position a trailing `profile` or `shared` is read as
    /// the reach: past a gesture's layer, which may have either name.
    let first: Int
    /// The arguments it takes besides; nil for one per layout.
    let others: Int?
}

/// What a write at one reach answers.
enum ReachWrite {
    /// `held`: the live profile already kept a value of its own, so a
    /// shared write changes nothing now.
    case wrote(held: Bool)
    case refused(CommandResponse)
}

/// The one parser and the one answer of the ten commands (#4424).
extension KiwiCore {
    /// The commands taking a `reach`; `SettingReachRosterTests` holds
    /// it against their records.
    nonisolated static let reachSlots: [String: ReachSlot] = [
        "set_focus_wrap": ReachSlot(first: 1, others: 1),
        "set_space_history": ReachSlot(first: 1, others: 1),
        "set_mode_cycle": ReachSlot(first: 1, others: nil),
        "set_float_automatically": ReachSlot(first: 1, others: 1),
        "scroll_gesture.set_natural_scrolling":
            ReachSlot(first: 1, others: 2),
        "scroll_gesture.set_long_swipes": ReachSlot(first: 1, others: 1),
        "gesture.bind": ReachSlot(first: 4, others: 4),
        "gesture.unbind": ReachSlot(first: 3, others: 3),
        "tiling.set_off_hides_borders": ReachSlot(first: 1, others: 1),
        "tiling.set_off_hides_bars": ReachSlot(first: 1, others: 1),
    ]

    /// Runs `write` with the reach taken off `args`. Left out, it is
    /// the live profile; without one, or while `init.lua` loads, the
    /// shared value, and there a named `profile` is refused.
    func withReach(
        _ command: String,
        _ args: [JSONValue],
        _ write: ([JSONValue], SettingReach) -> ReachWrite
    ) -> CommandResponse {
        guard let slot = Self.reachSlots[command] else {
            return .fail("unknown command: \(command)")
        }
        var rest = args
        while rest.last == .null { rest.removeLast() }
        var named: SettingReach?
        if rest.count > slot.first,
            let reach = rest.last?.stringValue.flatMap(SettingReach.init)
        {
            named = reach
            rest.removeLast()
        }
        while rest.last == .null { rest.removeLast() }
        if let others = slot.others, rest.count > others {
            return .expected(SettingReach.self)
        }
        let hasProfile = profiles.currentName != nil
        if named == .profile {
            guard !configLoading else {
                return .fail("init.lua sets the shared value as it loads")
            }
            guard hasProfile else { return .fail("no profile is loaded") }
        }
        let reach =
            named ?? (hasProfile && !configLoading ? .profile : .shared)
        switch write(rest, reach) {
        case .refused(let response): return response
        case .wrote(let held):
            return reachAnswer(reach, inEffect: reach == .profile || !held)
        }
    }

    /// What was changed, as structure; the CLI words the note.
    func reachAnswer(
        _ reach: SettingReach,
        inEffect: Bool = true
    ) -> CommandResponse {
        .ok(
            .object([
                "reach": .string(reach.rawValue),
                "profile": profiles.currentName.map { .string($0) } ?? .null,
                "in_effect": .bool(inEffect),
            ])
        )
    }
}
