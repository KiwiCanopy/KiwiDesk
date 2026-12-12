import ApplicationServices

/// A cell plate's window buttons (#3854): each presses the real
/// window's own button, through the doors the window actions take,
/// never a write of its own.
extension KiwiCore {
    /// Presses `button` on the window `id`'s plate stands for.
    func pressPlateButton(
        _ id: WindowID,
        _ button: CellPlateButtons.Button
    ) {
        guard let window = state.windows[id] else { return }
        switch button {
        case .close:
            _ = pressClose(window) { _ in }
        case .minimize:
            pressMinimize(window)
        }
    }

    /// Presses `window`'s minimize button; a press the app refuses
    /// is cued, as a refused close is.
    func pressMinimize(_ window: ManagedWindow) {
        guard let element = eventLoop.element(for: window.id) else {
            onLog("plate minimize: w\(window.id.raw) has no AX element")
            return
        }
        windowActions.minimize(element) { [weak self] done in
            guard !done, let self else { return }
            cueWindowAction(
                .noMinimizeButton(
                    window: String(windowTitle(window.id).prefix(40))
                ),
                on: window.id
            )
        }
    }
}
