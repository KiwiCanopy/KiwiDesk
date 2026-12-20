import Foundation

/// KiwiDesk's own close press on a standing plate (#3876), the one
/// mark a sheet over that window may open it on.
struct PlateCloseMark: Equatable {
    /// When the press was made, on `KiwiCore.wallClock`.
    let at: Date
    /// The focus anchor at the press; a sheet after it moved opens
    /// nothing.
    let focus: WindowID?
}

/// The mark's doors; who writes, spends and clears it is
/// state-and-layout-plates.md's #3876 obligation.
extension TilingEngine {
    /// How long a close press waits for its sheet. A save sheet
    /// came 0.5 s after the press (TextEdit, 2026-12-13).
    static let plateCloseBound: TimeInterval = 10

    /// Marks `id`'s close as pressed, while its plate stands; a
    /// window with no standing plate takes no mark.
    func notePlateClose(_ id: WindowID, mark: PlateCloseMark) {
        guard standingPlates()[id] != nil else { return }
        plateLedger.closes[id] = mark
    }

    /// Drops `id`'s mark: the app refused the press.
    func dropPlateClose(_ id: WindowID) {
        plateLedger.closes[id] = nil
    }

    /// `id`'s mark if it was live at `now`; spends it either way.
    func takePlateClose(_ id: WindowID, now: Date) -> PlateCloseMark? {
        guard let mark = plateLedger.closes.removeValue(forKey: id),
            now.timeIntervalSince(mark.at) <= Self.plateCloseBound
        else { return nil }
        return mark
    }

    /// The windows whose mark is live at `now`.
    func livePlateCloses(now: Date) -> Set<WindowID> {
        Set(
            plateLedger.closes.filter {
                now.timeIntervalSince($0.value.at)
                    <= Self.plateCloseBound
            }.keys
        )
    }
}
