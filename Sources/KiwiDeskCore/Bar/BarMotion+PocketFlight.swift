import AppKit
import QuartzCore

/// The brief pocket plate's flight on Core Animation (#4016).
extension BarMotion {
    /// A linear keyframe animation of `path` through `values`,
    /// starting at `begin` on the layer's clock and holding the
    /// first value before it; nil under `reduceMotion`.
    @MainActor
    static func pocketFlight(
        _ path: String,
        through values: [NSValue],
        begin: CFTimeInterval,
        duration: TimeInterval,
        reduceMotion: Bool
    ) -> CAKeyframeAnimation? {
        guard !reduceMotion, !values.isEmpty else { return nil }
        let animation = CAKeyframeAnimation(keyPath: path)
        animation.values = values
        animation.calculationMode = .linear
        animation.beginTime = begin
        animation.duration = duration
        animation.fillMode = .backwards
        return animation
    }
}
