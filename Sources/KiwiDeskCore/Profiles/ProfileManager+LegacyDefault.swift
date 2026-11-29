import Foundation

/// The crossing from the stored `"default"` flag to this Mac's
/// `last_profile` (#3648): the flag strip (`migratingDefaultFlagOut`)
/// is a byte step over one file and cannot reach `machine.json`, so
/// the flags are read when the manager is made — before any read
/// can strip them — and seeded once at the first config load. A
/// flag cannot tell an automatic default from a chosen one, so it
/// seeds the preselection alone, never `default_profile`. A second
/// Mac on a synced folder finds the flags gone and seeds nothing.
extension ProfileManager {
    /// One flagged profile as its file stood.
    struct LegacyDefault: Equatable {
        let name: String
        let id: ProfileID
        let count: Int
    }

    /// Every profile file below the strip's format that carries a
    /// `true` flag: the flag read from the file's own bytes, never
    /// renamed, and its id, name and count from the bytes migrated
    /// whole (so an older file has its id). Reads, never writes.
    static func legacyDefaults(in directory: URL) -> [LegacyDefault] {
        let files =
            (try? FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil
            )) ?? []
        return files.compactMap { file -> LegacyDefault? in
            guard file.pathExtension == "json",
                let raw = try? Data(contentsOf: file),
                let stamp = try? JSONSerialization.jsonObject(with: raw)
                    as? [String: Any],
                (stamp["format"] as? Int ?? 0)
                    < ConfigMigration.defaultFlagProfileFormat,
                stamp[ConfigMigration.retiredDefaultFlagKey] as? Bool
                    == true
            else { return nil }
            let data = ConfigMigration.migrated(raw) ?? raw
            guard
                let root = try? JSONSerialization.jsonObject(with: data)
                    as? [String: Any],
                let name = root["name"] as? String,
                let id = (root["id"] as? String).map(ProfileID.init(raw:)),
                let count = Self.legacyCount(of: root), count > 0
            else { return nil }
            return LegacyDefault(name: name, id: id, count: count)
        }
    }

    /// Seeds `last_profile` from the flags read at launch, once:
    /// only a count this Mac has no entry for, the alphabetically
    /// first flagged profile per count, as `match` loaded it. A
    /// failed write is logged and not retried — last used only
    /// preselects.
    func seedLastProfiles() {
        let pending = legacyDefaults
        legacyDefaults = []
        guard !pending.isEmpty else { return }
        let firsts = Dictionary(grouping: pending, by: \.count)
            .compactMapValues { $0.min { $0.name < $1.name } }
        do {
            try updateMachine { file in
                for (count, flagged) in firsts
                where file.lastProfiles[count] == nil {
                    file.lastProfiles[count] = flagged.id
                }
            }
        } catch {
            onLog("profiles: last used not seeded: \(error)")
        }
    }

    /// The count of the first set; nil for a dormant profile, which
    /// the old `match` never loaded as a default.
    private static func legacyCount(of root: [String: Any]) -> Int? {
        let key = Profile.CodingKeys.monitorSets.rawValue
        guard let sets = root[key] as? [[String: Any]],
            let first = sets.first?["monitors"] as? [Any]
        else { return nil }
        return first.count
    }
}
