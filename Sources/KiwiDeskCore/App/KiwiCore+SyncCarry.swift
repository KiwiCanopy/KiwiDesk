import Foundation

/// Telling KiwiDesk's own rewrites of the synced files from the
/// user's changes (#4611). An update brings every file to its format
/// and tops up the shortcuts before the first sync pass, and a file
/// it rewrote that way must not read as changed on this Mac.
///
/// Each stretch runs on the main actor without a pause from
/// `beginSyncCarry` to `endSyncCarry`, so no edit made in KiwiDesk
/// falls inside one. A file changed before a stretch fails its first
/// hash and stays this Mac's change.
extension KiwiCore {
    /// The boot's config load, and every synced file read once so
    /// that it is in this build's format afterwards.
    func loadConfigCarryingSync() {
        beginSyncCarry()
        loadConfig()
        readSyncedStores()
        endSyncCarry()
    }

    /// The boot's last rewrites of the synced files, then the first
    /// pass over the sync folder. Its stretch began as the scan ended
    /// (`beginSyncCarryAtScanEnd`); a caller with no scan begins it
    /// here.
    func topUpAndFollowSync() {
        if sync.carryStart == nil { beginSyncCarry() }
        crossLegacyShortcutOffer()  // #2324
        topUpDesktopShortcuts(
            desktops: desktopMemory.readDesktops().userDesktops
        )
        topUpGenerationShortcuts()  // #2211
        endSyncCarry()
        followSyncFolder(sync.followedFolder())  // #2324
    }

    /// The scan ends by publishing the displays, in the turn the boot
    /// tail runs in, and the profile that applies then may write the
    /// Space list. A screen plugged in during the scan begins a
    /// stretch too; the scan's own event replaces it.
    func beginSyncCarryAtScanEnd(_ event: KiwiEvent) {
        guard boot.phase.isStarting, case .displaysChanged = event
        else { return }
        beginSyncCarry()
    }

    /// Brings the synced files to this build's format while
    /// management has not started: Settings reads them there, and an
    /// edit made in it then starts from the carried file. Reads
    /// nothing where no folder was ever in step.
    public func carrySyncedFilesBeforeStart() {
        beginSyncCarry()
        guard sync.carryStart != nil else { return }
        readSyncedStores()
        endSyncCarry()
    }

    /// Notes the synced files as they are, ahead of KiwiDesk's own
    /// rewrites; nothing where no folder was ever in step.
    func beginSyncCarry() {
        sync.carryStart =
            syncCarryLedger() == nil
            ? nil : SyncScan.rewritableHashes(in: configDirectory)
    }

    /// Records the rewrites since `beginSyncCarry` in the ledger.
    func endSyncCarry() {
        guard let before = sync.carryStart else { return }
        sync.carryStart = nil
        guard let ledger = syncCarryLedger(),
            let after = SyncScan.rewritableHashes(in: configDirectory)
        else { return }
        let next = ledger.carrying(from: before, to: after)
        guard next != ledger else { return }
        do {
            try next.save(to: url(of: .syncLedger))
        } catch {
            onLog("sync: could not record the update's rewrite: \(error)")
        }
    }

    /// The ledger of the chosen folder, followed or not: following
    /// may be off while an update rewrites the files.
    private func syncCarryLedger() -> SyncLedger? {
        sync.chosenFolder().flatMap {
            SyncLedger.load(from: url(of: .syncLedger), for: $0)
        }
    }

    /// Reads each store once, which migrates its file. The load's
    /// tail already reads every profile; the two libraries have no
    /// reader there, and one first read after the pass would read as
    /// this Mac's change.
    private func readSyncedStores() {
        guard syncCarryLedger() != nil else { return }
        _ = guiConfigStore.load()
        _ = profiles.scan()
        _ = try? paletteLibrary.libraryPalettes()
        _ = try? lookLibrary.libraryLooks()
    }
}
