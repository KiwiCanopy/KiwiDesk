import AppKit
import Foundation

/// OS-level "focused display" enforcement (#446).
///
/// KiwiDesk's state already tracks a per-display active space
/// (`WorkspaceManager.activeSpace(on:)`), but nothing moved the
/// *focused* display when the user clicked an empty desktop on
/// another monitor — only a window-focus event did. So a new
/// window, a global sticky, and every "current space" command
/// stayed on the previous monitor until a window there was
/// clicked. This bridges the gap with a single cheap check per
/// click (see `MouseTracker.onLeftMouseDown`).
extension KiwiCore {
    /// Moves the focused display to the monitor under a bare
    /// left click, so `activeSpace` follows the cursor across
    /// monitors even when the click lands on empty desktop.
    ///
    /// `cocoaPoint` is the press location in Cocoa screen
    /// coordinates (the space `NSScreen.frame`/`visibleFrame`
    /// live in). A no-op on a single unsplit monitor, and whenever
    /// the clicked area already shows the active Space (#3517).
    func followDisplayUnderClick(at cocoaPoint: CGPoint) {
        // A native desktop (Mission Control) transition re-reports
        // clicks against windows being re-tracked; don't flip the
        // focused display mid-restore (cf. scheduleFocusFollow).
        guard
            Date().timeIntervalSince(lastDesktopSwitch)
                > DesktopSwitch.settle
        else { return }
        // Only a click inside a screen's VISIBLE frame re-homes:
        // that area excludes the menu bar and a shown Dock, so
        // clicking either never moves the focused display.
        // KiwiDesk's own bar overlays are exempt for free — a
        // global monitor never sees events routed to our own
        // windows.
        guard
            let screen = ScreenList.all.first(where: {
                GeometryUtils.visibleFrame(of: $0)
                    .contains(cocoaPoint)
            }),
            let display = screen.kiwiDisplayID
        else { return }
        // A split screen's other area is a target too (#3517).
        guard
            display != focusedScreen
                || state.workspaces.placements(of: display).count > 1
        else { return }
        let axPoint = GeometryUtils.axPoint(cocoaPoint)
        // Move focus to the shown space of the area clicked. Nothing
        // to do if it has no assigned space, or its space is already
        // the active one (single-display collapse).
        guard
            let target = shownSpace(atAX: axPoint, on: display),
            target != state.workspaces.activeSpace
        else { return }
        // An auto-hidden Dock reserves no visible frame, so a Dock
        // click passes the check above: ask what was hit instead —
        // after the cheap checks, since it reads the window list.
        guard
            !Self.pressHitsDock(
                at: axPoint,
                in: frontStack()
            )
        else { return }
        // A bare desktop click deliberately leaves key focus on the
        // desktop, so no window is raised — forcing one forward
        // would fight it. This also fires on a cross-display
        // *window* click, redundantly with the AX focus-follow
        // path; the switch is idempotent (`target != activeSpace`
        // guards the repeat) so the overlap is harmless. No #412
        // float raise: the target is already shown, so nothing
        // was stashed (#1727).
        applyFocusedSpaceSwitch(to: target)
    }

    /// Whether the front window under `point` (AX space) in
    /// `stack` is the Dock's — KiwiDesk's chrome looked past, since
    /// a moving ring's panel spans its screen (#1937).
    static func pressHitsDock(
        at point: CGPoint,
        in stack: [FrontWindow]
    ) -> Bool {
        let front = withoutOwnChrome(stack).first {
            $0.frame.contains(point)
        }
        return front?.layer == Int(CGWindowLevelForKey(.dockWindow))
    }

    /// Commits a focused-display / space switch to `space`: makes
    /// it the active space, force-retiles honouring the
    /// space-change animation (§5: an explicit switch forces past
    /// the "already there" tolerance check), and tells the bars.
    /// The shared tail of the empty-desktop display follow (#446)
    /// and the AX focus-follow (`scheduleFocusFollow`, #22) — each
    /// caller adds its own raise / warp / settle afterwards.
    func applyFocusedSpaceSwitch(to space: SpaceID) {
        recordingSwitch { state.workspaces.activate(space) }
        spaceSwitchRetile(asSwitch: true)
        emitSpaceChange()
    }

