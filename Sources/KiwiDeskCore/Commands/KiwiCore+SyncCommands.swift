import Foundation

/// Sync across Macs from the command line (#4370): the row's two
/// choices, and Compare and Copy's two directions. The review a Save
/// opens settles a draft in the window, so it has no verb.
extension KiwiCore {
    nonisolated static let getSyncStatusCommand = "get_sync_status"
    nonisolated public static let setSyncFolderCommand = "set_sync_folder"
    nonisolated static let setSyncFollowingCommand = "set_sync_following"
    nonisolated static let syncFromThisMacCommand = "sync_from_this_mac"
    nonisolated static let syncFromFolderCommand = "sync_from_folder"

    static let syncCommands: Set<String> = [
        getSyncStatusCommand, setSyncFolderCommand,
        setSyncFollowingCommand, syncFromThisMacCommand,
        syncFromFolderCommand,
    ]

    func syncCommand(
        _ command: String,
        _ args: [JSONValue]
    ) -> CommandResponse {
        switch command {
        case Self.getSyncStatusCommand:
            return syncReply()
        case Self.setSyncFolderCommand:
            return setSyncFolder(args)
        case Self.setSyncFollowingCommand:
            return setSyncFollowing(args)
        case Self.syncFromThisMacCommand:
            return syncFromThisMac()
        case Self.syncFromFolderCommand:
            return syncFromFolder()
        default:
            return .fail("unknown command: \(command)")
        }
    }

    /// The stored choices and the follower's last status; never a
    /// read of the folder, which can wait for a download.
    private func syncReply() -> CommandResponse {
        var fields = syncStatusFields()
        fields["folder"] =
            sync.chosenFolder().map { .string($0.path) } ?? .null
        fields["following"] = .bool(sync.storedFolder() != nil)
        return .ok(.object(fields))
    }

    /// Following keeps an open Settings draft, so neither choice asks
    /// for one.
    private func setSyncFolder(_ args: [JSONValue]) -> CommandResponse {
        guard let path = args.first?.stringValue else {
            return .fail("expected a folder path")
        }
        guard path.isEmpty || path.hasPrefix("/") else {
            return .fail("expected an absolute path: \(path)")
        }
        let folder =
            path.isEmpty ? nil : URL(fileURLWithPath: path, isDirectory: true)
        if let refusal = folder.flatMap(syncFolderRefusal) {
            return .fail(refusal.cliMessage)
        }
        chooseSyncFolder(folder)
        settingsLink.onSyncChoiceChanged()
        return syncReply()
    }

    private func setSyncFollowing(_ args: [JSONValue]) -> CommandResponse {
        guard let enabled = args.first?.boolValue else {
            return .fail("expected boolean")
        }
        if enabled {
            if let refusal = TestDesk.refusal(
                "following a sync folder",
                active: appVerbs.onTestDesk
            ) {
                return .fail(refusal)
            }
            guard sync.chosenFolder() != nil else {
                return .fail(Self.noSyncFolder)
            }
        }
        setSyncFollowing(enabled)
        settingsLink.onSyncChoiceChanged()
        return syncReply()
    }

    /// The row's Keep This Mac's saves the draft first; a verb has no
    /// window to ask in, so it refuses one.
    private func syncFromThisMac() -> CommandResponse {
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        guard let folder = sync.chosenFolder() else {
            return .fail(Self.noSyncFolder)
        }
        do {
            try keepThisMacsSetup(in: folder, trash: sync.trash)
        } catch {
            return .fail(error.cliMessage)
        }
        // The copy leaves a pass owed; the reply states its outcome.
        runSyncPass()
        return syncReply()
    }

    private func syncFromFolder() -> CommandResponse {
        guard !settingsLink.isDraftDirty() else {
            return .fail(Self.unsavedDraft)
        }
        guard let folder = sync.chosenFolder() else {
            return .fail(Self.noSyncFolder)
        }
        do {
            let outcome = try withUserMotion { () throws(SyncRefusal) in
                try keepFoldersSetup(from: folder, trash: sync.trash)
            }
            onSetupReplaced()
            return .ok(.object(outcome.replyFields))
        } catch {
            // Only a write failure has touched this Mac's files.
            if case .copy(.couldNotWrite) = error { onSetupReplaced() }
            return .fail(error.cliMessage)
        }
    }

    private static let noSyncFolder =
        "no sync folder is chosen; choose one with set_sync_folder"
}

extension SyncRefusal {
    /// The English a CLI reply carries (core-boundaries.md).
    var cliMessage: String {
        switch self {
        case .folderUnavailable:
            return "the sync folder is missing, or its files are not "
                + "downloaded yet"
        case .iCloudDriveOff: return "iCloud Drive is off on this Mac"
        case .sameFolder:
            return "the sync folder cannot be, hold or sit inside "
                + "KiwiDesk's own config folder"
        case .folderNewer(let newer):
            return "a newer KiwiDesk wrote \(newer.fileName) in the sync "
                + "folder; update KiwiDesk on this Mac"
        case .folderEmpty:
            return "the sync folder holds no KiwiDesk configuration"
        case .folderUnreadable:
            return "the configuration in the sync folder could not be read"
        case .thisMacNewer(let newer):
            return "a newer KiwiDesk wrote \(newer.fileName) on this Mac"
        case .copy(let error): return error.cliMessage
        }
    }
}
