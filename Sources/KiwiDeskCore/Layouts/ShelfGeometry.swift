import CoreGraphics

/// The shelves' screen strips and the layout bounds they leave
/// (#293, #1517, #1731): a strip per edge a bar takes — one while
/// the bars share an edge, two while they are split — each taken
/// in every layout where a bar draws on it.
public enum ShelfGeometry {
    // Layout span flows must route via
    // TilingSettings.layoutBounds(from:mode:on:pocketAtRest:)
    // (#537, LayoutBoundsRoutingTests).

    /// The strip on `edge` of visible bounds — the outer margin in
    /// from the screen edge (#1516). The bars take their segments
    /// inside it (`ShelfArrangement`), stopping
    /// `KiwiShelf.stripEndInset` short of both ends (#3723). The
    /// reservation is carved on the edge's own axis only.
    public static func strip(
        in visible: CGRect,
        edge: AppBarEdge,
        shelf: KiwiShelf
    ) -> CGRect {
        let frame = AppBarGeometry.barFrame(
            in: visible,
            edge: edge,
            thickness: shelf.thickness,
            outer: shelf.outerMargin
        )
        let inset = shelf.stripEndInset
        guard inset > 0 else { return frame }
        return endsInset(frame, edge: edge, by: inset)
    }

    /// `frame` shortened by `inset` at both ends of its length,
    /// centred, never a negative extent.
    static func endsInset(
        _ frame: CGRect,
        edge: AppBarEdge,
        by inset: CGFloat
    ) -> CGRect {
        var result = frame
        if edge.isHorizontal {
            let cut = min(inset, frame.width / 2)
            result.origin.x += cut
            result.size.width -= 2 * cut
        } else {
            let cut = min(inset, frame.height / 2)
            result.origin.y += cut
            result.size.height -= 2 * cut
        }
        return result
    }

    /// The strip of each of `edges`, in order: each is measured on
    /// what the edges before it leave, so at a corner the earlier
    /// strip runs to the corner, less its end inset, and the later
    /// one stops at its reservation. Callers list the Space Bar's
    /// edge first — it draws in every layout, so it never moves for
    /// the App Bar, which yields at a corner as it did before #1517.
    public static func strips(
        in visible: CGRect,
        edges: [AppBarEdge],
        shelf: KiwiShelf
    ) -> [CGRect] {
        edges.indices.map { index in
            strip(
                in: remainingFrame(
                    in: visible,
                    edges: Array(edges[..<index]),
                    shelf: shelf
                ),
                edge: edges[index],
                shelf: shelf
            )
        }
    }

    /// Visible bounds minus each edge's whole reservation — outer
    /// margin, strip and inner margin — handed to layout context;
    /// the windows' own outer gap applies to what remains.
    public static func remainingFrame(
        in visible: CGRect,
        edges: [AppBarEdge],
        shelf: KiwiShelf
    ) -> CGRect {
        ShelfReservation(edges: edges, depth: shelf.reservation)
            .remaining(in: visible)
    }
}

extension KiwiShelf {
    /// How far the strip stops short of each end of its edge (pt):
    /// the outer margin wherever a plate draws, Full or Hug, so a
    /// detached bar never touches the screen sides, else 0 (#3723
    /// ▸ Ruling 2026-11-30). The one answer: a preview that draws
    /// the margin reads it too.
    public var stripEndInset: CGFloat {
        drawsPlate ? max(outerMargin, 0) : 0
    }
}
