import Foundation

/// A Desktop switch per screen (#1230 ruling 3, #4348): each screen
/// that switched files the Space it showed under the Desktop it left
/// and shows its arriving Desktop's, wherever the focus is and
/// whichever arm of `handleDesktopChange` runs. The profile stays
/// the main screen's alone (#888).
extension KiwiCore {
    /// The screen the main arm's departing Desktop lives on, read by
    /// its stamp: a number re-read in this reading may name another
    /// one. A shared Desktop is the main screen's; nil where the
    /// screen it names is not tracked.
    func departedScreen(
        of leaving: DesktopKey,
        in snapshot: DesktopSnapshot
    ) -> DisplayID? {
        if leaving.isIdentity, let left = snapshot.space(for: leaving) {
            return desktopScreen(left.displayUUID, in: snapshot)
        }
        return display(forUUID: snapshot.mainUUID)
    }

    /// The screen a Desktop's managed-display identifier names. With
    /// "Displays have separate Spaces" off every Desktop is shared
    /// and that identifier names no screen, so the main one answers:
    /// a departure files there, and the Desktop cue draws there.
    func desktopScreen(
        _ uuid: String,
        in snapshot: DesktopSnapshot
    ) -> DisplayID? {
        if let display = display(forUUID: uuid) { return display }
        return sharedDesktopKey(in: snapshot) != nil
            ? display(forUUID: snapshot.mainUUID) : nil
    }

    /// The shared managed-display id every Desktop sits under with
    /// "Displays have separate Spaces" off: the snapshot's sole key,
    /// and one neither a tracked screen nor the main screen's UUID
    /// answers to, so a screen not tracked yet is no shared key
    /// (#2770).
    func sharedDesktopKey(in snapshot: DesktopSnapshot) -> String? {
        guard let key = snapshot.soleDisplayKey,
            display(forUUID: key) == nil, key != snapshot.mainUUID
        else { return nil }
        return key
    }

    /// The departure half: what every switched screen but the main
    /// one shows, filed under the Desktop it left. Runs before the
    /// profile binding, whose load may change what a screen shows.
    ///
    /// The departing Desktop is resolved from the reading
    /// `switchedDisplays` already took, never a second one.
    func rememberSwitchedScreens(
        _ diff: DisplaySwitch,
        in snapshot: DesktopSnapshot
    ) {
        for screen in switchedScreens(diff, in: snapshot) {
            guard let leaving = snapshot.key(of: screen.left) else {
                continue
            }
            rememberLeaving(screen.display, leaving: leaving)
        }
    }

    /// The arrival half: moves each of those screens onto the Space
    /// its arriving Desktop shows, picked among its own. Runs after
    /// the profile binding and before the main screen's arrival, so
    /// the main screen's Space ends active. Whether it moved one.
    func showSwitchedScreens(
        _ diff: DisplaySwitch,
        in snapshot: DesktopSnapshot
    ) -> Bool {
        var moved = false
        for screen in switchedScreens(diff, in: snapshot) {
            let display = screen.display
            guard let arriving = snapshot.currentKey(on: screen.uuid),
                let target = virtualSpaceTarget(
                    for: arriving,
                    among: state.workspaces.spaces(on: display),
                    in: snapshot
                )
            else { continue }
            showArriving(target, on: display, as: arriving, in: snapshot)
            moved = true
        }
        return moved
    }

    /// The switched screens but the main one. A shared Desktop's id
    /// names no screen, and one with no reading before this switched
    /// from nothing; neither is listed.
    private func switchedScreens(
        _ diff: DisplaySwitch,
        in snapshot: DesktopSnapshot
    ) -> [(uuid: String, display: DisplayID, left: SkyLight.SpaceID)] {
        diff.changed.compactMap { uuid in
            guard uuid != snapshot.mainUUID,
                let display = display(forUUID: uuid),
                let left = diff.previous[uuid]
            else { return nil }
            return (uuid, display, left)
        }
    }
}
