import ApplicationServices
import CoreGraphics
import Foundation

/// Frame writes held per window until a deadline (#1956): the plate
/// slide's incoming windows land under their plates only once the
/// strip does. A held write is staged here and sent from the app's
/// own queue AT the deadline, so a main-thread stall delays no
/// landing; a later write for a staged window replaces its frame
/// (latest wins, a size set is never dropped). Its entries live
/// one landing: a release, `releaseAll` or `dropAll` ends them, and
/// an expired deadline is pruned at the next hold. A native-tab
/// re-key inside a hold lands the staged frame on the old element
/// — accepted, the window being one landing behind at worst.
final class HeldWrites: @unchecked Sendable {
    struct Entry: Equatable {
        var frame: CGRect
        var setSize: Bool
        /// The edge band the size write clears (#2894, #2966).
        var band: EdgeBand? = nil
        /// A floating resize's write (#2981).
        var lead: SizeLedWrite.Lead? = nil
    }

    enum Staging: Equatable {
        /// Folded into a write already staged.
        case merged
        /// Staged; a release is owed at the deadline.
        case staged(DispatchTime)
        /// Not held: write now.
        case pass
    }

    enum Release: Equatable {
        case write(Entry)
        /// The window was held again past this release.
        case later(DispatchTime)
        case none
    }

    private let lock = NSLock()
    private var deadlines: [WindowID: DispatchTime] = [:]
    private var staged: [WindowID: Entry] = [:]

    /// Holds every write to `ids` until `deadline`; a window held
    /// already takes the later of the two.
    func hold(
        _ ids: some Sequence<WindowID>,
        until deadline: DispatchTime,
        now: DispatchTime
    ) {
        lock.lock()
        defer { lock.unlock() }
        deadlines = deadlines.filter {
            now < $0.value || staged[$0.key] != nil
        }
        for id in ids {
            deadlines[id] = max(deadlines[id] ?? deadline, deadline)
        }
    }

    /// Whether a write to `id` is staged.
    func isStaged(_ id: WindowID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return staged[id] != nil
    }

    /// Whether `id` is held at `now`.
    func isHeld(_ id: WindowID, now: DispatchTime) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return deadlines[id].map { now < $0 } ?? false
    }

    func stage(
        _ id: WindowID,
        _ frame: CGRect,
        setSize: Bool,
        band: EdgeBand? = nil,
        lead: SizeLedWrite.Lead? = nil,
        now: DispatchTime
    ) -> Staging {
        lock.lock()
        defer { lock.unlock() }
        if var entry = staged[id] {
            entry.frame = frame
            entry.band = EdgeBandWrite.mergedBand(
                newer: band,
                waiting: entry.band,
                frame: frame
            )
            entry.setSize = entry.setSize || setSize
            entry.lead = lead
            staged[id] = entry
            return .merged
        }
        guard let deadline = deadlines[id], now < deadline else {
            deadlines[id] = nil
            return .pass
        }
        staged[id] = Entry(
            frame: frame,
            setSize: setSize,
            band: band,
            lead: lead
        )
        return .staged(deadline)
    }

    /// Ends every hold now; returns the windows with a staged
    /// write, which the caller sends at once.
    func releaseAll() -> [WindowID] {
        lock.lock()
        defer { lock.unlock() }
        deadlines = [:]
        return Array(staged.keys)
    }

    /// Forgets every hold and staged write — KiwiDesk is stopping,
    /// and a landing after the quit gather would undo it.
    func dropAll() {
        lock.lock()
        defer { lock.unlock() }
        deadlines = [:]
        staged = [:]
    }

    /// Ends `id`'s hold and drops its staged write.
    func end(_ id: WindowID) {
        lock.lock()
        defer { lock.unlock() }
        deadlines[id] = nil
        staged[id] = nil
    }

    /// Drops `id`'s staged write, which no element can take; the
    /// hold stands.
    func drop(_ id: WindowID) {
        lock.lock()
        defer { lock.unlock() }
        staged[id] = nil
    }

    /// The staged write a release at `now` sends, or the later
    /// deadline it must wait for instead.
    func release(_ id: WindowID, now: DispatchTime) -> Release {
        lock.lock()
        defer { lock.unlock() }
        if let deadline = deadlines[id], now < deadline {
            return staged[id] == nil ? .none : .later(deadline)
        }
        deadlines[id] = nil
        return staged.removeValue(forKey: id).map(Release.write) ?? .none
    }
}