    /// The follow-shaped switch: activate `target`, focus and
    /// raise `id` there, and arm the switch settle — shared by
    /// `moveWindow(follow: true)`, the launch cycle (#637) and
    /// the launch follow (#1599).
    /// The ORDER is the load-bearing part, which is why this is
    /// one copy: the frontmost pid is captured before the raise
    /// can change it (the settle's dropped-activate detection,
    /// #463); the focus skips its own retile because the
    /// switch retile below owns placement — a
    /// second retile would spring windows from stale
    /// stash-corner frames (#11); and the settle is armed after
    /// the emit so subscribers see the switch before its
    /// re-assert.
    /// (`handFollowFocus` below is this sequence's deliberate
    /// partial twin, #1007 — a step added or reordered here
    /// likely belongs there too.) The landing lifts the float
    /// layer above the tiled plane as `focusSpace` does (#412),
    /// after the retile placed it — for every caller (#1727).
    /// `leaving` names the screen and front app a caller read
    /// before it activated `target` itself (#3191); nil reads them.
    /// `stateChange` names the windows a float trade changed (#2887).
    /// `byUser: false` is a follow the user did not ask for, which is
    /// no switch to revert (#3821 ruling 24).
    func followSwitch(
        to target: SpaceID,
        focusing id: WindowID,
        arriving: Bool = false,
        leaving: (screen: DisplayID?, frontmost: pid_t?)? = nil,
        stateChange: Set<WindowID> = [],
        byUser: Bool = true
    ) {
        let priorFrontmost =
            leaving.map(\.frontmost)
            ?? frontmostPIDProvider?()
        let priorScreen = leaving.map(\.screen) ?? focusedScreen
        // A launch follow arrives with its rule's undeclared Space
        // filed but unplaced: place it before the slide reads it.
        placeUnplacedSpaces()
        let slide = spaceSlideIntent(to: target)
        if byUser {
            recordingSwitch { state.workspaces.activate(target) }
        } else {
            state.workspaces.activate(target)
        }
        // After the raise, as `focusWindow`'s own warp; a focus the
        // #1345 gate refused moves no pointer.
        if focusWindow(id, refocusRetile: false, warp: false) {
            warpForSwitch(to: target, focusing: id, leaving: priorScreen)
        }
        emitSpaceChange()
        scheduleSpaceSettle(
            target,
            priorFrontmost: priorFrontmost
        )
        spaceSwitchRetile(
            asSwitch: true,
            newcomer: arriving ? id : nil,
            slide: slide,
            stateChange: stateChange
        )
        raiseLandingFloats(thenFocus: id)
    }

    /// Pay the focus a `move_to_desktop_and_follow` owes the
    /// window it sent to a Desktop nobody was showing (#1007),
    /// at the moment that window re-materializes — which is the
    /// definition of when it becomes addressable again.
    ///
    /// The claim is keyed to the ARRIVING window rather than to
    /// the reveal, so an unrelated switch inside the drain window
    /// cannot pay the debt and yank focus mid-swipe (review).
    /// A no-op when nothing is owed, which is every other
    /// arrival.
    ///
    /// **A follow is a space switch, not a focus call.** An
    /// earlier draft focused the window without activating its
    /// space, which left `focusedWindowID` — the implicit target
    /// of nearly every command — naming the anchor of the space
    /// the user had just left, and emitted no `space_change` for
    /// anything subscribed to one (review, #1007).
    ///
    /// Three of `followSwitch`'s six above, deliberately: the
    /// retile and the space settle belong to the caller, and the
    /// caller here is the event fold, which retiles for the
    /// arrival itself.
    func payFollowedFocus(arrived window: WindowID) {
        guard
            followFocus.claim(if: { $0 == window }) != nil
        else { return }
        guard let destination = state.workspaces.space(of: window)
        else {
            onLog(
                "follow: w\(window.raw) arrived in no space — "
                    + "focus debt dropped"
            )
            return
        }
        handFollowFocus(to: window, in: destination)
    }

