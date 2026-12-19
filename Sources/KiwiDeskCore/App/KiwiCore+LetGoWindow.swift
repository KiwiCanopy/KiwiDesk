import CoreGraphics

/// Putting back a window KiwiDesk stops managing while its app runs
/// on (#4082): an ignored panel, an app added to the ignore rules.
/// Nothing places the window afterwards, so one released at the
/// stash corner would stay there.
extension KiwiCore {
    /// Sends a parked `id` to its captured frame, or centred at its
    /// own size where it has none on a screen that is still there.
    /// Called ahead of the release, whose element the write takes.
    /// A window that is not parked is left where it is.
    func putBackLetGoWindow(_ id: WindowID) {
        guard let window = state.windows[id] else { return }
        // A park just sent may not have echoed into state yet.
        let frames = [window.frame, tiler.commandedFrame(of: id)]
        guard frames.contains(where: { $0.map(tiler.looksStashed) == true })
        else { return }
        let screens = tiler.allScreenBounds()
        let captured = tiler.stashOriginal(id).flatMap { original in
            screens.contains { $0.intersects(original) } ? original : nil
        }
        // A pocketed window is in no Space.
        let region =
            floatBounds(of: id)
            ?? state.workspaces.activeSpace.flatMap(floatBounds(on:))
        guard
            let frame = captured
                ?? region.map({
                    FloatRecovery.centredAtSize(window.frame.size, in: $0)
                })
        else { return }
        onLog("w\(id.raw) let go while parked; put back on screen")
        tiler.animation.cancel(window: id)
        tiler.applier.endHold(id)
        tiler.setFrame(id, frame)
    }
}
