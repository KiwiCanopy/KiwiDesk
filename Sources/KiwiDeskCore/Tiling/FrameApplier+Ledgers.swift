import ApplicationServices
import CoreGraphics
import Foundation
import os

/// Instant-set target frames awaiting AX echo (#881).
final class InstantTargets: Sendable {
    private struct State {
        var targets: [WindowID: (frame: CGRect, at: TimeInterval)] = [:]
        /// Each standing lead's stamp, until its echo or its lapse.
        var owedLapses: [WindowID: TimeInterval] = [:]
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    func record(_ id: WindowID, frame: CGRect, now: TimeInterval) {
        state.withLock {
            $0.targets[id] = (frame, now)
            $0.owedLapses[id] = now
        }
    }

    func frame(
        _ id: WindowID,
        within interval: TimeInterval,
        now: TimeInterval
    ) -> CGRect? {
        state.withLock {
            guard let entry = $0.targets[id] else { return nil }
            if now - entry.at > interval {
                $0.targets[id] = nil
                return nil
            }
            return entry.frame
        }
    }

    func clear(_ id: WindowID) {
        state.withLock {
            $0.targets[id] = nil
            $0.owedLapses[id] = nil
        }
    }

    /// Drops the owed lapses whose grace has passed (#2882):
    /// whether any did, and the seconds until the next one is due.
    /// Kept apart from `targets`, which a reader's expiry drops, so
    /// no read can swallow a lapse; an echo's `clear` or a newer
    /// `record` retires one.
    func sweepLapses(
        within interval: TimeInterval,
        now: TimeInterval
    ) -> (lapsed: Bool, nextIn: TimeInterval?) {
        state.withLock {
            let due = $0.owedLapses.filter { now - $0.value > interval }
            for id in due.keys { $0.owedLapses[id] = nil }
            let next = $0.owedLapses.values.min().map {
                max(interval - (now - $0), 0)
            }
            return (!due.isEmpty, next)
        }
    }
}

/// Recent frame application timestamps for echo suppression.
final class RecentApplies: Sendable {
    private let stamps = OSAllocatedUnfairLock<[WindowID: TimeInterval]>(
        initialState: [:]
    )

    func record(_ id: WindowID, now: TimeInterval) {
        stamps.withLock { $0[id] = now }
    }

    func isRecent(
        _ id: WindowID,
        within interval: TimeInterval,
        now: TimeInterval
    ) -> Bool {
        stamps.withLock {
            guard let stamp = $0[id] else { return false }
            if now - stamp > interval {
                $0[id] = nil
                return false
            }
            return true
        }
    }

    /// Seconds since the window's last stamp, nil without one.
    func age(_ id: WindowID, now: TimeInterval) -> TimeInterval? {
        stamps.withLock { $0[id] }.map { now - $0 }
    }
}

/// Pending frames per window shared across threads. Keeps `NSLock`:
/// an entry holds an `AXUIElement`, which is not `Sendable`.
final class PendingFrames: @unchecked Sendable {
    struct Entry {
        let element: AXUIElement
        var frame: CGRect
        var setSize: Bool
        /// The edge band the size write clears (#2894, #2966).
        var band: EdgeBand? = nil
        /// A floating resize's write (#2981).
        var lead: SizeLedWrite.Lead? = nil
        /// The origin is the one written last, so the size alone
        /// is written; never past a merge with a write that moves.
        var sizeOnly = false
    }

    private let lock = NSLock()
    private var entries: [WindowID: Entry] = [:]

    /// Stores the newest frame; returns true when an apply is
    /// already scheduled. A pending size change survives being
    /// overwritten by a position-only frame.
    func put(_ id: WindowID, _ entry: Entry) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if let existing = entries.removeValue(forKey: id) {
            var merged = entry
            // The newer frame's band, else the waiting write's
            // where the newer frame still ends in it: the waiting
            // shrink never ran, so the window may still need it.
            merged.band = EdgeBandWrite.mergedBand(
                newer: entry.band,
                waiting: existing.band,
                frame: entry.frame
            )
            merged.setSize = entry.setSize || existing.setSize
            merged.sizeOnly = entry.sizeOnly && existing.sizeOnly
            entries[id] = merged
            return true
        }
        entries[id] = entry
        return false
    }

    /// Whether a set for `id` is scheduled and not yet written.
    func isWaiting(_ id: WindowID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return entries[id] != nil
    }

    func take(_ id: WindowID) -> Entry? {
        lock.lock()
        defer { lock.unlock() }
        return entries.removeValue(forKey: id)
    }
}
