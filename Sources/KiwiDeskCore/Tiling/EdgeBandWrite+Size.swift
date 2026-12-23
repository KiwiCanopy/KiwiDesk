import ApplicationServices
import CoreGraphics

/// The size ahead of a shrink no move can clear (#4224): measured
/// 2026-12-22 on macOS 27.3 with separate Spaces off, a window
/// filling its screen keeps its size for a shrink of 3 to 19 pt on
/// either axis, and takes one of 30 pt. Clearing the size first and
/// growing it back landed on both axes, 2 to 7 ms slower.
extension EdgeBandWrite {
    /// The least shrink worth a size ahead: what a refusal leaves
    /// under it, the layout reads as already there.
    static let leastShrink: CGFloat = 1

    /// The size ending `current` clear of `band` on each axis its
    /// shrink to `target` is refused on, or nil where neither is.
    static func clearedSize(
        target: CGRect,
        current: CGRect,
        band: EdgeBand
    ) -> CGSize? {
        let screen = band.screen
        guard screen.contains(CGPoint(x: current.midX, y: current.midY))
        else { return nil }
        func cleared(
            _ start: CGFloat,
            _ length: CGFloat,
            _ askedLength: CGFloat,
            _ high: CGFloat
        ) -> CGFloat? {
            let edge = high - Self.band
            guard askedLength < length - leastShrink,
                start < edge,
                start + askedLength > edge
            else { return nil }
            return edge - start
        }
        let width =
            band.right
            ? cleared(
                current.minX,
                current.width,
                target.width,
                screen.maxX
            ) : nil
        let height =
            band.bottom
            ? cleared(
                current.minY,
                current.height,
                target.height,
                screen.maxY
            ) : nil
        guard width != nil || height != nil else { return nil }
        return CGSize(
            width: width ?? min(target.width, current.width),
            height: height ?? min(target.height, current.height)
        )
    }

    /// Where to bring a window hanging past `band`'s screen, or
    /// arriving on it, before its size is cleared, since an overhang
    /// takes no size write; nil where it is on the screen already,
    /// is larger than it, or owes no cleared size there.
    static func broughtOnScreen(
        target: CGRect,
        current: CGRect,
        band: EdgeBand
    ) -> CGPoint? {
        let screen = band.screen
        guard !screen.contains(current),
            current.width <= screen.width,
            current.height <= screen.height
        else { return nil }
        let origin = onScreen(target: target, current: current, screen)
        let placed = CGRect(origin: origin, size: current.size)
        let size = clearedSize(target: target, current: placed, band: band)
        return size == nil ? nil : origin
    }

    /// The move, the size, or both, ahead of a size write that would
    /// be refused. A size owed after a move is measured from where the
    /// move really left the window, at the cost of a second read; a
    /// move owing none is trusted, `topClearance` keeping it clear.
    static func lift(
        _ frame: CGRect,
        _ element: AXUIElement,
        nearEdgeOf band: EdgeBand?,
        writer: FrameWriter
    ) {
        guard let band, var current = writer.frame(element) else { return }
        let lifted = liftedOrigin(
            target: frame,
            current: current,
            band: band
        )
        let brought =
            band.landing && lifted == nil
            ? broughtOnScreen(target: frame, current: current, band: band)
            : nil
        if let origin = lifted ?? brought {
            writer.setPosition(origin, element)
            current.origin = origin
        }
        func owed() -> CGSize? {
            clearedSize(target: frame, current: current, band: band)
        }
        guard band.landing, owed() != nil else { return }
        if lifted != nil || brought != nil {
            current = writer.frame(element) ?? current
        }
        if let size = owed() { writer.setSize(size, element) }
    }
}
