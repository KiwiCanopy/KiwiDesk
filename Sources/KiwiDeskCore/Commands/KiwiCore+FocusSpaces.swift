import Foundation

/// `focus_spaces`: shows several Spaces, one per area, in one
/// switch (#3821 ruling 7).
extension KiwiCore {
    /// From Lua, `args[0]` lists the Spaces as one table and
    /// `args[1]` optionally names the one that takes the focus; from
    /// the CLI, every argument is a Space. Without a named focus the
    /// focus stays in its area (#3821 ruling 6): the listed Space
    /// there takes it, and with none listed there it stays put.
    func focusSpaces(_ args: [JSONValue]) -> CommandResponse {
        let list: [JSONValue]
        var named: JSONValue?
        if case .array(let table)? = args.first {
            guard args.count <= 2 else {
                return .fail(
                    "expected a list of space ids and an optional focus"
                )
            }
            list = table
            named = args.count == 2 ? args[1] : nil
        } else {
            list = args
        }
        guard !list.isEmpty else {
            return .fail("expected a list of space ids")
        }
        var members: [SpaceID] = []
        for value in list {
            guard let raw = value.stringValue else {
                return .fail("expected a list of space ids")
            }
            let id = SpaceID(raw)
            guard state.workspaces[id] != nil else {
                return .fail("unknown space: \(raw)")
            }
            if !members.contains(id) { members.append(id) }
        }
        if let refusal = oneAreaEach(members) { return refusal }
        let focus: SpaceID
        if let named {
            guard let raw = named.stringValue else {
                return .fail("expected space id")
            }
            guard members.contains(SpaceID(raw)) else {
                return .fail("The focus must be one of the listed Spaces")
            }
            focus = SpaceID(raw)
        } else {
            focus = focusStaying(among: members)
        }
        switchSpace(
            to: focus,
            warp: focus != state.workspaces.activeSpace,
            alsoShowing: members.filter { $0 != focus }
        )
        return .ok()
    }

    /// Refuses a Space off every connected screen, or two sharing an
    /// area; nil where each has an area of its own.
    private func oneAreaEach(_ members: [SpaceID]) -> CommandResponse? {
        var holder: [PlacementID: SpaceID] = [:]
        for id in members {
            guard let area = state.workspaces.placement(of: id),
                state.workspaces[placement: area] != nil
            else {
                return .fail(
                    "A Space must lay out on a connected screen: \(id.raw)"
                )
            }
            if let first = holder[area] {
                return .fail(
                    "Each Space must lay out in an area of its own: "
                        + "\(first.raw) and \(id.raw) share one"
                )
            }
            holder[area] = id
        }
        return nil
    }

    /// The focus when none is named: the listed Space in the focused
    /// area, else the active Space, which stays; the first listed
    /// only where no Space is active.
    private func focusStaying(among members: [SpaceID]) -> SpaceID {
        guard let active = state.workspaces.activeSpace else {
            return members[0]
        }
        let here = state.workspaces.placement(of: active)
        return members.first { state.workspaces.placement(of: $0) == here }
            ?? active
    }
}
