import CoreGraphics

/// The steady-state inputs every window overlay takes from the
/// engine — the ring, the sticky mark and the overflow mark — wired
/// once at bootstrap, ONE closure each for all three managers so
/// they cannot drift (#596).
extension KiwiCore {
    func wireOverlayLeads() {
        // The instant twin of the tick's leading truth (#881): a
        // just-commanded `applyInstant` target leads the echo-fed
        // state frame in the steady-state syncs, so the ring moves
        // at monocle park's instant focus switch instead of a
        // whole echo behind it.
        let commandedInstant: @MainActor (WindowID) -> CGRect? = {
            [weak self] id in
            self?.tiler.recentInstantTarget(id)
        }
        borders.commandedFrame = commandedInstant
        stickyMarks.commandedFrame = commandedInstant
        overflowMarks.commandedFrame = commandedInstant
        // The window's own echo-fed size on an ask KiwiDesk made
        // itself, so a refused grow never moves an overlay (#3809).
        // WindowServer bounds are not read mid-flight (#594), and
        // the AX echo carried size no later than they did on device.
        let followedSize: @MainActor (WindowID) -> CGSize? = {
            [weak self] id in
            guard let self, self.tiler.followsWindow(id) else {
                return nil
            }
            return self.state.windows[id]?.frame.size
        }
        borders.followedSize = followedSize
        stickyMarks.followedSize = followedSize
        overflowMarks.followedSize = followedSize
        // A cell plate standing in for the window: every overlay
        // rides it while it stands, the marks stacked above its
        // panel (#3814).
        let standIn: @MainActor (WindowID) -> OverlayStandIn? = {
            [weak self] id in
            self?.overlayStandIn(of: id)
        }
        borders.standIn = standIn
        stickyMarks.standIn = standIn
        overflowMarks.standIn = standIn
    }

    /// The cell plate standing in for `id` on a shown Space, read
    /// through the engine's one verdict (`plateStandIn`). A sticky
    /// window renders on the Space a screen shows, so every shown
    /// Space is asked.
    func overlayStandIn(of id: WindowID) -> OverlayStandIn? {
        for space in state.workspaces.visibleSpaces {
            guard let frame = tiler.plateStandIn(of: id, in: space)
            else { continue }
            return OverlayStandIn(
                frame: frame,
                panel: plateOverlay.panelNumber(for: id)
            )
        }
        return nil
    }
}
