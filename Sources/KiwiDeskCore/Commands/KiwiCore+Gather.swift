import Foundation

/// `gather` (#1510): every window of an app into the Space the
/// user is on, filed through the one `fileMembership`. A window on
/// a Desktop no screen shows stays there (#4233). Nothing launches:
/// an app with no window to gather is cued and refused.
extension KiwiCore {
    func gather(_ args: [JSONValue]) -> CommandResponse {
        guard let bundleID = args.first?.stringValue?.lowercased()
        else { return .fail("expected app bundle id") }
        guard let target = state.workspaces.activeSpace else {
            return .fail("no active Space to gather into")
        }
        let local = gatherableWindows(bundleID: bundleID, into: target)
        guard !local.isEmpty else {
            guard windowsElsewhere(bundleID: bundleID).isEmpty else {
                cueOnFocusedWindow(
                    .cannotMoveHereOtherDesktop,
                    verb: "gather"
                )
                return .fail(
                    "every \(bundleID) window outside this Space is on "
                        + "another Desktop"
                )
            }
            cueOnFocusedWindow(
                .nothingToGather(app: gatherAppName(bundleID)),
                verb: "gather"
            )
            return .fail("no \(bundleID) window outside this Space")
        }
        // The filing moves the key; the focus below is told what it
        // left, or a shown area's floats stay under it (#3850).
        let held = state.workspaces.lastFocused
        for id in local {
            fileMembership(
                id,
                into: target,
                from: state.workspaces.space(of: id)
            )
        }
        onLog(
            "gather: \(bundleID) — \(local.count) window(s) filed into "
                + "space \(target.raw)"
        )
        // The first gathered window is the focus, raised and keyed
        // the way a window moved INTO the active Space is — the
        // state trackers alone would leave the ring on a window
        // macOS never focused (#292's anchor).
        if let first = local.first {
            focusWindow(
                first,
                refocusRetile: false,
                warp: true,
                leaving: held
            )
            retile(animated: true)
        }
        return .ok()
    }

    /// The app's tracked windows outside `target`, in Space order
    /// then slot order — the Space Bar's reading order. A native
    /// fullscreen window keeps its own Space (#670), and a sticky
    /// move the #445 gate refuses stays where it is, as does a slow
    /// app's window still tracked after its Desktop left (#4233).
    func gatherableWindows(
        bundleID: String,
        into target: SpaceID
    ) -> [WindowID] {
        let landing = landingDisplay(of: target)
        return state.workspaces.allSpaces
            .filter { $0.id != target }
            .flatMap(\.windows)
            .filter { id in
                guard let window = state.windows[id],
                    window.appBundleID?.lowercased() == bundleID,
                    !window.isFullscreen, !windowIsAway(id)
                else { return false }
                return !stickyMoveRefused(
                    id,
                    to: target,
                    landingOn: landing
                )
            }
    }

    private func gatherAppName(_ bundleID: String) -> String {
        state.windows.all.first {
            $0.appBundleID?.lowercased() == bundleID
        }?.appName ?? bundleID
    }
}
