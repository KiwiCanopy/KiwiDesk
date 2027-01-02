import CoreGraphics

/// How long each slot of the row is along the scroll axis.
extension ScrollingLayout {
    /// The span of each of `count` equal slots once a row under
    /// `follow` fills the screen, `size` where it leaves no room:
    /// `spans` without a window that answers another size, as the
    /// Settings preview draws it.
    public static func filled(
        size: CGFloat,
        count: Int,
        along: CGFloat,
        gap: CGFloat
    ) -> CGFloat {
        guard count > 0 else { return size }
        return max(size, (along - gap * CGFloat(count - 1)) / CGFloat(count))
    }

    /// Each window's span at the row's `size`, a refused size
    /// consumed (#677). Under `follow` a row with room to spare
    /// stretches to fill the screen, where the fill switch is on
    /// (#4619); a fixed anchor fills a single column alone. `holds`
    /// says a smaller size would draw the same full row.
    static func spans(
        of windows: [WindowID],
        size: CGFloat,
        along: CGFloat,
        gap: CGFloat,
        context: LayoutContext
    ) -> (spans: [CGFloat], holds: Bool) {
        let horizontal = context.scrolling.axisIsHorizontal
        func span(_ index: Int, _ size: CGFloat) -> CGFloat {
            context.slotSpan(
                of: windows[index],
                asking: size,
                horizontal: horizontal
            )
        }
        var spans = windows.indices.map { span($0, size) }
        let room = along - gap * CGFloat(windows.count - 1)
        let set = spans.reduce(0, +)
        guard context.scrolling.stretchesShortRow,
            set <= room + edgeTolerance
        else { return (spans, false) }
        guard set < room else { return (spans, true) }
        // A slot that answers another size than its share keeps the
        // answer, and the rest divide what it leaves.
        var open = Array(windows.indices)
        while !open.isEmpty {
            let taken = windows.indices.filter { !open.contains($0) }
                .reduce(0) { $0 + spans[$1] }
            let share = (room - taken) / CGFloat(open.count)
            for index in open { spans[index] = span(index, share) }
            let fixed = open.filter { abs(spans[$0] - share) > 0.01 }
            guard !fixed.isEmpty else { break }
            open.removeAll { fixed.contains($0) }
        }
        return (spans, true)
    }

    /// Whether `windows` lie in several columns that fill the screen
    /// at any smaller size too, so a shrink would change nothing.
    static func holdsFull(
        _ windows: [WindowID],
        in context: LayoutContext
    ) -> Bool {
        if let row = ScrollRow(windows, in: context) {
            return holdsFull(row.standIns, in: row.context)
        }
        guard windows.count > 1 else { return false }
        return metrics(
            for: windows,
            context: context,
            area: context.usable,
            horizontal: context.scrolling.axisIsHorizontal
        ).holdsFull
    }
}
