import Foundation

/// Where a screen change left a departed window (#4451). An unplug
/// makes macOS put the gone screen's windows on another one, and a
/// replug takes their Space home without them. So "the screen wins"
/// (#1010) holds only over a window that moved: noted at each screen
/// change, judged at the arrival, once every renumber and profile
/// load has settled which screen the Space is on.
extension StateCoordinator {
    struct ScreenChangePlacement: Sendable, Equatable {
        /// The screen it stood on at the last change; nil unread.
        var on: DisplayID?
        /// The screens that came back since it left.
        var returned: Set<DisplayID> = []
        /// Whether its Space's own screen went away since it left.
        var homeLeft = false
    }

    /// Notes every departed window a screen change concerns, ahead of
    /// the report's fold, while each Space still names the screen it
    /// had. `screen` answers where a window stands now.
    mutating func noteScreenChange(
        left: Set<DisplayID>,
        arrived: Set<DisplayID>,
        screen: (WindowID) -> DisplayID?
    ) {
        for id in rememberedSpaces.keys {
            noteScreenChange(
                of: id,
                left: left,
                arrived: arrived,
                screen: screen
            )
        }
    }

    /// The same for one window, departed already.
    mutating func noteScreenChange(
        of id: WindowID,
        left: Set<DisplayID>,
        arrived: Set<DisplayID>,
        screen: (WindowID) -> DisplayID?
    ) {
        guard windows[id] == nil, !closedDepartures.contains(id),
            case .departed(let home)? = rememberedSpaces[id]
        else { return }
        let homeLeft =
            workspaces.display(of: home).map(left.contains) == true
        let prior = screenChangePlacements[id]
        guard homeLeft || !arrived.isEmpty || prior != nil
        else { return }
        let on = screen(id)
        var note = prior ?? ScreenChangePlacement()
        // A move no screen change explains is the user's: what the
        // earlier changes did to its Space no longer counts.
        if let was = note.on, let on, was != on,
            !left.contains(was), !arrived.contains(on)
        {
            note = ScreenChangePlacement()
        }
        note.on = on
        note.returned.formUnion(arrived)
        note.homeLeft = note.homeLeft || homeLeft
        screenChangePlacements[id] = note
    }

    /// Whether an arrival on `arrival` stands where a screen change
    /// left it while its Space's screen went away or came back: the
    /// Space moved, the window did not.
    func stoodThroughScreenChange(
        _ note: ScreenChangePlacement?,
        home: SpaceID,
        arrival: DisplayID?
    ) -> Bool {
        guard let note, let arrival, note.on == arrival else { return false }
        return note.homeLeft
            || workspaces.display(of: home).map(note.returned.contains)
                == true
    }
}
