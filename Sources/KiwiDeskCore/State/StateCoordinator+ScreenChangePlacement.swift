import Foundation

/// Where a screen change left a departed window (#4451). An unplug
/// makes macOS put the gone screen's windows on another one, and a
/// replug takes their Space home without them. So "the screen wins"
/// (#1010) holds only over a window that moved, judged at the
/// arrival, once every renumber and profile load has settled which
/// screen the Space is on.
///
/// Two moments, never one: what changed is noted at each report,
/// ahead of its fold, and where the window stands is read at the
/// settle, since macOS still moves windows after the report.
extension StateCoordinator {
    struct ScreenChangePlacement: Sendable, Equatable {
        /// The screen it stood on at the last settle; nil unread.
        var on: DisplayID?
        /// The screens that came back since it left.
        var returned: Set<DisplayID> = []
        /// Whether its Space's own screen went away since it left.
        var homeLeft = false
        /// What was reported since the last settle; nil for nothing.
        var open: Change?

        struct Change: Sendable, Equatable {
            var left: Set<DisplayID> = []
            var arrived: Set<DisplayID> = []
            var homeLeft = false

            /// Whether macOS moved a window from `was` to `on` for
            /// this change, rather than the user.
            func explains(from was: DisplayID, to on: DisplayID) -> Bool {
                left.contains(was) || arrived.contains(on)
            }
        }
    }

    /// Notes a reported screen change for every departed window it
    /// concerns, while each Space still names the screen it had.
    mutating func noteScreenChange(
        left: Set<DisplayID>,
        arrived: Set<DisplayID>
    ) {
        for id in rememberedSpaces.keys {
            noteScreenChange(of: id, left: left, arrived: arrived)
        }
    }

    /// The same for one window, departed already.
    mutating func noteScreenChange(
        of id: WindowID,
        left: Set<DisplayID>,
        arrived: Set<DisplayID>
    ) {
        guard windows[id] == nil, !closedDepartures.contains(id),
            case .departed(let home)? = rememberedSpaces[id]
        else { return }
        let homeLeft =
            workspaces.display(of: home).map(left.contains) == true
        let prior = screenChangePlacements[id]
        guard homeLeft || !arrived.isEmpty || prior != nil
        else { return }
        var note = prior ?? ScreenChangePlacement()
        var open = note.open ?? .init()
        open.left.formUnion(left)
        open.arrived.formUnion(arrived)
        open.homeLeft = open.homeLeft || homeLeft
        note.open = open
        screenChangePlacements[id] = note
    }

    /// Closes the reported changes once macOS has stopped moving
    /// windows. `screen` answers where a window stands now.
    mutating func settleScreenChange(
        screen: (WindowID) -> DisplayID?
    ) {
        for (id, prior) in screenChangePlacements {
            guard let open = prior.open else { continue }
            let on = screen(id)
            var note = prior
            // A move no reported change explains is the user's: what
            // the earlier ones did to its Space no longer counts.
            if let was = prior.on, let on, was != on,
                !open.explains(from: was, to: on)
            {
                note = ScreenChangePlacement()
            }
            note.on = on
            note.returned.formUnion(open.arrived)
            note.homeLeft = note.homeLeft || open.homeLeft
            note.open = nil
            screenChangePlacements[id] = note
        }
    }

    /// Whether an arrival on `arrival` stands where a screen change
    /// left it while its Space's screen went away or came back: the
    /// Space moved, the window did not. Ahead of the settle where it
    /// stands is no evidence, so its Space's own change decides, and
    /// a move the open change explains is macOS's.
    func stoodThroughScreenChange(
        _ note: ScreenChangePlacement?,
        home: SpaceID,
        arrival: DisplayID?
    ) -> Bool {
        guard let note, let arrival else { return false }
        let screen = workspaces.display(of: home)
        if let open = note.open,
            open.homeLeft || screen.map(open.arrived.contains) == true
        {
            return true
        }
        guard let on = note.on,
            note.homeLeft || screen.map(note.returned.contains) == true
        else { return false }
        return on == arrival
            || note.open?.explains(from: on, to: arrival) == true
    }
}
