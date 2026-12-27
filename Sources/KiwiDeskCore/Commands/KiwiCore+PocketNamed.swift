import Foundation

/// `pocket` naming a window (#2678): that window goes in, marked
/// first, never the key's next step. The bar
/// menus' Pocket Window row acts through it and greys on the one
/// `pocketNamedRefusal` the handler answers from.
extension KiwiCore {
    /// Why `pocket` naming `id` would refuse it, nil where it is
    /// taken in.
    enum PocketNamedRefusal: Equatable {
        /// A window its app's own Pocket key keeps (#2612 ▸ 11).
        case keyed(app: String)
        /// What `pocketBlock` refuses, or untracked: a construction
        /// net, since `commandTarget` refuses an untracked id first.
        case cannot(reason: String)
    }

    func pocketNamedRefusal(_ id: WindowID) -> PocketNamedRefusal? {
        if let app = state.pocketKeyOwner(of: id) { return .keyed(app: app) }
        guard let window = state.windows[id] else {
            return .cannot(reason: "this window cannot be pocketed")
        }
        if let reason = pocketBlock(window) {
            return .cannot(reason: reason)
        }
        return nil
    }

    /// `pocket`'s dispatch: a named window, else the key's step.
    func pocketCommand(_ args: [JSONValue]) -> CommandResponse {
        guard namesWindow("pocket", args) else { return pocketCommand() }
        if emptyPocketIfGone() { updatePocketPlate() }
        switch commandTarget("pocket", args) {
        case .refused(let response):
            return response
        case .window(let id):
            switch pocketNamedRefusal(id) {
            case .keyed(let app): return refuseKeyedPocketWindow(id, app: app)
            case .cannot(let reason): return .fail(reason)
            case nil: break
            }
            if state.isPocketed(id) { return .ok() }
            if state.pocketPhase(of: id) == .out {
                putInPocket(id)
                return .ok()
            }
            return markAndPocket(id)
        }
    }

    /// The rule keeping `window` out of the pocket, nil where it
    /// may go in: the one home of that gate.
    func pocketBlock(_ window: ManagedWindow) -> String? {
        if window.isFullscreen {
            return "a full-screen window cannot be pocketed"
        }
        return window.isTransientOverlay
            ? "a panel or popup cannot be pocketed" : nil
    }

    /// Marks `id` and pockets it — the empty pocket's press, and a
    /// named one (#2678).
    func markAndPocket(_ id: WindowID) -> CommandResponse {
        guard let window = state.windows[id] else {
            return .fail("no focused window")
        }
        if let reason = pocketBlock(window) { return .fail(reason) }
        // Marked first (#2675), its float frame read while it is
        // still in its Space and filed at the park; a window
        // already floating keeps its own.
        let becoming =
            isEffectiveFloatForPlacement(id)
            ? nil : becomePocketWindow(id)
        // The mark floats it, which reshapes its Space (#3822).
        let home = state.workspaces.space(of: id)
        let marked = fittingPlates(in: home.map { [$0] } ?? []) {
            state.markPocketWindow(
                id,
                arrangement: home.flatMap(sizingOwner(of:)),
                desktop: home.flatMap(sizesDesktop(of:))
            )
        }
        guard marked
        else { return .fail("this window cannot be pocketed") }
        putInPocket(id, filing: becoming)
        return .ok()
    }
}