    /// The hand-off both follow arms share (#1007): a follow is
    /// a space SWITCH, not a bare focus — activate, focus, emit
    /// — because a bare focus leaves `focusedWindowID`, the
    /// implicit target of nearly every command, naming the space
    /// the user just left. A deliberate partial twin of
    /// `followSwitch` (three of its six steps): the retile
    /// belongs to the callers, which retile for their own
    /// reasons — the arrival's fold, or the re-home that ran
    /// before the already-shown arm. The #412 float raise is
    /// absent with it: it must follow the retile this twin does
    /// not own, and neither arm lands on a Space it un-stashes —
    /// the paid arrival rides a native Desktop reveal, the other
    /// arm's Space is already shown (#1727). `focusWindow` owes
    /// its per-focus raise here as anywhere, also where only the
    /// key leaves another area's tile (#3826). A window with no
    /// focus to keep or a Space to un-stash taking `followSwitch`
    /// (#2888). The #463 dropped-activate
    /// SETTLE is deliberately absent on both: the paid arrival
    /// rides a native switch whose own desktop settle re-asserts
    /// the active space's focus 600 ms later, and the
    /// already-shown hand-off runs with the OS half already
    /// right (the window kept key focus through the move), so
    /// there is no cooperative activate to drop.
    /// `warp: false` is hover focus's, whose pointer is the cause
    /// and whose own retile follows (#1869). Its raise asks
    /// another app to activate with no click behind it, as a
    /// focus key's does, and owes no settle by the same ruling: a
    /// dropped activation is the focus key's residue, not a
    /// Desktop's.
    func handFollowFocus(
        to window: WindowID,
        in destination: SpaceID,
        warp: Bool = true
    ) {
        let priorScreen = focusedScreen
        state.workspaces.activate(destination)
        // The screen handoff as `followSwitch`'s (#2548); hover
        // passes false, its pointer being the cause.
        if focusWindow(window, refocusRetile: false, warp: false), warp {
            warpForSwitch(
                to: destination,
                focusing: window,
                leaving: priorScreen
            )
        }
        emitSpaceChange()
        onLog(
            "follow: focus handed to w\(window.raw) in space "
                + "\(destination.raw)"
        )
    }

    /// Finder's bundle id, lower-cased as `ManagedWindow` stores it.
    static let finderBundleID = "com.apple.finder"

    /// Hands key focus to the desktop when a move empties the
    /// focused display's space (#446). macOS exposes no "focus the
    /// empty desktop" API, so we activate Finder (the desktop's
    /// owner) — but only when doing so cannot teleport the user to
    /// another Space (option 3, per ui-designer):
    ///   • Finder has no document windows anywhere → clean activate,
    ///     the desktop simply becomes frontmost.
    ///   • Finder has a window on a currently-visible space (any
    ///     display) → activate surfaces it on-screen, no switch.
    ///   • Finder's windows live only on non-visible spaces →
    ///     SKIP. Activating would jump Spaces (the "switch to a
    ///     Space with open windows" setting); leaving focus to
    ///     swallow keystrokes matches stock macOS's "last window
    ///     closed, no key window" state and is recoverable with a
    ///     click. This is the installed `desktopFocusYield`.
    /// Finder whose only windows are *minimized* also skips (it is
    /// off-screen, indistinguishable from other-space via the
    /// WindowServer) — an over-conservative but safe missed
    /// activation, not a teleport.
    func yieldFocusToDesktop() {
        guard
            let finder = NSRunningApplication.runningApplications(
                withBundleIdentifier: Self.finderBundleID
            ).first
        else { return }
        guard AXHelper.activationStaysHere(pid: finder.processIdentifier)
        else { return }
        noteOwnActivation(finder.processIdentifier)
        finder.activate()
    }
}
