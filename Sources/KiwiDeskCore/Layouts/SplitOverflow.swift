import CoreGraphics

/// The inward overflow placement for the split layouts (#934,
/// owner ruling 2026-08-31): a slot narrower than its window's
/// learned floor is emitted AT that floor, shifted so the frame
/// stays inside the layout region — the app's refusal then lands
/// where the frame already is, and a window that cannot fit
/// overflows toward the screen's centre rather than past its
/// edge. Scrolling re-packs and monocle centre on their own
/// (#677), and grid keeps the slot's floor. A ceiling's slack
/// in stack, bsp and grid is `SplitCeiling`'s, shared out first
/// (#3217). Under plates (#3808) the inward pass places only what
/// no plate takes: a refusal on a forced pass, which plates
/// nothing, until the next ordinary pass plates it.
/// It runs on the frames the retile ISSUES
/// (`TilingEngine.placedFrames`), never on the slots — the two
/// sets and who reads which are state-and-layout-plates.md's (#934).
public enum SplitOverflow {
    /// The frames a pass issues for `mode` over its tiled
    /// `windows`: the ceiling slack shared out, then bsp and
    /// stack take the inward post-pass.
    public static func placed(
        mode: LayoutMode,
        windows: [WindowID],
        frames: [WindowID: CGRect],
        context: LayoutContext
    ) -> [WindowID: CGRect] {
        let shared = SplitCeiling.placed(
            mode: mode,
            windows: windows,
            frames: frames,
            context: context
        )
        guard movesInward(mode) else { return shared }
        return inward(
            shared,
            in: context.usable,
            bounds: context.sizeBounds,
            generalizing: !context.probesBeyondBounds
        )
    }

    /// Whether a pass for `mode` takes the inward post-pass — the
    /// question a scrolled run's park keep asks too (#2235).
    public static func movesInward(_ mode: LayoutMode) -> Bool {
        mode == .bsp || mode == .stack
    }

    /// `frames` with every floor-bound slot widened to the span
    /// the bound answers (`consumedWidth/Height`, the one reading
    /// of which span to emit) and moved inward. Ceilings are left
    /// alone: this pass places a floor's residue, nothing else.
    /// `generalizing` is the pass's `!probesBeyondBounds` (#1055).
    public static func inward(
        _ frames: [WindowID: CGRect],
        in region: CGRect,
        bounds: [WindowID: EffectiveSizeBound],
        generalizing: Bool
    ) -> [WindowID: CGRect] {
        guard !bounds.isEmpty else { return frames }
        var result = frames
        for (id, slot) in frames {
            guard let bound = bounds[id] else { continue }
            var frame = slot
            if let width = bound.consumedWidth(
                asking: slot.width,
                generalizing: generalizing
            ), width > slot.width {
                frame.size.width = width
                frame.origin.x = inwardOrigin(
                    slot.minX,
                    extent: width,
                    lead: region.minX,
                    trail: region.maxX
                )
            }
            if let height = bound.consumedHeight(
                asking: slot.height,
                generalizing: generalizing
            ), height > slot.height {
                frame.size.height = height
                frame.origin.y = inwardOrigin(
                    slot.minY,
                    extent: height,
                    lead: region.minY,
                    trail: region.maxY
                )
            }
            result[id] = frame
        }
        return result
    }

    /// The slot's origin pulled back until `extent` ends inside
    /// `trail`; a floor wider than the region itself keeps its
    /// leading edge at `lead`, so the edge that carries the
    /// window's controls stays reachable.
    static func inwardOrigin(
        _ origin: CGFloat,
        extent: CGFloat,
        lead: CGFloat,
        trail: CGFloat
    ) -> CGFloat {
        max(lead, min(origin, trail - extent))
    }
}
