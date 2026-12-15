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
    /// The app an earlier raise lent the front, recorded here since
    /// these raises release that raise's stamps.
    let lentTo: pid_t?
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
    /// the WindowServer draws at no size is no recipient (#2850),
    /// nor is one drawn on another shown Space (#3826).
    private func emptySwitchOwesYield() -> Bool {
        guard
            let last = state.workspaces.lastFocused,
            let lastSpace = state.workspaces.space(of: last),
            !state.workspaces.visibleSpaces.contains(lastSpace),
            state.windows[last]?.isSticky != true,
            let active = activeSpace,
            !drawnFloatTargets().contains(where: {
                rendersFloat($0, on: active)
            })
        else { return false }
        guard let frontmost = keyAppPID() else { return true }
        return frontmost == state.windows[last]?.pid
    }

    /// Whether a raise still draining lent `front` the front: the key
    /// stays the last focus's until that raise hands it back.
    private func frontIsLent(_ front: pid_t?) -> Bool {
        guard zOrderRestoresInFlight > 0, let front else { return false }
        return zOrderRaiseEchoes.keys.contains {
            state.windows[$0]?.pid == front
        }
    }

    /// The app holding the key, read past a running raise.
    private func keyAppPID() -> pid_t? {
        let front = frontmostPIDProvider?()
        guard frontIsLent(front),
            let key = state.workspaces.lastFocused,
            let pid = state.windows[key]?.pid
        else { return front }
        return pid
    }

    /// `yielding` is false at a Desktop settle, whose arrival already
    /// decided who takes the keys.
    func emptySwitchHandOff(yielding: Bool = true) -> EmptySwitchHandOff {
        let shown = frontmostPIDProvider?()
        let front = keyAppPID()
        let window = state.workspaces.lastFocused.flatMap { id in
            state.windows[id]?.pid == front && isOnShownSpace(id)
                ? id : nil
        }
        return EmptySwitchHandOff(
            yields: yielding && emptySwitchOwesYield(),
            window: window,
            front: front,
            lentTo: frontIsLent(shown) ? shown : nil
        )
    }

    /// Whether a Space some screen or area shows draws the window.
    func isOnShownSpace(_ id: WindowID) -> Bool {
        guard let window = state.windows[id],
            let space = state.renderSpace(of: window)
        else { return false }
        return state.workspaces.visibleSpaces.contains(space)
    }

    /// Pays `handOff` once `raised` landed: the desktop takes the
    /// focus, or a raise beside the active Space that took it gives
    /// it back, stamped as an echo so the report switches no Space.
    /// Stands down once the user moved on during the raises, or a
    /// window macOS reported since holds the key (#3857).
    func payEmptySwitch(_ handOff: EmptySwitchHandOff, raised: [WindowID]) {
        let front = frontmostPIDProvider?()
        let lent =
            (front != nil && front == handOff.lentTo)
            || raised.contains { state.windows[$0]?.pid == front }
        guard desktopYieldStands(anchor: nil, record: nil),
            front == handOff.front || lent
        else { return }
        if handOff.yields {
            yieldToDesktop()
            return
        }
        if let last = raised.last.flatMap({ state.windows[$0] }) {
            // The active Space's own float is a focus recipient.
            guard
                state.renderSpace(of: last)
                    != state.workspaces.activeSpace
            else { return }
        } else if !lent {
            return
        }
        // Neither may switch the Desktop (#1345), nor the window hold
        // the key where a newer switch stashed it (#463).
        if let window = handOff.window {
            guard !raiseCrossesDesktops(window), isOnShownSpace(window)
            else { return }
            raiseWindow(window)
            zOrderRaiseEchoes[window] = wallClock()
        } else if let app = handOff.front,
            openOrFocus.activationStaysHere(app)
        {
            // Never skipped for `app` reading as front already: the
            // raise's activation may still be on its way.
            if let key = state.workspaces.lastFocused,
                state.windows[key]?.pid == app
            {
                zOrderRaiseEchoes[key] = wallClock()
            }
            activateApp(app)
        }
    }

    /// Whether a float raise's echo took the focus off what the
    /// active Space shows: off a focus of its own, or, on a Space with
    /// none, onto a window drawn elsewhere (#3826).
    func raiseEchoTookFocus(_ id: WindowID, _ effects: AppliedEffects) -> Bool
    {
        if let before = effects.focusBefore { return before != id }
        guard effects.trackersBefore != nil, let window = state.windows[id]
        else { return false }
        return state.renderSpace(of: window) != state.workspaces.activeSpace
    }
}
