import Accessibility
import AppKit
import Foundation

/// The serial raise sequence every z-order restore runs through
/// (#684), and the drain bound to the real WindowServer.
extension KiwiCore {
    /// Runs a serial Z-order raise sequence on `zOrderQueue`,
    /// holding `zOrderRestoresInFlight` until the main-actor
    /// completion block finishes (#415 architect follow-up).
    ///
    /// Our OWN windows (the tracked Settings float) must be raised on
    /// the main thread: `AXUIElementPerformAction` on an own-process
    /// window runs AppKit's window ordering IN-PROCESS on the calling
    /// thread, so the background `zOrderQueue` trips AppKit's
    /// main-thread assertion and crashes (#426). Foreign raises are
    /// blocking IPC to another process's main thread and belong off
    /// our main thread. So own windows are raised here (this runs on
    /// the main actor), foreign ones on the queue.
    /// `generation` is the one the caller's `stampZOrderRaise`
    /// returned — passed in rather than re-read here, so the
    /// sequence has ONE identity: the drain's staleness check, the
    /// stamp release and the focus handoff all key on the same
    /// value. Re-reading it agreed only for as long as nothing ran
    /// between the stamp and this call (architect review,
    /// 2026-08-02).
    ///
    /// The drain holds the core WEAKLY (#1501), which costs
    /// nothing only because `AppDelegate` owns it for the
    /// process: make a `KiwiCore` that can die mid-drain and the
    /// stamp release and the `zOrderRestoresInFlight` decrement
    /// become live nil paths.
    func performZOrderSequence(
        _ passes: [RaisePass],
        generation: Int,
        completion: @MainActor @escaping ([WindowID]) -> Void
    ) {
        noteRaiseBaseline()
        let machine = zOrderMachine
        let ownPairs = passes.flatMap(\.pairs)
            .filter { !machine.isForeign($0.1) }
        ownPairs.forEach(machine.raise)
        let own = ownPairs.map(\.0)
        let foreign = passes.compactMap { pass in
            pass.keeping { machine.isForeign($0) }
        }
        // All-own (no foreign) runs the completion synchronously,
        // skipping the `zOrderRestoresInFlight` bracket. Safe
        // against re-arm loops since #689 made BOTH restore
        // arms semantic: the closing re-assert targets the
        // focus that is already current, so monocle's
        // `previousFocused != id` and scrolling's jump test
        // (#674) each refuse it without asking the counter —
        // as long as the re-asserted window is the one
        // `focusAnchor` then returns. The counter is
        // warp-scoped only.
        guard !foreign.isEmpty else {
            noteRaiseLent(own)
            completion(own)
            return
        }
        zOrderRestoresInFlight += 1
        let drain = zOrderDrain(foreign, generation: generation)
        let order = foreign.flatMap(\.ids)
        // Weak at the DISPATCH, not only on the Task: a capture
        // list on the inner closure alone leaves this one holding
        // the core strongly across the drain (#1501).
        zOrderQueue.async { [weak self] in
            let raised = drain.run()
            Task { @MainActor in
                let sent = raised.map { "w\($0.raw)" }
                self?.onLog(
                    "z-order sequence \(generation): sent "
                        + "[\(sent.joined(separator: " "))] "
                        + "of \(order.count)"
                )
                self?.releaseZOrderStamps(
                    of: order,
                    keeping: raised,
                    generation: generation
                )
                self?.noteRaiseLent(own + raised)
                completion(own + raised)
                self?.zOrderRestoresInFlight -= 1
                // Fire the warp this drain (or an overlapping
                // one) held — after the decrement, so the
                // counter reads zero only once every sequence
                // has re-asserted (#689).
                self?.runPendingMouseWarp()
            }
        }
    }

    /// The drain for one foreign raise sequence, with every
    /// machine effect bound to the real one (`ZOrderDrain` carries
    /// the argument, and the seams are what let it be tested
    /// without a WindowServer). The staleness seam reads the
    /// generation live, so a sequence superseded mid-drain
    /// abandons the raises it has left.
    private func zOrderDrain(
        _ passes: [RaisePass],
        generation: Int
    ) -> ZOrderDrain {
        nonisolated(unsafe) let elements = Dictionary(
            passes.flatMap(\.pairs),
            uniquingKeysWith: { first, _ in first }
        )
        let generations = zOrderRaiseGeneration
        let machine = zOrderMachine
        return ZOrderDrain(
            raise: { id in
                elements[id].map { machine.raise(id, $0) }
            },
            stacking: machine.stacking,
            now: machine.now,
            sleep: machine.sleep,
            isCurrent: { generations.value == generation },
            policy: .restore,
            passes: passes.map {
                .init(order: $0.ids, floor: $0.floor, front: $0.front)
            }
        )
    }
}

/// One order of a raise sequence with the plane it must clear, the
/// main-actor twin of `ZOrderDrain.Pass` carrying elements (#3826).
struct RaisePass {
    var pairs: [(WindowID, AXUIElement)]
    let floor: [WindowID]
    let front: WindowID?

    var ids: [WindowID] { pairs.map(\.0) }

    /// The pass over the windows whose element `keeps`, or nil where
    /// none is left.
    func keeping(_ keeps: (AXUIElement) -> Bool) -> RaisePass? {
        var kept = self
        kept.pairs = pairs.filter { keeps($0.1) }
        return kept.pairs.isEmpty ? nil : kept
    }
}
