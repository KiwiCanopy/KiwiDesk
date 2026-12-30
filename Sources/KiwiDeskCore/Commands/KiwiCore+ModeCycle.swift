import Foundation

/// The live layout cycle and the setting it is walked by (#453),
/// shaped as `SpaceHistoryState` (#1655).
struct ModeCycleState {
    /// The global base: `gui.json`'s, or what `init.lua`'s
    /// `set_mode_cycle` declared.
    var base = ModeCycle.defaultList
    /// The live profile's sparse override; nil follows the base.
    var profileOverride: [LayoutMode]?

    var list: [LayoutMode] { profileOverride ?? base }
}

/// `cycle_mode` and `set_mode_cycle` (#453): the focused Space
/// steps to the next layout in the user's list, through
/// `set_mode`'s own write so the Layout menu's not-saved state and
/// Keep (#1179) follow a keyed change like a menu pick.
extension KiwiCore {
    /// Steps the focused Space — the one `set_mode` without a
    /// Space names — and never creates one.
    func cycleMode(_ args: [JSONValue]) -> CommandResponse {
        let direction: ModeCycleDirection
        if let first = args.first {
            guard let raw = first.stringValue,
                let named = ModeCycleDirection(rawValue: raw)
            else { return .expected(ModeCycleDirection.self) }
            direction = named
        } else {
            direction = .next
        }
        guard let space = state.workspaces.activeSpace,
            let current = state.workspaces[space]?.mode
        else { return .fail("no focused Space") }
        guard
            let next = ModeCycle.step(
                from: current,
                in: modeCycle.list,
                direction: direction
            )
        else { return .fail("the layout cycle is empty") }
        let response = setMode([
            .string(space.raw), .string(next.rawValue),
        ])
        if response.isSuccess { payModeCue(space) }
        return response
    }

    /// `set_mode_cycle({...})`: the list the cycle walks, in order
    /// — at least two layouts, each once — as one list (a Lua table
    /// or its JSON) or one argument per layout; the live profile's or
    /// the base, until the files are next applied (#4424).
    func setModeCycle(_ args: [JSONValue]) -> CommandResponse {
        withReach("set_mode_cycle", args, writeModeCycle)
    }

    private func writeModeCycle(
        _ args: [JSONValue],
        _ reach: SettingReach
    ) -> ReachWrite {
        let items: [JSONValue]
        if let list = args.first?.arrayValue, args.count == 1 {
            items = list
        } else {
            items = args
        }
        let raws = items.compactMap(\.stringValue)
        let modes = raws.compactMap(LayoutMode.init(rawValue:))
        guard modes.count == items.count else {
            return .refused(.expected(LayoutMode.self))
        }
        guard ModeCycle.isValid(modes) else {
            return .refused(
                .fail(
                    "expected at least \(ModeCycle.minimumCount) "
                        + "different layouts"
                )
            )
        }
        let held = modeCycle.profileOverride != nil
        switch reach {
        case .profile: modeCycle.profileOverride = modes
        case .shared: modeCycle.base = modes
        }
        return .wrote(held: held)
    }

    /// The resolve: the base with the live profile's override on
    /// top. A config load passes the base it read; a profile apply
    /// passes nil and keeps the base in hand, which under a
    /// Lua-owned config is what `init.lua` declared.
    func applyModeCycle(
        base: [LayoutMode]? = nil,
        profile: [LayoutMode]?
    ) {
        if let base { modeCycle.base = base }
        modeCycle.profileOverride = profile
    }
}
