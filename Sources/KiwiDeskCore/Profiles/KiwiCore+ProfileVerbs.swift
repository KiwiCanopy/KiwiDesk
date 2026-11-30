import Foundation

/// The profile verbs that read or file by screen count (#3644):
/// `list_profiles`' rows and `set_default_profile`'s count. English
/// — a machine contract (core-boundaries.md).
extension KiwiCore {
    /// One row per profile file, sorted by name: its name, the
    /// screen counts it knows and those it is this Mac's default
    /// for. A file that does not read lists no count, so it stays
    /// nameable for `delete_profile`.
    func profileRows() -> [JSONValue] {
        let defaults = profiles.defaultIDs
        return profiles.scan().map { name, result in
            let profile = try? result.get()
            return .object([
                "name": .string(name),
                "screen_counts": Self.counts(profile?.screenCounts ?? []),
                "default_counts": Self.counts(
                    profile.map {
                        ProfileManager.defaultCounts(of: $0, in: defaults)
                    } ?? []
                ),
            ])
        }
    }

    /// Every readable profile's known counts, by name, for
    /// `list_monitor_sets`' rows.
    func screenCountsByProfile() -> [String: JSONValue] {
        Dictionary(
            profiles.allProfiles().map {
                ($0.name, Self.counts($0.screenCounts))
            },
            uniquingKeysWith: { first, _ in first }
        )
    }

    static func counts(_ counts: Set<Int>) -> JSONValue {
        .array(counts.sorted().map { .number(Double($0)) })
    }

    /// `set_default_profile(name, screen_count?)`: this Mac's default
    /// for that count, else for the connected one — any profile, at
    /// any count (#3644 ▸ per-count default ruling 2). With no screen
    /// known and no count given, the profile's one count. A nil or
    /// blank name clears the count's default through Settings' own
    /// door, `setDefaultProfile(nil, count:)`.
    func setDefaultProfileCommand(_ args: [JSONValue]) -> CommandResponse {
        guard let first = args.first else {
            return .fail("expected profile name")
        }
        var asked: Int?
        if args.count > 1 {
            guard let raw = args[1].numberValue,
                raw == raw.rounded(),
                let screens = raw.finiteInt, screens >= 1
            else {
                return .fail("screen_count must be a whole number from 1")
            }
            asked = screens
        }
        let connected = liveFingerprints.count
        do {
            guard let name = first.stringValue, !name.isEmpty else {
                guard first == .null || first.stringValue == "" else {
                    return .fail("expected profile name")
                }
                guard let count = asked ?? (connected > 0 ? connected : nil)
                else {
                    return .fail(
                        "clearing a default needs a screen count while "
                            + "no screen is connected"
                    )
                }
                try setDefaultProfile(nil, count: count)
                return .ok()
            }
            let profile = try profiles.read(name: name)
            guard
                let count = asked
                    ?? (connected > 0
                        ? connected
                        : profile.filingCount(connected: connected))
            else {
                throw ProfileSaveError.screenCountMismatch(
                    expected: profile.screenCounts,
                    live: connected
                )
            }
            try setDefaultProfile(name, count: count)
            return .ok()
        } catch {
            return .fail("\(error)")
        }
    }
}
