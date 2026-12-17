import AppKit

/// Spotlight's entrance: a key panel grows in from slightly smaller,
/// and shrinks as it leaves. Drawn on the content's layer, never as
/// a SwiftUI `scaleEffect`: that one re-rounds every scroll below it
/// on each frame and leaves its list points off its rest (#3203).
@MainActor
enum PanelScale {
    static let small: CGFloat = 0.94
    static let key = "kiwidesk.panelScale"

    static func grow(_ view: NSView) {
        view.wantsLayer = true
        guard let layer = view.layer else { return }
        let spring = CASpringAnimation(
            perceptualDuration: 0.22,
            bounce: 0
        )
        spring.keyPath = "transform"
        spring.duration = spring.settlingDuration
        spring.fromValue = scaled(layer)
        spring.toValue = CATransform3DIdentity
        CATransaction.begin()
        // The shadow is cut from the shape drawn when it was made.
        CATransaction.setCompletionBlock { [weak view] in
            view?.window?.invalidateShadow()
        }
        layer.add(spring, forKey: key)
        CATransaction.commit()
    }

    /// Holds the small size once there: the panel is ordered out, and
    /// its next opening takes a new view.
    static func shrink(_ view: NSView, over duration: TimeInterval) {
        guard let layer = view.layer else { return }
        let ease = CABasicAnimation(keyPath: "transform")
        ease.duration = duration
        ease.timingFunction = CAMediaTimingFunction(name: .easeIn)
        ease.fromValue = (layer.presentation() ?? layer).transform
        ease.toValue = scaled(layer)
        ease.fillMode = .forwards
        ease.isRemovedOnCompletion = false
        layer.add(ease, forKey: key)
    }

    /// `small` about the layer's centre, wherever its anchor is.
    private static func scaled(_ layer: CALayer) -> CATransform3D {
        let size = layer.bounds.size
        let anchor = layer.anchorPoint
        let rest = 1 - small
        return CATransform3DScale(
            CATransform3DMakeTranslation(
                size.width * (0.5 - anchor.x) * rest,
                size.height * (0.5 - anchor.y) * rest,
                0
            ),
            small,
            small,
            1
        )
    }
}
