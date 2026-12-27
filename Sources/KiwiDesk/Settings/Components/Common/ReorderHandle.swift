import AppKit
import KiwiDeskCore
import SwiftUI

/// A row's drag handle (#68). Cursor changes use `set()`, never
/// push/pop (gui-swiftui.md): hover enter/exit and drag start/end
/// interleave in ways a stack cannot balance — a mid-drag exit
/// would pop the closed hand. While a drag is live, hover stops
/// driving the cursor; `hoveredHandle` keeps the drag-start handle,
/// which stays truthful because retargeting keeps the row under the
/// pointer, save where the page closed an open row above it and could
/// not scroll to follow (`ListReorder.resume`).
struct ReorderHandle<ID: Hashable>: View {
    @ObservedObject var reorder: ListReorder<ID>
    let id: ID
    /// The stored order of the rows this one moves among, and its
    /// one write.
    let order: () -> [ID]
    let write: ([ID]) -> Void
    /// Whether the row has anywhere to go; greyed where not.
    var movable = true
    /// Called as a drag starts, before it moves anything.
    var onLift: () -> Void = {}
    @Environment(\.kiwiDeskReduceMotion) private var reduceMotion

    var body: some View {
        if movable {
            glyph
                .foregroundStyle(.secondary)
                .help(L("spaces.drag_handle.help", "Drag to reorder"))
                .onHover(perform: hover)
                .onDisappear(perform: letGo)
                .gesture(gesture)
        } else {
            glyph.foregroundStyle(.quaternary)
        }
    }

    private var glyph: some View {
        Image(systemName: "line.3.horizontal")
            .frame(width: Self.width, height: 24)
            .contentShape(Rectangle())
            .accessibilityHidden(true)
    }

    private func hover(_ inside: Bool) {
        reorder.hoveredHandle =
            inside
            ? id
            : (reorder.hoveredHandle == id ? nil : reorder.hoveredHandle)
        guard reorder.dragged == nil else { return }
        (inside ? NSCursor.openHand : .arrow).set()
    }

    /// A row removed under the pointer never delivers the balancing
    /// onHover(false), and a cancelled drag (window resigning key)
    /// skips onEnded — drop the stale state, restore the earned
    /// cursor, and flush the in-flight order.
    private func letGo() {
        guard reorder.hoveredHandle == id || reorder.dragged == id
        else { return }
        if reorder.hoveredHandle == id { reorder.hoveredHandle = nil }
        if reorder.dragged == id {
            reorder.commit(order(), write: write)
            reorder.dragged = nil
        }
        restingCursor.set()
    }

    private var restingCursor: NSCursor {
        reorder.hoveredHandle != nil ? .openHand : .arrow
    }

    private var gesture: some Gesture {
        DragGesture(coordinateSpace: .named(reorder.listSpace))
            .onChanged { value in
                if reorder.dragged == nil {
                    onLift()
                    reorder.dragged = id
                    reorder.dragOrder = order()
                    NSCursor.closedHand.set()
                }
                reorder.retarget(
                    id,
                    at: value.location,
                    in: order(),
                    reduceMotion: reduceMotion
                )
            }
            .onEnded { _ in
                restingCursor.set()
                reorder.commit(order(), write: write)
                // One gate for the shuffle and the settle: a spring
                // at one and a snap at the other reads as a stutter.
                withAnimation(
                    reduceMotion ? nil : ListReorder<ID>.spring
                ) {
                    reorder.dragged = nil
                }
            }
    }
}

extension ReorderHandle {
    nonisolated static var width: CGFloat { 20 }
}
