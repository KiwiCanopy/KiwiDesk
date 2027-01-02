import CoreGraphics

/// What the windows stacked over one cover it with (#4619): a shared
/// Scrolling column covers as one slot, the gaps between its windows
/// included, and never covers a window of its own.
struct ColumnCovers {
    private var column: [WindowID: Int] = [:]
    private var slots: [Int: CGRect] = [:]
    private let frames: [WindowID: CGRect]

    /// `columns` lists the shared columns; a window in none covers
    /// with its own frame.
    init(_ columns: [[WindowID]], frames: [WindowID: CGRect]) {
        self.frames = frames
        for (index, members) in columns.enumerated() {
            for id in members {
                column[id] = index
                guard let frame = frames[id] else { continue }
                slots[index] = slots[index]?.union(frame) ?? frame
            }
        }
    }

    /// The rects the windows `above` cover `id` with.
    func over(
        _ id: WindowID,
        by above: some Sequence<WindowID>
    ) -> [CGRect] {
        let own = column[id]
        return above.compactMap { other in
            guard let index = column[other] else { return frames[other] }
            return index == own ? nil : slots[index]
        }
    }
}
