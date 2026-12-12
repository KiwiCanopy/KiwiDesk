import CoreGraphics
import Foundation

/// The plate's cover-then-move (#3808): a window parks or unparks
/// only while its plate covers it, so a slow app's jump never
/// shows. A pass that changes a window between live, parked under
/// a plate and opened holds its last frame and files a motion; the
/// plate overlay plays it and releases the hold through
/// `releasePlateHold`, whose retile issues the decided frame.
/// Engine-owned and transient, beside `runCovers`.
extension TilingEngine {
    /// What the layout decided for one plated or once-plated window.
    enum PlateState: Equatable, Sendable {
        case live
        case parked
        case opened
    }

    /// The motion's records: each window's decided plate state,
    /// the frame a play holds, the frame last issued, the plays the
    /// last pass filed, and whether a change plays its cover first,
    /// which KiwiCore sets where the overlay draws and motion is not
    /// reduced.
    struct PlateLedger {
        var states: [WindowID: PlateState] = [:]
        var holds: [WindowID: CGRect] = [:]
        /// Where an opening's plate starts while its hold keeps the
        /// window parked: the plate still stands in for it (#3814).
        var covering: [WindowID: CGRect] = [:]
        /// The cell each window's plate last stood at, kept past
        /// the pass that unplates it, since `cellPlates` is
        /// rebuilt every pass and an opening starts from it.
        var cells: [WindowID: CGRect] = [:]
        var issued: [WindowID: CGRect] = [:]
        /// Where each window last stood open, never a held frame:
        /// the next pass keeps it there while its cell holds.
        var openAt: [WindowID: CGRect] = [:]
        /// When KiwiDesk pressed each standing plate's close (#3876).
        var closes: [WindowID: PlateCloseMark] = [:]
        var motions: [PlateMotion] = []
        var plays = false
    }

    /// One play the overlay owes: the plate covers `from` and moves
    /// to `to` (a cover), or grows from `from` to `to` and fades (an
    /// opening). AX frames.
    public struct PlateMotion: Equatable, Sendable {
        public enum Kind: Equatable, Sendable {
            case cover
            case open
        }

        public let window: WindowID
        public let kind: Kind
        public let from: CGRect
        public let to: CGRect
    }

    /// `frames` with each plate change on `space` held and filed.
    /// Runs on the retile's own call alone (`recording`), and only
    /// while `PlateLedger.plays` — off in tests and under Reduce
    /// Motion, where a change lands in one write.
    func holdingPlateMotion(
        _ frames: [WindowID: CGRect],
        plates: [WindowID: CGRect],
        windows: [WindowID],
        focused: WindowID?
    ) -> [WindowID: CGRect] {
        var frames = frames
        for id in windows {
            let now: PlateState =
                plates[id] == nil ? .live : id == focused ? .opened : .parked
            let was = plateLedger.states[id] ?? .live
            let lastCell = plates[id] ?? plateLedger.cells[id]
            defer {
                plateLedger.states[id] = now == .live ? nil : now
                plateLedger.cells[id] = plates[id]
            }
            // A forced pass asks every window at its cell in one
            // write: it holds nothing and plays nothing (#3808).
            if probeBeyondBoundsPass {
                plateLedger.holds[id] = nil
                plateLedger.covering[id] = nil
            }
            if let held = plateLedger.holds[id] {
                frames[id] = held
                continue
            }
            plateLedger.openAt[id] = now == .opened ? frames[id] : nil
            guard plateLedger.plays, !probeBeyondBoundsPass, now != was,
                let last = plateLedger.issued[id], let target = frames[id]
            else { continue }
            let motion: PlateMotion
            switch now {
            case .parked:
                motion = PlateMotion(
                    window: id,
                    kind: .cover,
                    from: last,
                    to: plates[id] ?? target
                )
            case .opened, .live:
                // An opening grows from the cell its plate stood
                // at; with none known there is no plate to play.
                guard was == .parked, let lastCell else { continue }
                motion = PlateMotion(
                    window: id,
                    kind: .open,
                    from: lastCell,
                    to: target
                )
            }
            plateLedger.holds[id] = last
            if motion.kind == .open {
                plateLedger.covering[id] = motion.from
            }
            plateLedger.motions.append(motion)
            // The release pass lands where the plate flew.
            plateLedger.openAt[id] = motion.kind == .open ? target : nil
            frames[id] = last
        }
        for id in windows { plateLedger.issued[id] = frames[id] }
        return frames
    }

