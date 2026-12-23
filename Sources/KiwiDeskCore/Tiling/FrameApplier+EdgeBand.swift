import CoreGraphics

extension FrameApplier {
    /// The band a sized write ending near it must clear (#2894,
    /// #2966); the window's own frame, read on its queue, decides
    /// whether it shrinks.
    /// `landing` is false for an animation's mid-flight frame.
    func edgeBand(
        _ frame: CGRect,
        setSize: Bool,
        landing: Bool = true
    ) -> EdgeBand? {
        guard setSize else { return nil }
        var band = EdgeBandWrite.band(
            for: frame,
            among: EdgeBandWrite.bands(
                of: screenFrames(),
                for: frame,
                separateSpaces: separateSpaces()
            )
        )
        band?.landing = landing
        return band
    }
}