extension FrameApplier {
    /// Holds every write to `ids` for `wait` seconds on `heldNow`:
    /// the plate slide's incoming windows (#1956), a take-out's
    /// window until the brief pocket's plate lands (#2680).
    func holdWrites(_ ids: some Sequence<WindowID>, for wait: TimeInterval) {
        let now = heldNow()
        held.hold(ids, until: now + max(wait, 0), now: now)
    }

    /// Ends `id`'s hold, so the write that follows is sent at once:
    /// a window let go has no element left at the deadline (#4082).
    func endHold(_ id: WindowID) {
        held.end(id)
    }

    /// Whether writes to `id` are held now.
    func isHeld(_ id: WindowID) -> Bool {
        held.isHeld(id, now: heldNow())
    }

    /// Ends every hold — the plate slide's play was dropped — and
    /// sends what they kept, a take-out's early with them.
    func releaseAllHolds() {
        for id in held.releaseAll() { releaseHeld(id, at: heldNow()) }
    }

    /// Stages `frame` for a held window; true when it was held, so
    /// the caller sends nothing now.
    func stageHeld(
        _ id: WindowID,
        _ frame: CGRect,
        setSize: Bool,
        band: EdgeBand? = nil,
        lead: SizeLedWrite.Lead? = nil
    ) -> Bool {
        switch held.stage(
            id,
            frame,
            setSize: setSize,
            band: band,
            lead: lead,
            now: heldNow()
        ) {
        case .pass: return false
        case .merged: return true
        case .staged(let deadline):
            releaseHeld(id, at: deadline)
            return true
        }
    }

    /// Sends `id`'s staged write at `deadline` from its app's own
    /// queue — KiwiDesk's own window through AppKit on main.
    private func releaseHeld(_ id: WindowID, at deadline: DispatchTime) {
        guard let element = elementProvider(id),
            let pid = Self.pid(of: element)
        else {
            held.drop(id)
            return
        }
        let own = pid == getpid()
        nonisolated(unsafe) let target = element
        let held = held
        let writer = writer
        let holds = enhancedUI
        let recent = recentStamp
        let move = ownWindowMove
        let now = heldNow
        let inFlight = inFlight
        // The write stays held across the hop to main, so its count
        // does too, until the next landing has begun its own (#4139).
        let reschedule: @Sendable (DispatchTime) -> Void = {
            [weak self] later in
            inFlight.begin(id)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.releaseHeld(id, at: later)
                    inFlight.end(id)
                }
            }
        }
        // Noted at the release, not here: a hold noted now would
        // keep the app's running instant batch open until it fires.
        // The generation tells a release the loop let go of the app
        // meanwhile, which then toggles nothing.
        let atRest = own ? false : enhancedUIAtRest(pid)
        let generation = holds.generation(pid)
        let delay = Self.seconds(from: heldNow(), to: deadline)
        inFlight.begin(id)
        scheduleHeldLanding(queue(for: pid), delay) {
            defer { inFlight.end(id) }
            switch held.release(id, now: now()) {
            case .write(let entry):
                if own {
                    MainActor.assumeIsolated {
                        if !move(id, entry.frame, entry.setSize) {
                            Self.write(entry, target, writer)
                        }
                    }
                } else if holds.noteQueued(
                    pid,
                    atRest: atRest,
                    ifGeneration: generation
                ) {
                    holds.beginInstant(pid, writer)
                    Self.write(entry, target, writer)
                    holds.endInstant(pid, writer)
                } else {
                    Self.write(entry, target, writer)
                }
                recent(id)  // as `apply`, #1254
            case .later(let later):
                reschedule(later)
            case .none:
                break
            }
        }
    }

    nonisolated private static func seconds(
        from now: DispatchTime,
        to deadline: DispatchTime
    ) -> TimeInterval {
        guard deadline > now else { return 0 }
        let nanos = deadline.uptimeNanoseconds - now.uptimeNanoseconds
        return TimeInterval(nanos) / 1e9
    }

    nonisolated private static func write(
        _ entry: HeldWrites.Entry,
        _ target: AXUIElement,
        _ writer: FrameWriter
    ) {
        if let lead = entry.lead {
            lead.write(
                entry.frame,
                target,
                entry.setSize,
                entry.band,
                writer
            )
        } else if entry.setSize {
            EdgeBandWrite.write(
                entry.frame,
                target,
                nearEdgeOf: entry.band,
                writer: writer
            )
        } else {
            writer.setPosition(entry.frame.origin, target)
        }
    }
}
