import Foundation

/// What a pick on KiwiHub's Desktops side does (#1229). Each door
/// names only the Space and reads its screen at the press; a move is
/// always `move_to_space`, so no window leaves the Desktops the
/// screens show (#4233). The verbs name the window, so their own
/// gates refuse and no pick acts on a focus it did not mean.
extension KiwiCore {
    /// Moves `window` into `space`, and follows it where asked;
    /// whether the verb moved it.
    @discardableResult
    public func overviewMove(
        _ window: WindowID,
        into space: SpaceID,
        follow: Bool
    ) -> Bool {
        overviewSend(
            follow ? "move_to_space_and_follow" : "move_to_space",
            [.string(space.raw), .number(Double(window.raw))]
        )
    }

    /// Moves `window` into `space` and shows `lineup` there (#4472);
    /// whether the verb did.
    @discardableResult
    public func overviewMove(
        _ window: WindowID,
        into space: SpaceID,
        showing lineup: String
    ) -> Bool {
        overviewSend(
            Self.moveFollowingLineupCommand,
            [
                .string(space.raw), .string(lineup),
                .number(Double(window.raw)),
            ]
        )
    }

    /// Goes to `space`: directly where its screen shows a Desktop.
    /// Behind a full-screen Space (#3486) to the Space's last-focused
    /// window, else to the Desktop its screen holds behind it.
    public func overviewJump(to space: SpaceID, lastFocused: WindowID?) {
        let snapshot = desktopMemory.readDesktops()
        guard let screen = state.workspaces.display(of: space),
            let held = heldDesktop(on: screen, in: snapshot)
        else {
            overviewSend("focus_space", [.string(space.raw)])
            return
        }
        if let lastFocused {
            jump(to: .window(lastFocused))
        } else if let number = snapshot.number(of: held) {
            overviewSend("focus_desktop", [.number(Double(number))])
        }
    }

    /// One verb inside the user motion scope (#804); whether it ran.
    @discardableResult
    func overviewSend(_ verb: String, _ args: [JSONValue]) -> Bool {
        withUserMotion { execute(verb, args: args) }.isSuccess
    }
}
