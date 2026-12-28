import Foundation

/// The session's three answers to which connected screen holds which
/// number (#3647), beside the stored sets: the user's renumber, the
/// fit rule's order, and the order an apply installs while it runs.
/// `KiwiCore.liveScreenOrder` reads them in the reverse order.
struct ScreenOrderSession: Equatable {
    /// A session renumber and its profile (lane 2b).
    var override: SessionScreenOrder?
    /// The order the fit rule chose for a profile's setup (lane 3),
    /// answered only while the base it was chosen from stands.
    var fitted: FittedScreenOrder?
    /// The order an apply installs, set by its two doors alone.
    var inFlight: ScreenOrder?
    /// The arrangement the New Screen Setup window's Later runs for a
    /// profile on one setup (#3644 ▸ previews ruling 1).
    var arrangement: SessionArrangement?

    /// A delete of `profile` drops what was its.
    mutating func forget(_ profile: String) {
        if override?.profile == profile { override = nil }
        if fitted?.profile == profile { fitted = nil }
        if arrangement?.profile == profile { arrangement = nil }
    }

    /// A rename carries what was `old`'s to `new`.
    mutating func rename(_ old: String, to new: String) {
        if override?.profile == old { override?.profile = new }
        if fitted?.profile == old { fitted?.profile = new }
        if arrangement?.profile == old { arrangement?.profile = new }
    }
}

/// Pins a profile runs with on one setup for the session, numbered
/// at that setup's count; nothing stores them.
struct SessionArrangement: Equatable {
    var profile: String
    /// The setup's screens, as `MonitorSet.sortedKey`.
    var screens: [String]
    var pins: [SpaceID: ScreenSlotKey]
}

/// The fit rule's order and the base order it was chosen from.
struct FittedScreenOrder: Equatable {
    var profile: String?
    var base: ScreenOrder
    var order: ScreenOrder
}

extension ProfileManager {
    /// A session renumber and its profile (nil: none live), read
    /// through `KiwiCore+SessionScreenOrder`.
    var sessionScreenOrder: SessionScreenOrder? {
        screenOrders.override
    }

    func setSessionScreenOrder(_ order: ScreenOrder?, for name: String?) {
        screenOrders.override = order.map {
            .init(profile: name, order: $0)
        }
    }

    /// The Later arrangement and its profile, read through
    /// `KiwiCore+ScreenArrangement`.
    var sessionArrangement: SessionArrangement? {
        get { screenOrders.arrangement }
        set { screenOrders.arrangement = newValue }
    }

    /// Moves the live profile's Later pins to the renamed Spaces,
    /// all at once, so a swap is no collision (#4362). A pin already
    /// under a new name was a deleted Space's, and goes.
    func renameSessionPins(_ names: [SpaceID: SpaceID]) {
        guard let later = sessionArrangement, later.profile == currentName
        else { return }
        let taken = Set(names.values)
        var pins: [SpaceID: ScreenSlotKey] = [:]
        for (space, slot) in later.pins {
            if let new = names[space] {
                pins[new] = slot
            } else if !taken.contains(space) {
                pins[space] = slot
            }
        }
        screenOrders.arrangement?.pins = pins
    }

    /// The order an apply installs while it runs.
    var screenOrderInFlight: ScreenOrder? {
        get { screenOrders.inFlight }
        set { screenOrders.inFlight = newValue }
    }
}
