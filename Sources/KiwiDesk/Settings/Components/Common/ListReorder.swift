import Combine
import KiwiDeskCore
import SwiftUI

/// A list's drag-to-reorder (#68, #299, #4152 ▸ lane 8): the Spaces
/// page's rows, Simple's grid of cards (#2777) and the lineups of
/// one screen count share it. The live order during a drag is
/// written back once on drop — a per-crossing profile write
/// re-evaluated the whole config.
@MainActor
final class ListReorder<ID: Hashable>: ObservableObject {
    @Published var dragged: ID? {
        didSet { if dragged == nil { resume(shiftedBy: 0) } }
    }
    /// Live display order during a drag; nil when idle.
    @Published var dragOrder: [ID]?
    @Published var hoveredHandle: ID?
    /// Each row's frame in the list's coordinate space.
    var rowFrames: [ID: CGRect] = [:]
    /// Whether the list is changing shape under the drag, and how far
    /// the dragged row then stood from the pointer that holds it.
    private var paused = false
    private var shift: CGFloat = 0
    /// The list's named coordinate space.
    let listSpace: String

    init(listSpace: String) {
        self.listSpace = listSpace
    }

    /// `ids` as drawn during a drag: the live order where it is of
    /// these very rows, so a list drawn in groups moves one alone.
    func displayed(_ ids: [ID]) -> [ID] {
        liveOrder(of: ids) ?? ids
    }

    /// The live order, nil unless its members are `ids`'.
    private func liveOrder(of ids: [ID]) -> [ID]? {
        dragOrder.flatMap { Set($0) == Set(ids) ? $0 : nil }
    }

    /// Commits the in-flight reorder of `ids`, exactly once per
    /// drag. No `write` when nothing moved, so a plain click never
    /// dirties the profile.
    func commit(_ ids: [ID], write: ([ID]) -> Void) {
        if let order = liveOrder(of: ids), order != ids { write(order) }
        dragOrder = nil
    }

    /// Deactivating mid-drag abandons the gesture with no onEnded —
    /// commit so the list cannot keep showing an unsaved reorder.
    func abandon(_ ids: [ID], write: ([ID]) -> Void) {
        guard dragged != nil else { return }
        commit(ids, write: write)
        dragged = nil
    }

    /// Holds the order still while the list changes shape under a
    /// drag, until `resume`.
    func pause() { paused = true }

    /// Goes on, `distance` being how far the dragged row moved from
    /// the pointer, down the page.
    func resume(shiftedBy distance: CGFloat) {
        paused = false
        shift = distance
    }

    /// Swaps only once the pointer crosses the candidate's MIDPOINT
    /// — plain band containment oscillates with variable-height
    /// rows: after a short row passes a tall one, the pointer can
    /// still sit inside the tall row's new band and the next
    /// movement swaps them straight back. In a grid the midpoint is
    /// taken across a line of cards, and down a column otherwise.
    func retarget(
        _ id: ID,
        at point: CGPoint,
        in ids: [ID],
        reduceMotion: Bool
    ) {
        guard !paused else { return }
        let point = CGPoint(x: point.x, y: point.y + shift)
        var order = dragOrder ?? ids
        guard
            let candidate = candidate(for: id, at: point, in: order),
            let from = order.firstIndex(of: id),
            let to = order.firstIndex(of: candidate.key),
            from != to,
            Self.crossed(
                candidate.value,
                at: point,
                forward: to > from,
                sameLine: rowFrames[id].map {
                    $0.minY < candidate.value.maxY
                        && candidate.value.minY < $0.maxY
                } ?? false
            )
        else { return }
        withAnimation(reduceMotion ? nil : Self.spring) {
            order.move(
                fromOffsets: IndexSet(integer: from),
                toOffset: to > from ? to + 1 : to
            )
            dragOrder = order
        }
    }

    /// The row or card of `order` under `point`, else the nearest one
    /// at its height — a list's rows are judged by height alone, so a
    /// pointer drifting out of the column still reorders. Above or
    /// below them all, the first or last row: a drag past the end
    /// stops there.
    private func candidate(
        for id: ID,
        at point: CGPoint,
        in order: [ID]
    ) -> (key: ID, value: CGRect)? {
        let all = rowFrames.filter { order.contains($0.key) }
        let others = all.filter { $0.key != id }
        if let hit = others.first(where: { $0.value.contains(point) }) {
            return hit
        }
        let top = all.values.map(\.minY).min() ?? 0
        let bottom = all.values.map(\.maxY).max() ?? 0
        // Just inside, so an end row's band holds it.
        let height = min(max(point.y, top), bottom)
        return
            others
            .filter { $0.value.minY <= height && height <= $0.value.maxY }
            .min {
                abs($0.value.midX - point.x) < abs($1.value.midX - point.x)
            }
    }

    /// Whether `point` is past `frame`'s midpoint in the move's
    /// direction: across it on one line of cards, down it otherwise.
    static func crossed(
        _ frame: CGRect,
        at point: CGPoint,
        forward: Bool,
        sameLine: Bool
    ) -> Bool {
        let (value, mid) =
            sameLine ? (point.x, frame.midX) : (point.y, frame.midY)
        return forward ? value >= mid : value <= mid
    }

    /// Reorder transition spring animation (#299).
    static var spring: Animation {
        .interactiveSpring(response: 0.25, dampingFraction: 0.86)
    }

    /// List coordinate frames preference key.
    struct RowFrames: PreferenceKey {
        static var defaultValue: [ID: CGRect] { [:] }
        static func reduce(
            value: inout [ID: CGRect],
            nextValue: () -> [ID: CGRect]
        ) {
            value.merge(nextValue()) { _, new in new }
        }
    }
}

extension View {
    /// Reports a row's frame to its list's reorder.
    func reorderRowFrame<ID: Hashable>(
        _ id: ID,
        in reorder: ListReorder<ID>
    ) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(
                    key: ListReorder<ID>.RowFrames.self,
                    value: [
                        id: proxy.frame(
                            in: .named(reorder.listSpace)
                        )
                    ]
                )
            }
        )
    }

    /// A row lifted while it is dragged, and measured for the
    /// retarget.
    func reorderLift<ID: Hashable>(
        _ id: ID,
        in reorder: ListReorder<ID>
    ) -> some View {
        let lifted = reorder.dragged == id
        return
            self
            .scaleEffect(lifted ? 1.02 : 1)
            .shadow(color: .black.opacity(lifted ? 0.2 : 0), radius: 6, y: 2)
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(
                        lifted ? SettingsTheme.planeRing : .clear,
                        lineWidth: 1
                    )
            )
            .zIndex(lifted ? 1 : 0)
            .reorderRowFrame(id, in: reorder)
    }

    /// The list a reorder measures its rows in.
    func reorderList<ID: Hashable>(
        _ reorder: ListReorder<ID>
    ) -> some View {
        coordinateSpace(name: reorder.listSpace)
            .onPreferenceChange(ListReorder<ID>.RowFrames.self) {
                reorder.rowFrames = $0
            }
    }
}
