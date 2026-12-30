import Foundation

/// The two sync choices this Mac stores (#4370), written by the Sync
/// across Macs row and by `set_sync_folder` and `set_sync_following`.
extension KiwiCore {
    /// Remembers `url` and follows it from the start (#2324 ruling
    /// 15); nil forgets the folder and leaves the switch as it was.
    /// Both values land before following restarts, so the old folder
    /// is never followed on the way.
    ///
    /// `applying` is off before management starts: there is no config
    /// to keep in step, and boot reads the same values once ready.
    public func chooseSyncFolder(_ url: URL?, applying: Bool = true) {
        if url != nil { sync.storeFollows(true) }
        sync.storeFolder(url)
        if applying { followSyncFolder(sync.followedFolder()) }
    }

    /// Starts or stops keeping the chosen folder in step.
    public func setSyncFollowing(_ on: Bool, applying: Bool = true) {
        sync.storeFollows(on)
        if applying { followSyncFolder(sync.followedFolder()) }
    }
}
