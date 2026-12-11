import Foundation

/// User float and sticky intent state management
/// (`WindowIdentity`, #160, #414, #1810).
extension StateCoordinator {
    /// Stable close/reopen identity of a window (#160): app and
    /// title, except that KiwiDesk's marked own window is keyed on
    /// the mark, since its title names the area it shows (#2059).
    struct WindowIdentity: Hashable, Sendable {
        let app: String
        let title: String

        init(of window: ManagedWindow) {
            app = window.appName
            title =
                window.carriesOwnMark
                ? OwnWindowTiling.identifier : window.title
        }

        /// Whether `window` has an identity at all: an empty title
        /// carries none, since every pre-title window of the app
        /// would match it, unless the mark stands in for it.
        static func exists(for window: ManagedWindow) -> Bool {
            window.carriesOwnMark || !window.title.isEmpty
        }
    }

    /// Floats a window as the user's choice, or clears that choice
    /// and tiles it (#1810). A Tile also forgets the window's
    /// reopen memory, so nothing brings the float back; one that
    /// returned under its own id has none (#3846).
    public mutating func setFloating(
        _ id: WindowID,
        _ floating: Bool
    ) {
        guard let window = windows[id] else { return }
        windows.setFloating(id, floating)
        // A hand float or Tile ends a Tile over a rule (#2975).
        tiledOverRule[id] = nil
        if floating {
            userFloated.insert(id)
        } else {
            userFloated.remove(id)
            if !returnedOnce(window) {
                rememberedFloating.remove(WindowIdentity(of: window))
            }
        }
    }

    /// Sets a window's sticky scope (`make_sticky`, #414, #445).
    public mutating func setSticky(
        _ id: WindowID,
        _ scope: StickyScope
    ) {
        guard windows[id] != nil else { return }
        windows.setSticky(id, scope)
    }

    /// Restores a remembered user float onto a (re)tracked window
    /// (#160) — consumed, never restored, where detection already
    /// floats it (#1810), a rule a Tile overrules included (#2975).
    mutating func restoreFloatOverride(
        of window: ManagedWindow
    ) {
        guard !userFloated.contains(window.id),
            WindowIdentity.exists(for: window),
            rememberedFloating.remove(WindowIdentity(of: window))
                != nil
        else { return }
        refloat(window.id)
    }

    /// Restores remembered sticky intent onto (re)tracked window (#414).
    mutating func restoreStickyIntent(
        of window: ManagedWindow
    ) {
        guard WindowIdentity.exists(for: window),
            let scope = rememberedSticky.removeValue(
                forKey: WindowIdentity(of: window)
            )
        else { return }
        windows.setSticky(window.id, scope)
    }

    /// Puts a hand float back where detection tiles the window and
    /// no Tile stands over a rule.
    mutating func refloat(_ id: WindowID) {
        guard windows[id]?.isFloating == false,
            tiledOverRule[id] == nil
        else { return }
        windows.setFloating(id, true)
        userFloated.insert(id)
    }
}