    /// Ends `id`'s hold; the caller retiles so the decided frame
    /// lands under the plate.
    func releasePlateHold(_ id: WindowID) {
        plateLedger.holds[id] = nil
        plateLedger.covering[id] = nil
    }

    /// The cells a plate stands in this pass, by window: every
    /// plated window the pass did not open (#3808). The plate
    /// overlay draws these and `plateStandIn` reads them, so the
    /// two never disagree.
    func standingPlates() -> [WindowID: CGRect] {
        var standing: [WindowID: CGRect] = [:]
        for plates in cellPlates.values {
            for (id, cell) in plates where plateStands(id) {
                standing[id] = cell
            }
        }
        return standing
    }

    /// Whether a plated window's plate stands: every one the pass
    /// did not open. The one predicate both readers share.
    private func plateStands(_ id: WindowID) -> Bool {
        plateLedger.states[id] != .opened
    }

    /// The frame `id`'s plate stands in at, nil where the window
    /// shows itself (#3814): its cell while it parks under a shut
    /// plate, and an opening's start cell while the hold keeps it
    /// parked. A cover's hold leaves the window showing until the
    /// plate covers it. The frame is the settled plate's; a play's
    /// flight is not followed. Every overlay that follows a window
    /// draws here, never at the parked window's frame.
    func plateStandIn(of id: WindowID) -> CGRect? {
        if plateLedger.holds[id] != nil {
            return plateLedger.covering[id]
        }
        guard plateStands(id) else { return nil }
        return cellPlates.values.lazy.compactMap { $0[id] }.first
    }

    /// Where `id` stood open last pass, with the cell it opened
    /// from, while no hold stands on it; nil otherwise. The next
    /// pass keeps that frame while the cell holds (#3808).
    func openedPlate(_ id: WindowID) -> PlateOpening.Kept? {
        guard plateLedger.states[id] == .opened,
            plateLedger.holds[id] == nil,
            let cell = plateLedger.cells[id],
            let frame = plateLedger.openAt[id]
        else { return nil }
        return PlateOpening.Kept(window: id, cell: cell, frame: frame)
    }

    /// Takes the motions the last pass filed.
    func takePlateMotions() -> [PlateMotion] {
        defer { plateLedger.motions = [] }
        return plateLedger.motions
    }

    /// Forgets `id`'s plate record: a window gone, stashed with its
    /// Space or rekeyed (`rekeyPlate`).
    func forgetPlate(_ id: WindowID) {
        plateLedger.states[id] = nil
        plateLedger.holds[id] = nil
        plateLedger.covering[id] = nil
        plateLedger.issued[id] = nil
        plateLedger.cells[id] = nil
        plateLedger.openAt[id] = nil
        plateLedger.closes[id] = nil
    }

    /// Forgets every plate record but `kept`'s: a window that left
    /// a plating layout — floated, moved, its Space's mode changed
    /// — comes back live, never from a stale park.
    func sweepPlates(keeping kept: Set<WindowID>) {
        let keeps: (WindowID) -> Bool = { kept.contains($0) }
        plateLedger.states = plateLedger.states.filter { keeps($0.key) }
        plateLedger.holds = plateLedger.holds.filter { keeps($0.key) }
        plateLedger.covering = plateLedger.covering.filter {
            keeps($0.key)
        }
        plateLedger.issued = plateLedger.issued.filter { keeps($0.key) }
        plateLedger.cells = plateLedger.cells.filter { keeps($0.key) }
        plateLedger.openAt = plateLedger.openAt.filter { keeps($0.key) }
        plateLedger.closes = plateLedger.closes.filter { keeps($0.key) }
    }

    /// Moves `old`'s plate record to `new`.
    func rekeyPlate(_ old: WindowID, to new: WindowID) {
        plateLedger.states[new] = plateLedger.states.removeValue(forKey: old)
        plateLedger.holds[new] = plateLedger.holds.removeValue(forKey: old)
        plateLedger.covering[new] = plateLedger.covering.removeValue(
            forKey: old
        )
        plateLedger.issued[new] = plateLedger.issued.removeValue(forKey: old)
        plateLedger.cells[new] = plateLedger.cells.removeValue(forKey: old)
        plateLedger.openAt[new] = plateLedger.openAt.removeValue(forKey: old)
        plateLedger.closes[new] = plateLedger.closes.removeValue(forKey: old)
    }

    /// Whether a hold stands on `id`, which the #2758 take door
    /// leaves alone: a probe must not resize a window under its
    /// plate.
    func isPlateHeld(_ id: WindowID) -> Bool {
        plateLedger.holds[id] != nil
    }
}
