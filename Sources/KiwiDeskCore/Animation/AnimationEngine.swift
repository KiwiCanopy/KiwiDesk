import AppKit
import CoreGraphics

/// Spring-based window animation system.
/// Drives `FrameAnimation`s via per-monitor `DisplayLinkDriver`s. Size channel
/// handles `sizePolicy` (#47) and `BatchSizing` (#45, #593).
@MainActor
public final class AnimationEngine {
    /// Applies a frame to a window; `FrameWrite` names what it
    /// asks for. The one output: every frame passes here (#4060).
    public var apply: @MainActor (WindowID, CGRect, FrameWrite) -> Void =
        { _, _, _ in }

    /// Fired when an animation starts/stops (for `AXEnhancedUserInterface`).
    public var onAnimationStart: @MainActor (WindowID) -> Void =
        { _ in }
    public var onAnimationEnd: @MainActor (WindowID) -> Void =
        { _ in }

    /// Fired when the last running animation ends (e.g. for z-order restore).
    public var onAllAnimationsEnded: @MainActor () -> Void = {}

    /// Fired when window reaches exact target (#47, #611).
    public var onWindowSettled: @MainActor (WindowID, CGRect) -> Void =
        { _, _ in }

    /// Log consumer for force-settles and diagnostics (#611, #624).
    public var onLog: @MainActor (String) -> Void = CoreLog.write

    /// Test seam: synchronously snaps to target when false. Not
    /// reachable from config — the instant path can't reliably
    /// place windows on slow-AX apps, so animation is always on
    /// in production.
    var isEnabled = true

    /// Whether motion is reduced. `TilingEngine.applyFrame` reads it
    /// and never calls `animate` while it is on (#2187).
    var reduceMotion: @MainActor () -> Bool = { false }

    /// General animation duration in ms (50–1000).
    public var durationMS: Int {
        get { storedDurationMS }
        set { storedDurationMS = AnimationSettings.clampMS(newValue) }
    }

    /// Scrolling layout focus shift duration in ms (50–1000).
    public var scrollDurationMS: Int {
        get { storedScrollDurationMS }
        set {
            storedScrollDurationMS = AnimationSettings.clampMS(
                newValue
            )
        }
    }

    /// Size-channel policy (#47, #593). Default `.throttledSmooth`.
    public var sizePolicy: SizePolicy = .throttledSmooth

    /// Optional size update rate limit in Hz for `.throttledSmooth` (1–120).
    public var sizeRateHz: Int? {
        get { storedSizeRateHz }
        set { storedSizeRateHz = newValue.map { min(max($0, 1), 120) } }
    }

    private var storedDurationMS = AnimationPacePreset.shipped.window
    private var storedScrollDurationMS = AnimationPacePreset.shipped.scroll
    var storedSizeRateHz: Int?
    var animations: [DisplayID: [WindowID: FrameAnimation]] = [:]
    var drivers: [DisplayID: DisplayLinkDriver] = [:]
    var ticks = WindowTickLedger()
    /// Commanded base for floating glide accumulation (#1090, #881).
    var glideBase = GlideCommandedBase()

    public init() {}

    public var activeCount: Int {
        animations.values.reduce(0) { $0 + $1.count }
    }

    /// True if window has an active animation.
    public func isAnimating(window: WindowID) -> Bool {
        animations.values.contains { $0[window] != nil }
    }

    /// In-flight target frame for window (#207).
    public func targetFrame(window: WindowID) -> CGRect? {
        for perWindow in animations.values {
            if let animation = perWindow[window] {
                return animation.targetFrame
            }
        }
        return nil
    }

    /// The spring every window rides at the current pace; a
    /// plate's relayout slide rides it too (#4069).
    var windowSpring: Spring { .window(durationMS: storedDurationMS) }

    /// Animates window to target frame on screen (#45, #593,
    /// #599). `sizing` is deliberately NOT derivable from
    /// `isNewWindow`: that flag marks the newly-opened window,
    /// while a make-room shrink hits the SIBLINGS, which retile
    /// with `isNewWindow: false`. Called only by
    /// `TilingEngine.applyFrame`, which holds the Reduce Motion
    /// gate: a direct call plays motion under it.
    public func animate(
        window: WindowID,
        on screen: NSScreen,
        from current: CGRect,
        to target: CGRect,
        isNewWindow: Bool = false,
        sizing: BatchSizing = .mayInstantSize
    ) {
        guard Self.isRenderable(target) else {
            cancel(window: window)
            return
        }
        guard isEnabled else {
            cancel(window: window)
            apply(window, target, .whole)
            return
        }
        guard let display = screen.kiwiDisplayID else {
            cancel(window: window)
            apply(window, target, .whole)
            return
        }
        if var existing = removeAnimation(for: window) {
            if sizing == .allSpringSized,
                existing.sizing == .mayInstantSize
            {
                existing.reseatSize(
                    ticks.heldSize[window]
                        ?? Self.rounded(existing.frame).size
                )
            }
            existing.retarget(to: target, sizing: sizing)
            animations[display, default: [:]][window] = existing
        } else {
            onAnimationStart(window)
            if isNewWindow {
                ticks.heldSize[window] = target.size
                apply(
                    window,
                    CGRect(
                        origin: current.origin,
                        size: target.size
                    ),
                    .whole
                )
                animations[display, default: [:]][window] =
                    FrameAnimation(
                        from: CGRect(
                            origin: current.origin,
                            size: target.size
                        ),
                        to: target,
                        spring: windowSpring,
                        sizing: sizing
                    )
            } else {
                ticks.heldSize[window] = current.size
                animations[display, default: [:]][window] =
                    FrameAnimation(
                        from: current,
                        to: target,
                        spring: windowSpring,
                        sizing: sizing
                    )
            }
        }
        startDriver(for: display, screen: screen)
    }

    @discardableResult
    func removeAnimation(
        for window: WindowID
    ) -> FrameAnimation? {
        for display in animations.keys {
            if let found = animations[display]?
                .removeValue(forKey: window)
            {
                return found
            }
        }
        return nil
    }

    private func startDriver(
        for display: DisplayID,
        screen: NSScreen
    ) {
        if drivers[display] == nil {
            let driver = DisplayLinkDriver(
                screen: screen
            ) { [weak self] dt in
                self?.tick(display: display, dt: dt)
            }
            // Route driver warnings to engine's sink (#1084).
            driver.onLog = { [weak self] in self?.onLog($0) }
            drivers[display] = driver
        }
        drivers[display]?.start()
    }
}
