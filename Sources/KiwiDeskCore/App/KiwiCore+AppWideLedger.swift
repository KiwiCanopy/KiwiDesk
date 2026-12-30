import Foundation

/// The app-wide settings' states (#1741), one meaning each.
struct AppWideLedger {
    /// What the engine reads — a verb changes this alone.
    var live = AppWideSettings()
    /// `live` without any verb's session change: what a row write
    /// or an adoption builds on, and what `gui.json` carries.
    var settled = AppWideSettings()
    /// Whether `gui.json` carries `settled` — false until the
    /// crossing ends or a General row writes.
    var isStored = false
    /// The retired per-profile values by profile name, captured
    /// once a read of `gui.json` found none stored; nil while
    /// nothing is owed.
    var owed: [String: AppWideSettings]?
    /// The retired values a backup's inline profiles carry, with
    /// the bundle they were read from: a restore owes them only
    /// for that same bundle.
    var backup: (bundle: SetupBundle, owed: [String: AppWideSettings])?
    /// The animation lengths by profile name (#3237), owed while
    /// `gui.json` lacks their group — a crossing of its own, since
    /// an install that adopted #1741's has ended that one.
    var owedPace: [String: AppWideSettings.Animations]?
    /// A backup's inline lengths, paired with its bundle as above.
    var backupPace:
        (bundle: SetupBundle, owed: [String: AppWideSettings.Animations])?

    /// Whether `owedPace` is a restore's, read off the backup's
    /// bytes, which the reload after it keeps (#3254).
    var paceFromRestore = false
    /// Whether either crossing is owed.
    var owes: Bool { owed != nil || owedPace != nil }

    /// Every state at one value — a load, a restore, an adoption.
    init(
        _ value: AppWideSettings = AppWideSettings(),
        stored: Bool = false
    ) {
        live = value
        settled = value
        isStored = stored
    }
}
