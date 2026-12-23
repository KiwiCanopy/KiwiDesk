import Foundation

/// Decides, tick by tick, which pasteboard change to read (#4167).
/// Pure: the recorder feeds it what it saw.
struct ClipboardWatch {
    /// What one tick reads, all of it cheap.
    struct Sighting: Equatable, Sendable {
        var count: Int
        var app: AppRef?
        var isSecure: Bool
    }

    /// A change to read, with the bundle ID it is filed under.
    struct Change: Equatable, Sendable {
        let count: Int
        let app: String?
    }

    private var last: Sighting?
    private var own: Int?

    /// The change `now` shows, nil where there is none to record.
    /// The first tick only takes the count: what was copied before
    /// recording began is not recorded.
    ///
    /// A copy falls between two ticks, so secure input or a skipped
    /// app at either one skips it, and it is filed under the app of
    /// the earlier one: a user copies, then switches.
    mutating func change(
        at now: Sighting,
        skipping listed: [String]
    ) -> Change? {
        defer { last = now }
        guard let last, last.count != now.count, now.count != own,
            !Self.skips(last, listed), !Self.skips(now, listed)
        else { return nil }
        return Change(count: now.count, app: (last.app ?? now.app)?.bundleID)
    }

    /// KiwiDesk's own write left the pasteboard at `count`.
    mutating func noteOwnWrite(_ count: Int) { own = count }

    static func skips(_ sighting: Sighting, _ listed: [String]) -> Bool {
        sighting.isSecure
            || ClipboardSkipRules.skips(app: sighting.app, adding: listed)
    }
}
