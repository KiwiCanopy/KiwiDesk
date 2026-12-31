import AppKit
import CoreGraphics

/// Frames a hand moves (#4515): entries of the engine like any
/// spring, so `activeCount`, `isAnimating`, `cancel` and the one
/// `apply` cover them. No watchdog ages a hold, so its owner must
/// always let go (input-and-animation-animation.md).
extension AnimationEngine {
    /// Takes over each window: a running spring where it is drawn,
    /// any other at the frame given. False where the screen has no
    /// display to pace it.
    func hold(_ frames: [WindowID: CGRect], on screen: NSScreen) -> Bool {
        guard let display = screen.kiwiDisplayID else { return false }
        for (id, frame) in frames where Self.isRenderable(frame) {
            var held: FrameAnimation
            if let running = removeAnimation(for: id) {
                held = running
            } else {
                onAnimationStart(id)
                held = FrameAnimation(
                    from: frame,
                    to: frame,
                    spring: windowSpring
                )
                ticks.heldSize[id] = frame.size
                // Nothing to write until the hand moves it.
                ticks.lastApplied[id] = CGRect(
                    x: frame.minX.rounded(),
                    y: frame.minY.rounded(),
                    width: frame.width.rounded(),
                    height: frame.height.rounded()
                )
            }
            held.hold()
            animations[display, default: [:]][id] = held
        }
        startDriver(for: display, screen: screen)
        return true
    }

    /// Moves held windows; the display's next tick writes the newest
    /// place alone. A window no longer held is left to its spring.
    func moveHeld(_ origins: [WindowID: CGPoint]) {
        for display in animations.keys {
            for (id, origin) in origins {
                animations[display]?[id]?.moveHeld(to: origin)
            }
        }
    }

    /// Lets every hold go at its speed, on the row's own pace. A
    /// pass after it retargets the springs; with none they settle
    /// where the hand left them.
    func letGo(_ speeds: [WindowID: CGVector]) {
        let spring = Spring.window(durationMS: scrollDurationMS)
        for display in animations.keys {
            for id in animations[display]?.keys.map(\.self) ?? [] {
                animations[display]?[id]?.letGo(
                    speed: speeds[id] ?? .zero,
                    spring: spring
                )
            }
        }
    }

    func isHeld(window: WindowID) -> Bool {
        animations.values.contains { $0[window]?.isHeld == true }
    }

    /// Where an animating window is drawn now.
    func drawnFrame(window: WindowID) -> CGRect? {
        animations.values.lazy.compactMap { $0[window]?.frame }.first
    }
}
