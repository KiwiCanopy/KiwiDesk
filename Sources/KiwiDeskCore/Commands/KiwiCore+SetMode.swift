import Foundation

/// `set_mode`: a Space's layout, as the CLI and Lua set it.
extension KiwiCore {
    func setMode(
        _ args: [JSONValue]
    ) -> CommandResponse {
        let spaceID: SpaceID?
        let modeArg: JSONValue?
        if args.count >= 2 {
            spaceID = args[0].stringValue.map { SpaceID($0) }
            modeArg = args[1]
        } else {
            spaceID = state.workspaces.activeSpace
            modeArg = args.first
        }
        guard let spaceID,
            let raw = modeArg?.stringValue,
            let mode = LayoutMode(rawValue: raw)
        else {
            return .fail("expected [space,] mode")
        }
        ensureCommandSpace(spaceID, layout: mode)
        state.keepHeldLast()
        setSpaceMode(spaceID, mode, keepingSizes: false)
        // Forced: an explicit config apply (AGENTS.md §5),
        // like the layoutCommand dispatch.
        retile(pass: .apply)
        return .ok()
    }
}
