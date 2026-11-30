import Foundation

/// This Mac's profile per screen count (#3648): the default, which
/// loads silently where no profile holds the connected setup, and
/// the last used, which only preselects. Both live in
/// `machine.json` (`MachineConfig`), keyed by `ProfileID`, so a
/// rename costs nothing and two Macs sharing a profile folder keep
/// their own answers. Each is written only by a deliberate act.
extension ProfileManager {
    /// The count's default profile on this Mac; nil where none is
    /// set or its profile is gone. A dormant profile may be one
    /// (owner, 2026-11-27), and so may one that no longer knows the
    /// count: a default outlives its arrangement (#3644 ▸ previews
    /// ruling 6).
    public func defaultProfile(count: Int) -> Profile? {
        profile(machineFile().defaultProfiles[count])
    }

    /// The profile last chosen on this Mac with `count` screens,
    /// nil as `defaultProfile(count:)` reads nil; it still answers
    /// after the count's arrangement was forgotten.
    public func lastProfile(count: Int) -> Profile? {
        profile(machineFile().lastProfiles[count])
    }

    /// Whether `profile` is its count's default on this Mac; a
    /// reader of many takes `defaultIDs` once instead.
    public func isDefault(_ profile: Profile) -> Bool {
        Self.isDefault(profile, in: defaultIDs)
    }

    /// This Mac's default per count, one read for a list.
    public var defaultIDs: [Int: ProfileID] {
        machineFile().defaultProfiles
    }

    /// Whether `ids` names `profile` the default for some count.
    public static func isDefault(
        _ profile: Profile,
        in ids: [Int: ProfileID]
    ) -> Bool {
        !defaultCounts(of: profile, in: ids).isEmpty
    }

    /// The counts `ids` names `profile` the default for, known or
    /// not (#3644 ▸ previews ruling 6): a reader asking about one
    /// count asks this, never `isDefault` beside a count of its own.
    public static func defaultCounts(
        of profile: Profile,
        in ids: [Int: ProfileID]
    ) -> Set<Int> {
        Set(ids.filter { $0.value == profile.id }.keys)
    }

    /// Makes `name` the default for `count` screens on this Mac — the
    /// one writer, so a count has one default by construction. Any
    /// profile may be one: at a count it does not know it loads with
    /// the suggestion (#3644 ▸ per-count default ruling 2).
    func setDefault(name: String, count: Int) throws {
        let chosen = try read(name: name)
        try updateMachine { $0.defaultProfiles[count] = chosen.id }
    }

    /// Leaves `count` with no default on this Mac: the Screens
    /// page's Ask each time (#3648).
    func clearDefault(count: Int) throws {
        guard machineFile().defaultProfiles[count] != nil else { return }
        try updateMachine { $0.defaultProfiles[count] = nil }
    }

    /// Records `profile` as last used with its count, for a
    /// deliberate act alone: an explicit load, a Profiles page
    /// pick, a Save as New — never an apply, a screen-change match
    /// or a Desktop binding's load (#3648). A failed write is
    /// logged: last used only preselects.
    func recordLastUsed(_ profile: Profile, count: Int) {
        guard count > 0, profile.knows(count: count) else { return }
        do {
            try updateMachine {
                $0.lastProfiles[count] = profile.id
            }
        } catch {
            onLog("profiles: last used not recorded: \(error)")
        }
    }

    /// Drops `id` from both maps, for a delete: no profile
    /// inherits its place (#3648).
    func forgetPerMac(_ id: ProfileID) throws {
        let file = machineFile()
        guard
            file.defaultProfiles.values.contains(id)
                || file.lastProfiles.values.contains(id)
        else { return }
        try updateMachine {
            $0.defaultProfiles = $0.defaultProfiles.filter {
                $0.value != id
            }
            $0.lastProfiles = $0.lastProfiles.filter { $0.value != id }
        }
    }

    /// This Mac's file as stored; empty without a machine folder.
    func machineFile() -> MachineConfig {
        machine?.load() ?? MachineConfig()
    }

    /// Rewrites this Mac's file through its store's door; a manager
    /// without a machine folder (a staging copy) writes nothing.
    func updateMachine(_ edit: (inout MachineConfig) -> Void) throws {
        guard let machine else { return }
        var file = machine.load()
        edit(&file)
        try machine.save(file, backups: migrationBackups)
    }

    private func profile(_ id: ProfileID?) -> Profile? {
        guard let id else { return nil }
        return allProfiles().first { $0.id == id }
    }
}

extension KiwiCore {
    /// Sets this Mac's default for `count` screens to `name`, or
    /// none for nil — the Screens page's "Default profile" row, a
    /// deliberate act (#3648), for any profile (#3644).
    public func setDefaultProfile(_ name: String?, count: Int) throws {
        guard let name else {
            try profiles.clearDefault(count: count)
            return
        }
        try profiles.setDefault(name: name, count: count)
    }

    /// Records the profile now stored as `name` as last used with
    /// `count` screens, at a deliberate act alone (#3648): an
    /// explicit load, a Profiles page pick, a Save as New. The one
    /// caller of `recordLastUsed`, so every door reads the id the
    /// file keeps.
    func recordLastUsed(named name: String, count: Int) {
        guard let profile = try? profiles.read(name: name) else {
            return
        }
        profiles.recordLastUsed(profile, count: count)
    }
}
