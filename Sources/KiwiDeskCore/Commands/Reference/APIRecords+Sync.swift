import Foundation

/// The records of Sync across Macs' verbs (#4370).
extension APIReference {
    static let syncRecords: [String: APIRecord] = [
        KiwiCore.getSyncStatusCommand: APIRecord(
            "Returns the sync folder, whether this Mac keeps it in "
                + "step, and where that stands."
        ),
        KiwiCore.setSyncFolderCommand: APIRecord(
            "Sets the sync folder and starts syncing, which can "
                + "change this Mac; an empty path forgets it.",
            .text("path")
        ),
        KiwiCore.setSyncFollowingCommand: APIRecord(
            "Starts or stops keeping the sync folder in step; on "
                + "copies changed files at once.",
            .boolean("enabled")
        ),
        KiwiCore.syncFromThisMacCommand: APIRecord(
            "Replaces the sync folder's configuration with this "
                + "Mac's; the replaced files go to the Trash."
        ),
        KiwiCore.syncFromFolderCommand: APIRecord(
            "Replaces this Mac's configuration with the sync folder's; "
                + "the replaced files go to the Trash."
        ),
    ]
}
