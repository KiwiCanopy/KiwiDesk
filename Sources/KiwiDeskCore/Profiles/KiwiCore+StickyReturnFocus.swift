import Foundation

/// A sticky window's focus on a Desktop return (#1564, #4233).
/// Reach is a carry that lands after macOS restored the arriving
/// Desktop's own focus, so the focus a Desktop was LEFT with,
/// when it was a carried sticky window, is filed at the
/// departure, owed at the return and paid at the settle — unless
/// a click since the switch chose another window. A sticky window
/// that stays on its Desktop takes the same debt where it was left
/// focused away from its home Space: #1207's memory is keyed by
/// that Space, so the return would owe nothing.
extension KiwiCore {
    /// The departure half of the switch handler: the Space the
    /// Desktop being left was showing (#888), and the sticky
    /// window its last honored focus was, carried or visiting. Read
    /// while `lastDesktopSpace` still names the Desktop left.
    func rememberDeparture(of active: SpaceID, leaving: DesktopKey) {
        rememberVirtualSpace(active, leaving: leaving)
        guard let native = desktopMemory.lastDesktopSpace else { return }
        let carried = stickyReachCarried()
        desktopMemory.stickyLeft[native] =
            desktopMemory
            .lastHonoredOn[native]
            .flatMap {
                carried.contains($0)
                    || visitorLeft($0, on: active, native: native)
                    ? $0 : nil
            }
    }

    /// Whether `id` is a sticky window focused on `active`, the Space
    /// the departed screen showed, with its home elsewhere. One whose
    /// home holds the focus on another screen is no visitor: a shared
    /// Desktop is left from there too (#4348). A fast app's window has
    /// left state before the handler runs, so the away ledger answers
    /// for it.
    private func visitorLeft(
        _ id: WindowID,
        on active: SpaceID,
        native: SkyLight.SpaceID
    ) -> Bool {
        let focused = state.workspaces.activeSpace ?? active
        guard desktopMemory.honoredFocus[active]?[native] != id,
            desktopMemory.honoredFocus[focused]?[native] != id
        else { return false }
        if let window = state.windows[id] { return window.isSticky }
        return state.awayWindows[id].map(awayIsSticky) ?? false
    }

    /// Owes the sticky window the arriving `native`
    /// Desktop was left with — `oweReturningFocus` cleared the
    /// last debt and ruled the follow's precedence first. macOS's
    /// own restore report, which beats the handler, has already
    /// overwritten the memory; the departure's filing survives it.
    /// One that stayed may not be back yet; true where it is not.
    /// One since moved to another Desktop is owed nothing here.
    func oweStickyReturn(native: SkyLight.SpaceID) -> Bool {
        guard let id = desktopMemory.stickyLeft.removeValue(forKey: native),
            state.windows[id] != nil
                || state.awayWindows[id]?.nativeSpace == native
        else { return false }
        desktopMemory.stickyReturn = .init(
            window: id,
            at: .now,
            stamped: wallClock()
        )
        onLog(
            "desktop return: w\(id.raw) left with the focus — owed "
                + "at the settle (#1564)"
        )
        return state.windows[id] == nil
    }

    /// Takes the debt at the head of the settle, so a settle that
    /// stands down, or pays the #1207 debt instead, still ends it.
    func takeStickyReturn() -> DesktopMemory.StickyReturn? {
        defer { desktopMemory.stickyReturn = nil }
        return desktopMemory.stickyReturn
    }

    /// Pays `owed` once the window is here: still sticky, on
    /// the active Space and raisable without a Desktop switch.
    /// Only what the user did stands it down — a press, or a focus
    /// KiwiDesk commanded, since the debt was owed: a focus REPORT
    /// in between may be macOS's own restore landing late, the one
    /// this debt exists to override. A ⌘-Tab before the settle is
    /// the residue. True when it took the focus, which stands the
    /// settle's own refocus down.
    func payStickyReturn(_ owed: DesktopMemory.StickyReturn?) -> Bool {
        guard let owed else { return false }
        let id = owed.window
        if leftPress(since: lastDesktopSwitch)
            || eventLoop.focusCommanded(since: owed.at)
        {
            onLog(
                "desktop return: w\(id.raw) not raised — a press or "
                    + "a commanded focus since the return (#1564)"
            )
            return false
        }
        guard let window = state.windows[id],
            window.isSticky,
            state.stickyRenderSpace(of: window)
                == state.workspaces.activeSpace,
            !raiseCrossesDesktops(id)
        else { return false }
        guard state.workspaces.lastFocused != id else { return true }
        onLog("desktop return: focus back to sticky w\(id.raw) (#1564)")
        focusWindow(id, refocusRetile: false, warp: true)
        return true
    }

    /// Keeps `owed` past the settle where its window is on this
    /// Desktop but not listed yet: raising the Space's own focus
    /// meanwhile is the #1207 jump. True stands the refocus down.
    func deferStickyReturn(
        _ owed: DesktopMemory.StickyReturn?
    ) -> Bool {
        guard var owed, state.windows[owed.window] == nil,
            let native = desktopMemory.lastDesktopSpace,
            state.awayWindows[owed.window]?.nativeSpace == native
        else { return false }
        owed.lateIn = state.workspaces.activeSpace
        desktopMemory.stickyReturn = owed
        onLog(
            "desktop return: sticky w\(owed.window.raw) not back "
                + "yet, settle refocus stands down"
        )
        return true
    }

    /// Pays a debt the settle deferred, at the window's arrival:
    /// in the Space it was deferred in, and within #1207's bound,
    /// or a slow app takes the focus from someone typing.
    func payLateStickyReturn(arrived id: WindowID) {
        guard let owed = desktopMemory.stickyReturn,
            let space = owed.lateIn, owed.window == id
        else { return }
        desktopMemory.stickyReturn = nil
        guard space == state.workspaces.activeSpace,
            wallClock().timeIntervalSince(owed.stamped)
                < FollowFocusIntent.drainWindow
        else { return }
        if payStickyReturn(owed) { raiseFloatsAtSettle() }
    }

    /// Past the settle macOS's own restore has landed, so a focus
    /// honored on a window the active Space draws is a choice and
    /// ends the debt, as it ends #1207's.
    func retireLateStickyReturn(honored id: WindowID) {
        guard let owed = desktopMemory.stickyReturn,
            owed.lateIn != nil, owed.window != id,
            let window = state.windows[id],
            state.renderSpace(of: window) == state.workspaces.activeSpace
        else { return }
        desktopMemory.stickyReturn = nil
        onLog(
            "desktop return: debt to sticky w\(owed.window.raw) "
                + "retired — focus honored on w\(id.raw)"
        )
    }
}
