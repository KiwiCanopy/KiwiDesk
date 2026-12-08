import AppKit

/// BorderManager ring overlay synchronization and rendering
/// paths. Three writers, descending authority while our own
/// animation drives a window (#594/#596): `apply` is unguarded
/// (the WS re-read owns the frame), `follow` asks
/// `FollowSource`, `sync` rebuilds everything but holds an
/// animating window's geometry.
extension BorderManager {
    #if DEBUG
        /// Test-only: a full re-stack that prunes nothing.
        func sync(_ desired: [Spec]) {
            sync(desired, alive: nil, reassertOrder: true)
        }
    #endif

    /// Synchronizes overlays to match desired specs and retires unused
    /// overlays (`FollowSource.syncFrame`, #596).
    /// `alive` prunes dormant rings of windows outside it (nil
    /// keeps them all). `reassertOrder` re-stacks every ring; off,
    /// only a ring that needs ordering in is ordered (#1925).
    public func sync(
        _ desired: [Spec],
        alive: Set<WindowID>?,
        reassertOrder: Bool
    ) {
        let wanted = Set(desired.map(\.window))
        #if DEBUG
            lastSyncReassertedOrder = reassertOrder
        #endif
        for (id, overlay) in overlays where !wanted.contains(id) {
            overlay.retire()
            dormant[id] = overlay
            overlays[id] = nil
            specs[id] = nil
        }
        if let alive {
            for (id, overlay) in dormant where !alive.contains(id) {
                overlay.hide()
                dormant[id] = nil
                cornerRadii[id] = nil
            }
        }
        // Before the loop, so the order policy reads this sync's
        // tracking verdict; the set equals the one after it.
        requestRingTracking(wanted)
        for spec in desired {
            specs[spec.window] = spec
            let overlay = overlay(for: spec.window)
            // Only geometry stands down mid-animation (#596);
            // create, recolor and retire run unconditionally.
            // `screen` MUST derive from this same
            // rect, not `spec.frame`: it picks the backing scale,
            // and a held frame paired with the spec's screen
            // rasterizes the ring at the wrong display's scale.
            let frame = FollowSource.syncFrame(
                spec: spec.frame,
                held: overlay.lastRenderedFrame,
                animating: isAnimating(spec.window),
                commanded: commandedFrame(spec.window),
                observed: followedSize(spec.window),
                standIn: standIn(spec.window)?.frame
            )
            let screen = screen(for: frame)
            overlay.update(
                frame: frame,
                width: spec.width,
                cornerStyle: spec.cornerStyle,
                cornerRadius: cornerRadius(for: spec.window),
                colorHex: spec.colorHex,
                screen: screen,
                glowBlur: spec.glowBlur,
                sheen: spec.sheen,
                room: room(for: spec.window, screen: screen)
            )
            // Without the WindowServer stream no reorder event
            // tells a shown ring its target moved, so every sync
            // re-stacks.
            overlay.place(
                spansDesktops: spec.spansDesktops,
                desktop: spec.desktop
            )
            holdIfStateChanging(spec.window, overlay: overlay)
            let held = ordersDormant(spec.window, overlay: overlay)
            if Self.ordersOverlay(
                reassert: reassertOrder,
                needsOrder: overlay.needsOrder,
                tracked: skyLightActive
            ) {
                overlay.order(relativeTo: spec.window.raw, revealing: !held)
            }
        }
    }

    /// Whether a sync orders a ring or a sticky mark: a settle pass
    /// re-stacks all, a steady one only an overlay not yet stacked,
    /// unless no WindowServer stream reports its target moving
    /// (#1925, #2026).
    static func ordersOverlay(
        reassert: Bool,
        needsOrder: Bool,
        tracked: Bool
    ) -> Bool {
        reassert || needsOrder || !tracked
    }

    /// Moves overlay to match window frame during animation or AX echo
    /// (`FollowSource.renderFrame`, #285, #594, #677).
    public func follow(
        _ id: WindowID,
        windowFrame: CGRect,
        source: FollowSource,
        pin: SizePin?
    ) {
        guard
            let frame = source.renderFrame(
                reported: windowFrame,
                pin: pin,
                observed: followedSize(id),
                standIn: standIn(id)?.frame,
                wsTracked: usesWindowServerTracking(id),
                animating: isAnimating(id)
            )
        else { return }
        apply(id, windowFrame: frame)
        if source == .axEcho {
            noteArrivalReport(id, frame: windowFrame)
            noteStateChangeReport(id, frame: windowFrame)
        }
    }

    /// Returns last rendered frame for testing (#596).
    func lastFrame(_ id: WindowID) -> CGRect? {
        overlays[id]?.lastRenderedFrame
    }

    /// Returns last rendered color hex for testing (#596).
    func lastColorHex(_ id: WindowID) -> String? {
        overlays[id]?.lastRenderedColorHex
    }

    /// Repositions overlay without follow guards
    /// (`FollowSource.syncFrame`, #596).
    func apply(
        _ id: WindowID,
        windowFrame: CGRect,
        restoreVisibility: Bool = false
    ) {
        guard let overlay = overlays[id], let spec = specs[id]
        else { return }
        let screen = screen(for: windowFrame)
        overlay.update(
            frame: windowFrame,
            width: spec.width,
            cornerStyle: spec.cornerStyle,
            cornerRadius: cornerRadius(for: id),
            colorHex: spec.colorHex,
            screen: screen,
            glowBlur: spec.glowBlur,
            sheen: spec.sheen,
            restoreVisibility: restoreVisibility,
            room: room(for: id, screen: screen)
        )
    }

    /// Where an animating ring may move without its panel
    /// resizing, which waits on WindowServer every frame (#1937):
    /// its screen outset by up to a screen each way, so a ring at
    /// an edge or sliding in from a parked corner still fits
    /// (#1956). A ring that took it keeps it until the late resync
    /// (`roomsHeld`, #2531); nil after, which takes an exact panel.
    func room(for id: WindowID, screen: NSScreen?) -> CGRect? {
        if isAnimating(id) {
            heldRooms.insert(id)
        } else if !roomsHeld || !heldRooms.contains(id) {
            return nil
        }
        var frame = screen?.frame
        #if DEBUG
            frame = roomScreenOverride ?? frame
        #endif
        let scale = screen?.backingScaleFactor ?? 2
        return frame.map { Self.room(around: $0, scale: scale) }
    }

    /// The outset is a screen plus the widest ring's reach per
    /// axis, so a ring parked in the stash corner fits (#1956),
    /// capped by `roomLimit` points and `roomPixelLimit` pixels at
    /// `scale`. A wider desk parks rings past it; those take the
    /// exact panel.
    nonisolated static func room(
        around screen: CGRect,
        scale: CGFloat
    ) -> CGRect {
        let limit = min(roomLimit, roomPixelLimit / max(scale, 1))
        let dx = min(
            screen.width + ringReachLimit,
            (limit - screen.width) / 2
        )
        let dy = min(
            screen.height + ringReachLimit,
            (limit - screen.height) / 2
        )
        return screen.insetBy(dx: -max(dx, 0), dy: -max(dy, 0))
    }

    /// The farthest any ring draws past its window: the widest
    /// stroke plus the largest glow.
    nonisolated static let ringReachLimit =
        BorderStyle.maxWidth + BorderStyle.maxGlowSize

    /// Below AppKit's 10,000 pt window size limit.
    nonisolated static let roomLimit: CGFloat = 9600

    /// Below the 16,384 px surface limit a 2x panel would pass.
    nonisolated static let roomPixelLimit: CGFloat = 16000
}
