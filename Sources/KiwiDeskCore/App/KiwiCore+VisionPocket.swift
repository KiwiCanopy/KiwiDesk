import CoreGraphics

/// What KiwiVision keeps clear while a pocket window is out
/// (#2446, as the owner ruled it on 2026-12-17): every out pocket
/// window, focused or not, and the window the focus keeps clear —
/// the focused one, or behind a focused pocket window the one
/// focused last that is no pocket window.
extension KiwiCore {
    /// The pocket windows out now; a hidden app's keeps its slot and
    /// has none to show.
    var outPocketWindows: Set<WindowID> {
        Set(
            state.pocket.filter {
                $0.phase == .out && state.windows[$0.window] != nil
            }.map(\.window)
        )
    }

    /// The pocket's clear windows under `target`: the one answer the
    /// mask's walk and `lensKeySkip` both read. A last window that is
    /// closed, pocketed or on no shown Space clears nothing, since the walk
    /// never meets it, and nothing takes its place.
    func visionPocketClear(target: CGWindowID?) -> Set<WindowID> {
        var clear = outPocketWindows
        guard let target, clear.contains(WindowID(target)),
            let behind = visionFocusClear(target: target)
        else { return clear }
        clear.insert(WindowID(behind))
        return clear
    }

    /// The window the focus keeps clear under `target`: the target,
    /// or behind a pocket window the last window — none under a lens,
    /// whose own list decides that one.
    func visionFocusClear(target: CGWindowID?) -> CGWindowID? {
        guard let target, outPocketWindows.contains(WindowID(target))
        else { return target }
        guard visionLook.lens == nil,
            let last = vision.lastWindows.first
        else { return nil }
        return last.raw
    }

    /// Files the focused window as the last one unless it is a pocket
    /// window, or a launcher or palette passing over it. Runs whether
    /// or not KiwiVision is on, so turning it on over a focused
    /// pocket window finds the window behind. `focusRecency` cannot
    /// answer this: a close drops its stamp, and the next window
    /// would stand in. A window marked as a pocket window while it
    /// has the focus is taken out again, so the one before it is the
    /// last; one marked or pocketed behind the focus stays, and
    /// clears nothing.
    func noteVisionLastWindow() {
        guard let id = state.workspaces.lastFocused else { return }
        if state.pocketPhase(of: id) == .out {
            vision.lastWindows.removeAll { $0 == id }
        }
        guard let window = state.windows[id],
            !window.isTransientOverlay, !window.isRaisedLayer,
            state.pocketPhase(of: id) == nil
        else { return }
        vision.fileLastWindow(id)
    }
}
