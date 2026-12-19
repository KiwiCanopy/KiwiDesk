import CoreGraphics

/// Putting back a window KiwiDesk stops managing while its app runs
/// on (#4082): an ignored panel, an app added to the ignore rules.
/// Nothing places the window afterwards, so one released at the
/// stash corner would stay there.
extension KiwiCore {
    /// Sends a parked `id` to its captured frame, or centred at its
    /// own size where it has none on a screen that is still there.
    /// Called ahead of the release, whose element the write takes.
    /// A window that is not parked is left where it is, and one
    /// still at the corner on its way back is sent to where it goes.
    func putBackLetGoWindow(_ id: WindowID) {
        guard let window = state.windows[id] else { return }
        // The last frame sent is newer than state until it echoes.
        let sent = tiler.commandedFrame(of: id)
        let parked = tiler.looksStashed(window.frame)
        let returning = sent.flatMap { tiler.looksStashed($0) ? nil : $0 }
        guard parked || sent != nil && returning == nil else { return }
        let screens = tiler.allScreenBounds()
        let captured = tiler.stashOriginal(id).flatMap { original in
            screens.contains { $0.intersects(original) } ? original : nil
        }
        // A pocketed window is in no Space.
        let region =
            floatBounds(of: id)
            ?? state.workspaces.activeSpace.flatMap(floatBounds(on:))
        guard
            let frame = returning ?? captured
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
