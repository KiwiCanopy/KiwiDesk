import AppKit

/// One Space's layout as the Space overview draws it (#4528): a
/// what-if pass that records nothing.
struct SpaceDeskLayout {
    /// The placed frames, a Scrolling row unclamped; a parked
    /// window's is its park and is never drawn.
    var frames: [WindowID: CGRect]
    /// The cells of the plated windows that do not open.
    var plates: [WindowID: CGRect]
    /// Every window the picture leaves out: a run's hidden members,
    /// Monocle's unshown ones, a vertical row's scrolled-out ones.
    var behind: Set<WindowID>
    var marks: [OverflowMark]
    var flows: [WindowID: DropFlow] = [:]
}

extension TilingEngine {
    func spaceDeskLayout(
        of space: Space,
        on screen: NSScreen,
        state: StateCoordinator
    ) -> SpaceDeskLayout {
        let input = layoutInput(state: state, space: space, screen: screen)
        let cover = Self.cover(of: input)
        var cells: [WindowID: CGRect] = [:]
        var laid = laidOut(input, placed: true, cover: cover) {
            cells = $0
        }
        let parked = Self.parked(input, cover: cover)
        var behind = parked.subtracting(cells.keys)
        var marks = cover.map(OverflowMark.marks(of:)) ?? []
        if input.space.mode == .scrolling {
            laid = ScrollingLayout.rowFrames(
                for: input.tiled,
                in: input.context
            )
            if !input.context.scrolling.axisIsHorizontal {
                let out = Self.scrolledOut(input, row: laid, parked: parked)
                behind.formUnion(out.flatMap(\.windows))
                marks.removeAll { behind.contains($0.anchor) }
                marks += out
            }
        }
        let frames = issued(
            laid,
            input: input,
            on: screen,
            state: state
        )
        var plates = cells.filter { parked.contains($0.key) }
        if let filled = state.maximizedWindow(of: input.space) {
            behind.remove(filled)
            plates[filled] = nil
        }
        return SpaceDeskLayout(
            frames: frames,
            plates: plates,
            behind: behind,
            marks: marks,
            flows: DropFlow.flows(
                of: input.tiled,
                mode: input.space.mode,
                in: input.context
            )
        )
    }

    /// A vertical row's ends past the usable area, each with the
    /// mark a run's end would carry: the picture has a neighbour
    /// above and below, so the row cannot run on.
    private static func scrolledOut(
        _ input: LayoutInput,
        row: [WindowID: CGRect],
        parked: Set<WindowID>
    ) -> [OverflowMark] {
        let area = input.context.usable
        let slack = ScrollingLayout.edgeTolerance
        // A shared row goes out whole, its parked windows with it
        // (#4619).
        let slots = ColumnID.columns(
            of: input.tiled,
            labels: input.context.sharedColumns
        )
        func lies(_ out: (CGRect) -> Bool) -> [WindowID] {
            slots.filter { members in
                members.first { !parked.contains($0) }
                    .flatMap { row[$0] }.map(out) ?? false
            }.flatMap(\.self)
        }
        let above = lies { $0.maxY <= area.minY + slack }
        let below = lies { $0.minY >= area.maxY - slack }
        let shown = input.tiled.filter {
            !above.contains($0) && !below.contains($0)
                && !parked.contains($0)
        }
        guard let first = shown.first, let last = shown.last else {
            return []
        }
        func mark(
            _ end: OverflowMark.End,
            on anchor: WindowID,
            hiding windows: [WindowID]
        ) -> OverflowMark? {
            guard !windows.isEmpty else { return nil }
            return OverflowMark(
                space: input.space.id,
                anchor: anchor,
                end: end,
                windows: windows,
                bounds: input.context.bounds,
                zoneOrigin: area.origin
            )
        }
        return [
            mark(.top, on: first, hiding: above.reversed()),
            mark(.bottom, on: last, hiding: below),
        ].compactMap { $0 }
    }
}
