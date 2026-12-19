extension TilingEngine {
    /// Every animation frame reaches the applier and then the
    /// overlays through this one closure; the applier picks the AX
    /// calls from the frame's `FrameWrite` (#4060).
    func wireFrameDoor() {
        animation.apply = { [weak self, applier] id, frame, write in
            applier.apply(
                id,
                frame,
                setSize: write.setsSize,
                inFlight: write == .flight
            )
            self?.onFrameApplied(id, frame)
        }
    }
}
