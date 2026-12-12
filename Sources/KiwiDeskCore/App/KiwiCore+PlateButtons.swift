/// A cell plate's window buttons (#3854): each presses the real
/// window's own button through the window actions' doors, never a
/// seam call or AX write of its own.
extension KiwiCore {
    /// Presses `button` on the window `id`'s plate stands for.
    func pressPlateButton(
        _ id: WindowID,
        _ button: CellPlateButtons.Button
    ) {
        guard let window = state.windows[id] else { return }
        let response =
            switch button {
            case .close: pressClose(window)
            case .minimize: pressMinimize(window)
            }
        if let error = response.error {
            onLog("plate \(button): w\(id.raw) \(error)")
        }
    }
}
