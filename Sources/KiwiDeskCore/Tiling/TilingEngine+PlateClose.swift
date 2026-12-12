import Foundation

/// KiwiDesk's own close press on a standing plate (#3876): the one
/// mark a sheet over that window may open it on. Written by
/// `pressClose` alone, cleared by the sheet it awaits, by
/// `forgetPlate`, `rekeyPlate`'s move and `sweepPlates`, and past
/// `plateCloseBound`, which only expires a mark and never opens.
extension TilingEngine {
    /// How long a close press waits for its sheet. A save sheet
    /// came 0.5 s after the press (TextEdit, 2026-12-13).
    static let plateCloseBound: TimeInterval = 10

    /// Marks `id`'s close as pressed at `now`, while its plate
    /// stands; a window with no standing plate takes no mark.
    func notePlateClose(_ id: WindowID, now: Date) {
        guard standingPlates()[id] != nil else { return }
        plateLedger.closes[id] = now
    }

    /// Whether `id` carried a live mark, which this spends.
    func takePlateClose(_ id: WindowID, now: Date) -> Bool {
        guard let pressed = plateLedger.closes.removeValue(forKey: id)
        else { return false }
        return now.timeIntervalSince(pressed) <= Self.plateCloseBound
    }

    /// The windows whose mark is still live at `now`; expired
    /// marks are dropped.
    func livePlateCloses(now: Date) -> Set<WindowID> {
        plateLedger.closes = plateLedger.closes.filter {
            now.timeIntervalSince($0.value) <= Self.plateCloseBound
        }
        return Set(plateLedger.closes.keys)
    }
}
