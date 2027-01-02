import Foundation

/// Telling KiwiDesk's own rewrites of the synced files from the
/// user's changes (#4611). An update brings every file to its format
/// and tops up the shortcuts before the first sync pass, and a file
/// it rewrote that way must not read as changed on this Mac.
///
/// Every such rewrite runs inside `carryingSync`, whose body cannot
/// suspend, so no edit made in KiwiDesk falls inside one. A file the
/// user changed before it fails the comparison and stays this Mac's
/// change.
extension KiwiCore {
    /// Runs `rewrite` and records in the ledger which synced files it
    /// changed from a version the folder agreed on. Runs it alone
    /// where the chosen folder has no ledger.
    func carryingSync<Answer>(_ rewrite: () -> Answer) -> Answer {
        guard syncCarryLedger() != nil,
            let before = SyncScan.rewritableHashes(in: configDirectory)
        else { return rewrite() }
        let answer = rewrite()
        if let after = SyncScan.rewritableHashes(in: configDirectory) {
            recordCarry(from: before, to: after)
        }
        return answer
    }

    /// `carryingSync` while the boot scans the running apps, for a
    /// screen or Desktop event that may write: no sync pass ran yet.
    /// Past the boot each rewrite is this Mac's change, as before.
    func carryingSyncAtBoot<Answer>(_ rewrite: () -> Answer) -> Answer {
        boot.phase.isStarting ? carryingSync(rewrite) : rewrite()
    }

    /// The boot's config load, and every synced file read once so
    /// that it is in this build's format afterwards.
    func loadConfigCarryingSync() {
        carryingSync {
            loadConfig()
            readSyncedStores()
        }
    }

    /// The boot's last rewrites of the synced files, then the first
    /// pass over the sync folder.
    func topUpAndFollowSync() {
        carryingSync {
            crossLegacyShortcutOffer()  // #2324
            topUpDesktopShortcuts(
                desktops: desktopMemory.readDesktops().userDesktops
            )
            topUpGenerationShortcuts()  // #2211
        }
        followSyncFolder(sync.followedFolder())  // #2324
    }

    /// Brings the synced files to this build's format while
    /// management has not started: Settings reads them there, and an
    /// edit made in it then starts from the carried file. Reads
    /// nothing where the chosen folder has no ledger.
    public func carrySyncedFilesBeforeStart() {
        guard syncCarryLedger() != nil else { return }
        carryingSync { readSyncedStores() }
    }

    private func recordCarry(
        from before: [String: String],
        to after: [String: String]
    ) {
        guard let ledger = syncCarryLedger() else { return }
        let next = ledger.carrying(from: before, to: after)
        guard next != ledger else { return }
        do {
            try next.save(to: url(of: .syncLedger))
        } catch {
            onLog("sync: could not record KiwiDesk's rewrite: \(error)")
        }
    }

    /// The ledger of the chosen folder, followed or not: following
    /// may be off while an update rewrites the files.
    private func syncCarryLedger() -> SyncLedger? {
        sync.chosenFolder().flatMap {
            SyncLedger.load(from: url(of: .syncLedger), for: $0)
        }
    }

    /// Reads each synced store once, which migrates its file; a first
    /// read after the pass would read as this Mac's change. Reads
    /// nothing where the chosen folder has no ledger.
    private func readSyncedStores() {
        guard syncCarryLedger() != nil else { return }
        for artifact in ConfigArtifact.allCases where artifact.syncs {
            switch artifact {
            case .guiConfig: _ = guiConfigStore.load()
            case .profiles: _ = profiles.scan()
            case .palettes: _ = try? paletteLibrary.libraryPalettes()
            case .looks: _ = try? lookLibrary.libraryLooks()
            // Pictures have no format.
            case .wallpapers: break
            // None of these syncs.
            case .migrationBackups, .machineConfig, .desktopBindings,
                .syncStamp, .syncLedger, .clipboard:
                break
            }
        }
    }
}
