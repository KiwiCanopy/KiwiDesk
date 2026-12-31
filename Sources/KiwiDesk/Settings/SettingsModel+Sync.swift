import AppKit
import Combine
import KiwiDeskCore

/// A folder as KiwiDesk names it, for the row and the sheet:
/// "iCloud Drive ▸ KiwiDesk" or "~ ▸ .config ▸ KiwiDesk", each
/// component in Finder's localized name. Never follows a symlink, so
/// a dotfiles link stays as the user named it.
enum SyncFolderDisplay {
    /// `name` turns a path into its display name; tests inject it.
    static func path(
        _ url: URL,
        name: (String) -> String = FileManager.default.displayName(atPath:)
    ) -> String {
        let path = url.standardizedFileURL.path
        let drive = SyncFolderLocation.iCloudDrive.standardizedFileURL.path
        let home = FileManager.default.homeDirectoryForCurrentUser
            .standardizedFileURL.path
        if let rest = remainder(of: path, under: drive, name: name) {
            return ([name(drive)] + rest).joined(separator: " ▸ ")
        }
        if let rest = remainder(of: path, under: home, name: name) {
            return (["~"] + rest).joined(separator: " ▸ ")
        }
        return remainder(of: path, under: "", name: name)?
            .joined(separator: " ▸ ") ?? path
    }

    /// The display names of the folders below `root`, each named from
    /// its own unresolved prefix, or nil where `path` is not in it.
    private static func remainder(
        of path: String,
        under root: String,
        name: (String) -> String
    ) -> [String]? {
        guard path == root || path.hasPrefix(root + "/") else { return nil }
        var prefix = root
        return path.dropFirst(root.count).split(separator: "/").map {
            prefix += "/" + $0
            return name(prefix)
        }
    }
}

/// Compare and Copy's doors into Core (#2324 slice 2).
extension SettingsModel {
    /// This Mac's sync folder, kept in the model's preferences;
    /// `chooseSyncFolder` writes it.
    var syncFolder: URL? { SyncFolderLocation.stored(in: preferences) }

    /// Neither preference is published, and before tiling starts no
    /// status moves either (#4010), so each write announces itself.
    func chooseSyncFolder(_ url: URL?) {
        objectWillChange.send()
        core.chooseSyncFolder(url, applying: coreHold == .running)
        readSyncStatus()
    }

    /// Whether this Mac keeps its folder in step on its own
    /// (#2324 ruling 15); writing it starts or stops following.
    var syncFollows: Bool {
        get { SyncFolderLocation.follows(in: preferences) }
        set {
            objectWillChange.send()
            core.setSyncFollowing(newValue, applying: coreHold == .running)
            readSyncStatus()
        }
    }

    /// A verb wrote either choice (#4370).
    func syncChoiceChanged() {
        objectWillChange.send()
        readSyncStatus()
    }

    private func readSyncStatus() {
        guard coreHold == .running else { return }
        sync.status = core.sync.status
    }

    /// Why `folder` refuses both directions, if it does.
    func syncFolderRefusal(_ folder: URL) -> SyncRefusal? {
        core.syncFolderRefusal(folder)
    }

    func compareSync(with folder: URL) -> SyncComparison {
        core.compareSync(with: folder)
    }

    /// Saves the draft first where it holds edits, then copies this
    /// Mac's setup into `folder`. A Save that does not land copies
    /// nothing and answers nil, its own surface saying why.
    func keepThisMacsSetup(in folder: URL) -> SyncRefusal? {
        commitFocusedField()
        if isDirty {
            guard syncSaveBlockedReason == nil else { return nil }
            performPrimarySave()
            guard !isDirty else { return nil }
        }
        do {
            try core.keepThisMacsSetup(
                in: folder,
                trash: KiwiCore.moveToTrash
            )
            return nil
        } catch {
            return error
        }
    }

    /// Replaces this Mac's setup with `folder`'s. Reverts — which
    /// drops the draft, as the sheet said — only once this Mac's
    /// setup was touched; a refusal before that keeps the edits.
    func keepFoldersSetup(from folder: URL) -> SyncRefusal? {
        do {
            let outcome = try core.withUserMotion {
                () throws(SyncRefusal) in
                try core.keepFoldersSetup(
                    from: folder,
                    trash: KiwiCore.moveToTrash
                )
            }
            revert()
            lastRestoreOutcome = outcome.isClean ? nil : outcome
            return nil
        } catch {
            if case .copy(.couldNotWrite) = error { revert() }
            return error
        }
    }

    /// Why Save and Keep This Mac's cannot save first, if it
    /// cannot: Save is blocked, or wants a name it has to ask for.
    var syncSaveBlockedReason: String? {
        if let reason = primarySaveBlockedReason { return reason }
        switch primarySaveAction {
        case .saveAsNewProfile, .copyStoredStarter: break
        case .saveLua, .updateStoredProfile, .updateActiveProfile,
            .saveGlobalsOnly, .saveGlobalsOnStarter:
            return nil
        }
        return L(
            "general.sync.save_needs_name",
            "A new profile needs a name first. Name it, then copy."
        )
    }
}
