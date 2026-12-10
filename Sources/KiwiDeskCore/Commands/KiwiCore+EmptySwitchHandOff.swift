import AppKit
import Foundation

/// Where the keyboard focus goes after a switch onto a Space with
/// nothing to focus, read ahead of the other areas' float raises and
/// paid behind them (#463, #3826).
struct EmptySwitchHandOff {
    /// The desktop takes it: the previous focus is stashed.
    let yields: Bool
    /// The window holding the key, where it is still shown.
    let window: WindowID?
    /// The app in front ahead of the raises.
    let front: pid_t?
}

extension KiwiCore {
    /// A switch onto a space with nothing to focus leaves the
    /// PREVIOUS space's focused window key while it sits stashed
    /// offscreen — keystrokes keep going to an invisible window
    /// (#463). Hand focus to the desktop instead, the same
    /// orphan cleanup a move-out of the last window uses (#446),
    /// with the same teleport-gated yield behind it.
    ///
    /// Guarded to the exact hazard: `lastFocused` must be a
    /// non-sticky managed window now on a NON-visible space (a
    /// sticky window stays visible somewhere by design, #445),
    /// and — when the frontmost seam is wired — its app must
    /// still be the OS-frontmost one; if the user's real focus
    /// is an unmanaged app, stealing it for Finder would be
    /// worse than the swallowed keys. A visible float/sticky
    /// layer also skips (review): those windows are legitimate
    /// focus recipients, and their in-flight raise-activations
    /// would race the Finder activate — focus settling on a
    /// VISIBLE window never re-creates the #463 hazard. A float
    /// the WindowServer draws at no size is no recipient (#2850).
    private func emptySwitchOwesYield() -> Bool {
        guard
            let last = state.workspaces.lastFocused,
            let lastSpace = state.workspaces.space(of: last),
            !state.workspaces.visibleSpaces.contains(lastSpace),
            state.windows[last]?.isSticky != true,
            drawnFloatTargets().isEmpty
        else { return false }
        guard let frontmost = frontmostPIDProvider?() else { return true }
        return frontmost == state.windows[last]?.pid
    }

    func emptySwitchHandOff() -> EmptySwitchHandOff {
        let front = frontmostPIDProvider?()
        let visible = state.workspaces.visibleSpaces
        let window = state.workspaces.lastFocused.flatMap { id in
            guard let window = state.windows[id], window.pid == front,
                let space = state.renderSpace(of: window),
                visible.contains(space)
            else { return nil as WindowID? }
            return id
        }
        return EmptySwitchHandOff(
            yields: emptySwitchOwesYield(),
            window: window,
            front: front
        )
    }

    /// Pays `handOff` once `raised` landed: the desktop takes the
    /// focus, or a raise beside the active Space that took it gives
    /// it back, stamped as an echo so the report switches no Space.
    /// Stands down once the user moved on during the raises.
    func payEmptySwitch(_ handOff: EmptySwitchHandOff, raised: [WindowID]) {
        let pids = raised.compactMap { state.windows[$0]?.pid }
        let front = frontmostPIDProvider?()
        guard focusedWindowID == nil,
            front == handOff.front || front.map(pids.contains) == true
        else { return }
        if handOff.yields {
            desktopFocusYield?()
            return
        }
        // The active Space's own float is a focus recipient.
        guard let last = raised.last.flatMap({ state.windows[$0] }),
            state.renderSpace(of: last) != state.workspaces.activeSpace
        else { return }
        if let window = handOff.window, !raiseCrossesDesktops(window) {
            raiseWindow(window)
            zOrderRaiseEchoes[window] = wallClock()
        } else if let app = handOff.front, app != front {
            if let key = state.workspaces.lastFocused {
                zOrderRaiseEchoes[key] = wallClock()
            }
            openOrFocus.activate(app)
        }
    }
}
