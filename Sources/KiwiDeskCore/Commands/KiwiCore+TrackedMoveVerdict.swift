import Foundation

/// The tracked window's half of `overviewMoveRefusal`: each verb's own
/// gates in its own order, with no pill, since KiwiHub stands over
/// the window and shows the reason in its footer. The Space parse
/// (`resolveSpaceTarget`) is left to the verb: its refusals draw no
/// pill, and KiwiHub then says only that the window did not move.
extension KiwiCore {
    func trackedMoveRefusal(
        _ window: WindowID,
        toDesktop native: SkyLight.SpaceID,
        into space: SpaceID?,
        follow: Bool
    ) -> OverviewMoveRefusal? {
        let snapshot = desktopMemory.readDesktops()
        if let space, !movesByDesktopVerb(window, to: native, in: snapshot) {
            return spaceMoveVerdict(window, to: space, follow: follow)
        }
        guard canMoveToDesktops else { return .noDesktopBridge }
        guard let number = snapshot.number(of: native),
            Self.desktopTarget(number: number, in: snapshot) != nil
        else { return .unreachable }
        if let refusal = desktopMoveVerdict(window) { return refusal }
        // A bare Desktop move files no membership, so a sticky window
        // takes it.
        guard let space else { return nil }
        return stickyMoveBlock(
            window,
            to: space,
            landingOn: desktopMoveLanding(of: space)
        ) == nil ? nil : .sticky
    }

    /// `move_to_space`'s gates. A window of an app with more windows
    /// moves here; a pocket window that is out is on every Space, so
    /// it answers as sticky.
    private func spaceMoveVerdict(
        _ window: WindowID,
        to space: SpaceID,
        follow: Bool
    ) -> OverviewMoveRefusal? {
        switch spaceMoveBlock(window) {
        case .pocketed: return .pocketed
        case .fullScreen:
            return .fullScreenKeepsSpace(window: windowTitle(window))
        case nil: break
        }
        let landing = landingDisplay(of: space, origin: .act(in: actArea))
        if stickyMoveBlock(window, to: space, landingOn: landing) != nil {
            return .sticky
        }
        return state.workspaces.space(of: window) == space
            && ownSpaceRefuses(space, follow: follow)
            ? .alreadyIn(window: windowTitle(window)) : nil
    }
}
