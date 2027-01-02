import AppKit
import ApplicationServices
import Foundation

/// A window list read off the main actor for an event-driven
/// reconcile (#1930), and the tracked set taken as the read
/// STARTED. The list is up to one read old when the reconcile
/// applies it, so it speaks only for windows tracked across the
/// whole read.
struct PrefetchedWindows {
    let elements: [AXUIElement]
    /// The app's tracked ids when the read started.
    let trackedAtRead: Set<WindowID>
    /// Parallel to `elements`; empty where no window was read.
    var windows: [ListedWindow] = []
    var layers: [WindowID: Int] = [:]
    /// `OffMainReconcile.writes` when the read was asked.
    var writesAtRead = 0
    /// The app's policy and hidden state, read with the list
    /// (#1936); a nil `hidden` asks the main-actor seam.
    var policy: NSApplication.ActivationPolicy?
    var hidden: Bool?
    /// False where the read skipped a hidden app's list (#2027).
    var listRead = true
    /// When the read began, for `SwitchReconcile.appliedRead`.
    var readStarted: ContinuousClock.Instant?

    /// What was read of the `index`th listed window, if anything.
    func window(at index: Int) -> ListedWindow? {
        windows.indices.contains(index) ? windows[index] : nil
    }

    /// Whether the read found a standard window; nil where it read
    /// none, so the caller asks the elements.
    var listsStandardWindow: Bool? {
        windows.isEmpty
            ? nil : windows.contains(where: \.isStandardWindow)
    }

    /// The shadow traits read of each tracked window, and of each
    /// arrival the reconcile adopts.
    var traits: [WindowID: WindowTraits] {
        windows.reduce(into: [:]) { traits, window in
            if let id = window.id,
                let read = window.tracked?.traits
                    ?? window.arrival?.traits
            {
                traits[id] = read
            }
        }
    }

    /// Keeps the flight out of the sweep: a window tracked during
    /// the read stays live (the list predates it), and one that
    /// left during the read is not re-adopted from the list.
    func excuseFlight(
        tracked: Set<WindowID>,
        live: inout Set<WindowID>,
        appeared: inout [(element: AXUIElement, id: WindowID)]
    ) {
        live.formUnion(tracked.subtracting(trackedAtRead))
        let left = trackedAtRead.subtracting(tracked)
        guard !left.isEmpty else { return }
        live.subtract(left)
        appeared.removeAll { left.contains($0.id) }
    }
}

/// The off-main reconciles owed per app (#1930). One list read is
/// outstanding per app; what waits on it is owed by THAT read's
/// one reconcile, and a request landing mid-read is owed by the
/// read after it, since a read that began first cannot answer it.
struct OffMainReconcile {
    struct Read {
        /// Names the read, so a delivery from a read the loop no
        /// longer waits on — one from before a stop — pays nothing.
        let ticket: Int
        var then: [@MainActor () -> Void]
    }

    struct Debt {
        var app: AppRef
        var then: [@MainActor () -> Void]
        /// False once any request asked the bulk shape (#308): a
        /// tab switch parked behind a bulk read sweeps as a close
        /// and a create, the safe side of the false merge.
        var coalesceTabs = true
    }

    var reading: [pid_t: Read] = [:]
    var next: [pid_t: Debt] = [:]
    /// A Desktop switch's batch read (#2347).
    var switchBatch = SwitchReconcile()
    var departures = FlightDepartures()
    /// The list read's WindowServer layer per window; a test pins
    /// them.
    var readLayers: @Sendable (pid_t) -> (WindowID) -> Int? =
        FloatDetection.layerReader
    /// The list reader's and the recheck's `WindowFacts` door
    /// (#1883) — `track` reads its own directly; a test hands a
    /// fabricated element a role through it.
    var readFacts: @Sendable (AXUIElement, Int?) -> WindowFacts = {
        WindowFacts.read($0, layer: $1)
    }
    /// When each app's last list read began.
    private(set) var readStarted: [pid_t: ContinuousClock.Instant] =
        [:]
    /// Outlives `dropDebts`, or a read from before a stop could
    /// carry the ticket of one asked after it.
    private var issued = 0
    /// What a main-actor read wrote of a window: its frame, or
    /// its detection (fullscreen state and float verdict).
    enum FreshValue: CaseIterable {
        case frame
        case detection
    }

    /// Per window and value, when a main-actor read last wrote it
    /// — fresher than any off-main reading begun before (#1933).
    private(set) var writes = 0
    private var lastWrite: [FreshValue: [WindowID: Int]] = [:]
    /// The write that installed the float rules in force. A reading
    /// begun before it judged by the old ones.
    private var rulesWrite = 0

    mutating func noteRulesInstalled() {
        writes += 1
        rulesWrite = writes
    }

    /// Whether the float rules changed after `mark`, so a reading
    /// begun there is not applied: a fixed size is judged at adoption
    /// alone (#2070), and the old rules' verdict would stay.
    func outdated(since mark: Int) -> Bool { mark < rulesWrite }

    mutating func noteFreshWrite(
        _ id: WindowID,
        _ values: [FreshValue] = FreshValue.allCases
    ) {
        writes += 1
        for value in values { lastWrite[value, default: [:]][id] = writes }
    }

    /// Whether a main-actor read wrote `value` of `id` after `mark`.
    func wroteFresh(
        _ value: FreshValue,
        of id: WindowID,
        since mark: Int
    ) -> Bool {
        (lastWrite[value]?[id] ?? 0) > mark
    }

    mutating func startRead(
        pid: pid_t,
        then: [@MainActor () -> Void]
    ) -> Int {
        issued += 1
        reading[pid] = Read(ticket: issued, then: then)
        readStarted[pid] = .now
        return issued
    }

    /// Forgets what waits, at a stop; the counter stays.
    mutating func dropDebts() {
        reading = [:]
        next = [:]
        readStarted = [:]
        switchBatch.drop()
        departures.forgetAll()
    }
}
