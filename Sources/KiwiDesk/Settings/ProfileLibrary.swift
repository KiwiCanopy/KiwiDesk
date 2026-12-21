import KiwiDeskCore

/// The saved profiles as one profile refresh reads them (#4010),
/// published as `SettingsModel.profiles`.
struct ProfileLibrary {
    /// The saved profiles' names, Core's order.
    var names: [String] = []
    /// Saved profiles' rows: setups, screen count, matches (#36).
    var summaries: [ProfileSummary] = []
    /// The screen count `summaries` was read against (#3648).
    var connectedScreenCount = 0
    /// Every stored screen setup, Core's order (#3324).
    var knownSetups: [KnownMonitorSet] = []
    /// Un-decodable profiles, greyed with reveal and delete (#171).
    var broken: [BrokenProfile] = []
}
