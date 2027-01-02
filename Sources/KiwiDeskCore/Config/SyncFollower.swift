import Foundation

/// Where keeping a sync folder in step stands (#2324 slice 3), as
/// structure the GUI narrates (#96).
public enum SyncStatus: Equatable, Sendable {
    /// Not following a folder.
    case off
    /// This Mac and the folder hold the same setup.
    case upToDate
    /// The folder is missing, iCloud Drive is off, or iCloud has
    /// not downloaded a file yet.
    case folderUnavailable
    /// Both sides changed since they last matched: Compare and
    /// Copy settles which one stays.
    case changedOnBoth
    /// A sync app left a conflict copy beside the setup; its path
    /// below the folder.
    case conflictCopy(String)
    /// A newer KiwiDesk wrote a file on the other side (ruling 2).
    case newerOnAnotherMac(NewerFormatOnDisk)
    /// A newer KiwiDesk wrote a file on this Mac (slice 1c's latch).
    case newerHere(NewerFormatOnDisk)
}

/// A change the sync folder brought in (#2324 ruling 4), handed to
/// Settings through `SyncFollower.onSyncedIn`.
public struct SyncedChange: Equatable, Sendable {
    /// The paths that came in, below the setup's root.
    public let paths: [String]
    /// The Mac the folder's stamp names, where it names one.
    public let mac: String?

    /// Whether `init.lua` came in.
    public var touchesInitLua: Bool { paths.contains(SyncFolder.initLua) }
}

/// The state of following a sync folder (#2324 slice 3), held by
/// `KiwiCore.sync`; the pass itself is `KiwiCore+SyncFollow`.
@MainActor
public final class SyncFollower {
    /// The folder followed, nil while none is.
    public internal(set) var folder: URL?
    public internal(set) var status: SyncStatus = .off {
        didSet {
            if status != oldValue { onStatusChange(status) }
        }
    }
    public var onStatusChange: @MainActor (SyncStatus) -> Void = { _ in }
    /// A pass brought changes in and the config reloaded.
    public var onSyncedIn: @MainActor (SyncedChange) -> Void = { _ in }

    /// The folder the app's defaults say to follow, read when boot
    /// is ready; pinned to none by both `makeTestCore` twins.
    var followedFolder: @MainActor () -> URL? = {
        SyncFolderLocation.followed(in: AppDefaults.store)
    }
    /// Writes the follow switch to the app's defaults, the one door a
    /// reset turns it off through (#4186); a no-op in both
    /// `makeTestCore` twins. Writes the domain
    /// `SettingsModel.preferences` reads, so the two move together.
    var storeFollows: @MainActor (Bool) -> Void = {
        SyncFolderLocation.storeFollows($0, in: AppDefaults.store)
    }
    /// Writes the chosen folder to the same defaults, nil forgetting
    /// it (#4370); pinned by both twins, as above.
    var storeFolder: @MainActor (URL?) -> Void = {
        SyncFolderLocation.store($0, in: AppDefaults.store)
    }
    /// Reads the chosen folder back, followed or not.
    var chosenFolder: @MainActor () -> URL? = {
        SyncFolderLocation.stored(in: AppDefaults.store)
    }
    /// Starts the live folder watch; pinned inert by both
    /// `makeTestCore` twins, whose suites run the pass directly.
    var makeWatch:
        @MainActor ([URL], @escaping @MainActor () -> Void) -> SyncWatching? =
            SyncWatch.live
    /// Where a removed file goes — a sync's, `restore_setup`'s
    /// (#2517) and `reset_all_settings`' (#4186), Core's one Trash
    /// with no GUI to hand one; pinned to
    /// a delete by both twins, so no suite fills the Trash.
    var trash: (URL) throws -> Void = KiwiCore.moveToTrash
    /// Whether a watch that does not start is reported; off in both
    /// `makeTestCore` twins, whose watch is pinned inert.
    var watchRequired = true
    /// How long the watch waits for quiet before a pass.
    var quietDelay: TimeInterval = 1

    var watch: SyncWatching?
    var pending: DispatchWorkItem?
    /// The folders whose files are read right now, to download what
    /// another sync app keeps in its cloud (`awaitsSyncDownload`).
    var fetching: Set<URL> = []
    /// The pass owed after such a read, and how many in a row found
    /// files still missing (`retryAfterFetch`).
    var retry: DispatchWorkItem?
    var fetchRounds = 0
    /// Above zero while a Compare and Copy rewrites either side.
    var paused = 0
    /// Above zero inside the door a pulled change enters by: no
    /// machine event writes a synced file there (#2324).
    var adopting = 0
    /// The synced files' hashes ahead of KiwiDesk's own rewrites,
    /// while a stretch of them runs (`beginSyncCarry`, #4611).
    var carryStart: [String: String]?

    init() {}
}
