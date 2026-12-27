import Foundation
import KiwiDeskCore

/// When "What's new" is owed (#1542 ruling ▸ After the update): on
/// the first launch of a newer version whose notes the user did
/// not already read in the update window. Kept in the app's own
/// defaults — per machine, never in a backup (owner, 2026-09-24),
/// so restoring one cannot replay or suppress it.
struct WhatsNewRecord {
    /// `CFBundleVersion` of the last launch that owed nothing, or
    /// whose "What's new" was answered.
    static let lastRunKey = "updates.lastRunVersion"
    /// The version installed from the update window's own Install:
    /// its notes were read there, so none are owed after it.
    static let seenKey = "updates.notesSeenVersion"

    /// The notes of an update installed from the window, carried
    /// across its relaunch so "What's new" can narrate it without
    /// waiting on the feed (#1667).
    static let relaunchKey = "updates.relaunchNotes"

    /// The last feed read, so the footer's "What's new" opens
    /// offline (#2308): the readable items alone, REPLACED by each
    /// read rather than added to, so it is only as large as the
    /// feed's structured notes.
    static let feedCacheKey = "updates.feedCache"

    /// The last "Next on my list" read, so a browsed window carries it
    /// when it opens from the cache (#1813). A failed read keeps
    /// it, an emptied section clears it, and its own age limit
    /// retires a list nobody refreshed.
    static let nextCacheKey = "updates.nextCache"

    /// What the relaunch reads: the version installed, the one it
    /// replaced, the feed items the window merged, and the "Next on
    /// my list" fetched while the offer was open (#1813).
    struct Relaunch: Codable, Equatable {
        let version: String
        let since: String
        let items: [WhatsNewFeed.Item]
        var next: NextOnMyList? = nil

        enum CodingKeys: String, CodingKey {
            case version, since, items, next
        }
    }

    let defaults: UserDefaults

    init(_ defaults: UserDefaults = AppDefaults.store) {
        self.defaults = defaults
    }

    var lastRun: String? { defaults.string(forKey: Self.lastRunKey) }
    var seen: String? { defaults.string(forKey: Self.seenKey) }

    func markSeen(_ version: String) {
        defaults.set(version, forKey: Self.seenKey)
    }

    func markRelaunch(_ relaunch: Relaunch) {
        let data = try? JSONEncoder().encode(relaunch)
        defaults.set(data, forKey: Self.relaunchKey)
    }

    /// The relaunch record, read once: a launch that does not
    /// narrate it leaves nothing for a later one.
    func takeRelaunch() -> Relaunch? {
        defer { defaults.removeObject(forKey: Self.relaunchKey) }
        guard let data = defaults.data(forKey: Self.relaunchKey)
        else { return nil }
        return try? JSONDecoder().decode(Relaunch.self, from: data)
    }

    /// Replaces the cached feed with `items`' readable notes.
    func cacheFeed(_ items: [WhatsNewFeed.Item]) {
        let readable = items.filter { ReleaseNotes.decode($0.notes) != nil }
        guard !readable.isEmpty,
            let data = try? JSONEncoder().encode(readable)
        else { return }
        defaults.set(data, forKey: Self.feedCacheKey)
    }

    /// The cached feed; empty before the first read, or when a
    /// later build cannot decode it.
    var cachedFeed: [WhatsNewFeed.Item] {
        guard let data = defaults.data(forKey: Self.feedCacheKey)
        else { return [] }
        return
            (try? JSONDecoder().decode(
                [WhatsNewFeed.Item].self,
                from: data
            )) ?? []
    }

    /// Files a read of "Next on my list" over the cached one.
    func cacheNext(_ read: NextOnMyList.Read) {
        switch read {
        case .list(let next):
            defaults.set(
                try? JSONEncoder().encode(next),
                forKey: Self.nextCacheKey
            )
        case .emptied: defaults.removeObject(forKey: Self.nextCacheKey)
        case .unreadable: break
        }
    }

    /// The cached "Next on my list"; nil before the first read.
    var cachedNext: NextOnMyList? {
        guard let data = defaults.data(forKey: Self.nextCacheKey)
        else { return nil }
        return try? JSONDecoder().decode(NextOnMyList.self, from: data)
    }

    /// The owed range is answered: this version's notes are done.
    func markAnswered(_ version: String) {
        defaults.set(version, forKey: Self.lastRunKey)
    }

    /// What a launch owes. `existingUser` tells a 1.x upgrade —
    /// which never wrote `lastRun` — from a fresh install, whose
    /// welcome is the tour.
    static func due(
        current: String,
        lastRun: String?,
        seen: String?,
        existingUser: Bool,
        compare: (String, String) -> ComparisonResult
    ) -> WhatsNewDue? {
        guard seen != current else { return nil }
        guard let lastRun else {
            return existingUser ? WhatsNewDue(since: nil) : nil
        }
        guard compare(current, lastRun) == .orderedDescending
        else { return nil }
        return WhatsNewDue(since: lastRun)
    }
}

/// "What's new" is owed for everything after `since`; nil is a
/// 1.x upgrade, whose starting version was never recorded.
struct WhatsNewDue: Equatable {
    let since: String?
}

extension WhatsNewRecord.Relaunch {
    /// The record crosses an update: a list this build cannot read
    /// costs only the card, never the notes or the narration.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(String.self, forKey: .version)
        since = try container.decode(String.self, forKey: .since)
        items = try container.decode(
            [WhatsNewFeed.Item].self,
            forKey: .items
        )
        next =
            (try? container.decodeIfPresent(
                NextOnMyList.self,
                forKey: .next
            )) ?? nil
    }
}
