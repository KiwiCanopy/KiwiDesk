import CoreGraphics
import Foundation

/// Debounce and gesture bookkeeping for a drag crossing into another
/// placement (#504, #372): another screen, or another area of a split
/// one (#3574).
@MainActor
public final class DragCrossingCoordinator {
    /// Dwell delay before a crossing into another placement fires (0.15s).
    public var dwell: TimeInterval = 0.15

    /// Resolves display ID under Cocoa screen point: `placementAt`'s
    /// screen input, which drag readers ask instead. Injected for unit
    /// testing.
    public var displayAt: @MainActor (CGPoint) -> DisplayID? = {
        _ in nil
    }

    /// Resolves the placement under a Cocoa screen point: the area
    /// under it on a split screen, the screen's one area otherwise.
    /// Wired by the core over `displayAt`; injected for unit testing.
    var placementAt: @MainActor (CGPoint) -> PlacementID? = { _ in nil }

    /// Callback invoked when a debounced crossing fires.
    var onCross: @MainActor (WindowID, PlacementID) -> Void = {
        _,
        _ in
    }

    private struct Gesture {
        var originSpace: SpaceID?
        var originIndex = 0
        var originColumn: ColumnID?
        var keyLeft: WindowID?
        var crossed = false
        var stickyRefused = false
    }
    private var gestures: [WindowID: Gesture] = [:]
    /// A single slot, not per-window: only one window is ever
    /// user-dragged at a time, so `schedule` may displace another
    /// window's dwell without harm; `gestures` stays per-window
    /// because ids must not inherit stale bookkeeping.
    private var pending:
        (window: WindowID, target: PlacementID, task: Task<Void, Never>)?

    #if DEBUG
        /// Timeline handle for async crossing testing (#994;
        /// tests-timing.md). Awaiting it does NOT mean a crossing fired —
        /// it also completes for a disarmed dwell, and it is nil
        /// when none is armed. `onCross` is the fact.
        var dwellTask: Task<Void, Never>? { pending?.task }
    #endif

    public init() {}

    /// Feeds live drag motion updates and schedules crossing dwell timer.
    func moved(
        _ id: WindowID,
        cursor: CGPoint,
        home: PlacementID?
    ) {
        guard
            let target = placementAt(cursor),
            let home,
            target != home
        else {
            cancelPending(for: id)
            return
        }
        if let pending, pending.window == id, pending.target == target {
            return
        }
        schedule(id, target: target)
    }

    /// Disarms pending dwell timer for `id`.
    func cancelPending(for id: WindowID) {
        guard let pending, pending.window == id else { return }
        pending.task.cancel()
        self.pending = nil
    }

    /// Records pre-crossing origin space and slot for abnormal revert
    /// (#504), its shared column (#4619), and the key the crossing's
    /// focus write left (#3850).
    func recordOriginIfNeeded(
        _ id: WindowID,
        space: SpaceID,
        index: Int,
        column: ColumnID? = nil,
        keyLeft: WindowID? = nil
    ) {
        var gesture = gestures[id] ?? Gesture()
        guard gesture.originSpace == nil else { return }
        gesture.originSpace = space
        gesture.originIndex = index
        gesture.originColumn = column
        gesture.keyLeft = keyLeft
        gestures[id] = gesture
    }

    /// The key the first crossing of this gesture took the focus off,
    /// for the drop's focus command (#3850). Read before `endGesture`.
    func keyLeft(_ id: WindowID) -> WindowID? {
        gestures[id]?.keyLeft
    }

    /// Returns pre-crossing home space, index and shared column.
    func origin(
        for id: WindowID
    ) -> (space: SpaceID, index: Int, column: ColumnID?)? {
        guard let space = gestures[id]?.originSpace else {
            return nil
        }
        return (
            space, gestures[id]?.originIndex ?? 0,
            gestures[id]?.originColumn
        )
    }

    func markCrossed(_ id: WindowID) {
        var gesture = gestures[id] ?? Gesture()
        gesture.crossed = true
        gestures[id] = gesture
    }

    /// Returns whether window crossed placements during current gesture.
    func hasCrossed(_ id: WindowID) -> Bool {
        gestures[id]?.crossed == true
    }

    func markStickyRefused(_ id: WindowID) {
        var gesture = gestures[id] ?? Gesture()
        gesture.stickyRefused = true
        gestures[id] = gesture
    }

    func stickyRefused(_ id: WindowID) -> Bool {
        gestures[id]?.stickyRefused == true
    }

    /// Retargets gesture bookkeeping across native-tab rekeys (#308).
    func rekey(old: WindowID, new: WindowID) {
        cancelPending(for: old)
        for (id, gesture) in gestures where gesture.keyLeft == old {
            gestures[id]?.keyLeft = new
        }
        guard let gesture = gestures.removeValue(forKey: old)
        else { return }
        gestures[new] = gesture
    }

    /// Ends gesture, cancels pending dwell, and reports if crossing occurred.
    @discardableResult
    func endGesture(_ id: WindowID) -> Bool {
        cancelPending(for: id)
        let crossed = gestures[id]?.crossed == true
        gestures[id] = nil
        return crossed
    }

    private func schedule(_ id: WindowID, target: PlacementID) {
        pending?.task.cancel()
        let task = Task { [weak self] in
            let ns = UInt64((self?.dwell ?? 0) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: ns)
            guard !Task.isCancelled else { return }
            self?.fire(id, target: target)
        }
        pending = (id, target, task)
    }

    private func fire(_ id: WindowID, target: PlacementID) {
        guard let pending, pending.window == id,
            pending.target == target
        else { return }
        self.pending = nil
        onCross(id, target)
    }
}
