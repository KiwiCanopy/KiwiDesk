import Foundation

/// Keep the Folder's (#2324 slice 2): the folder's setup replaces
/// this Mac's through the backup restore, whose ordering prunes
/// live state before the reload (#606).
extension KiwiCore {
    /// Replaces this Mac's setup with `folder`'s, this Mac's going
    /// to `trash`, then reloads. This Mac's Desktop bindings stay:
    /// they name this Mac's Desktops (#2324 ruling 12).
    ///
    /// The folder is read through a scratch copy, so a migration
    /// the read applies rewrites the copy, never the folder. Only a
    /// `.copy(.couldNotWrite)` is thrown after this Mac's setup was
    /// touched; every other refusal comes before.
    @discardableResult
    public func keepFoldersSetup(
        from folder: URL,
        trash: (URL) throws -> Void
    ) throws(SyncRefusal) -> RestoreOutcome {
        if let refusal = syncFolderRefusal(folder) { throw refusal }
        let side = SyncFolder.side(in: folder, mac: nil)
        if let refusal = refusalBeforeReading(folder, side) {
            throw refusal
        }
        // One scratch copy serves the wholeness check and the take.
        let stage = try staged(folder)
        defer { try? FileManager.default.removeItem(at: stage) }
        // What this Mac takes, whatever the folder holds by the end.
        let taken = SyncScan.hashes(in: stage)
        guard stagedIsWhole(stage) else { throw .folderUnreadable }
        let bundle = try stagedBundle(in: stage)
        let lua = stage.appendingPathComponent(SyncFolder.initLua)
        let hasLua = FileManager.default.fileExists(atPath: lua.path)
        let source = try? Data(contentsOf: lua)
        guard !hasLua || source != nil else { throw .folderUnreadable }
        do throws(SetupBundleError) {
            return try pausingSync { () throws(SetupBundleError) in
                // First, so a take that ends halfway, a crash
                // included, never reads as files deleted here (#4467).
                try forgetSyncAgreement()
                let outcome = try replaceSetup(
                    with: bundle,
                    trash: trash,
                    fromFolder: true,
                    initLua: .replace(source)
                )
                // What this Mac did not take would read as deleted
                // here, and go from the folder too: a refused palette
                // or profile, or a picture no look names yet.
                if outcome.isClean,
                    let here = SyncScan.hashes(in: configDirectory)
                {
                    agree(
                        on: taken?.filter { here[$0.key] != nil },
                        with: folder
                    )
                }
                return outcome
            }
        } catch {
            throw .copy(error)
        }
    }

    /// Whether `folder`'s setup reads whole, judged on a scratch
    /// copy (`stagedIsWhole`).
    func folderIsWhole(_ folder: URL) -> Bool {
        guard let stage = try? staged(folder) else { return false }
        defer { try? FileManager.default.removeItem(at: stage) }
        return stagedIsWhole(stage)
    }

    /// Whether a staged setup reads whole: its bundle builds, every
    /// profile decodes, and there are settings for them — `gui.json`,
    /// or an `init.lua` that owns the setup itself.
    private func stagedIsWhole(_ stage: URL) -> Bool {
        guard (try? stagedBundle(in: stage)) != nil else { return false }
        let profiles = ProfileManager(
            directory: stage.appendingPathComponent(
                SyncFolder.name(of: .profiles)
            )
        )
        let decodes = profiles.scan().allSatisfy {
            if case .success = $0.1 { return true }
            return false
        }
        let gui = stage.appendingPathComponent(
            SyncFolder.name(of: .guiConfig)
        )
        let lua = stage.appendingPathComponent(SyncFolder.initLua)
        let settled =
            FileManager.default.fileExists(atPath: gui.path)
            || Self.foreignCode(at: lua)
        return decodes && settled
    }

    // MARK: - Staging

    /// A scratch copy of `folder`'s setup files.
    private func staged(_ folder: URL) throws(SyncRefusal) -> URL {
        let files = FileManager.default
        let stage = files.temporaryDirectory.appendingPathComponent(
            "kiwidesk-sync-\(UUID().uuidString)"
        )
        do {
            try files.createDirectory(
                at: stage,
                withIntermediateDirectories: true
            )
            for name in SyncFolder.setupNames {
                let from = folder.appendingPathComponent(name)
                guard files.fileExists(atPath: from.path) else {
                    continue
                }
                try files.copyItem(
                    at: from,
                    to: stage.appendingPathComponent(name)
                )
            }
        } catch {
            try? files.removeItem(at: stage)
            onLog("sync: could not read the folder: \(error)")
            throw .folderUnreadable
        }
        return stage
    }

    /// The staged folder read as a bundle by the export's own
    /// builder; the bindings stay this Mac's, so it carries none.
    private func stagedBundle(
        in stage: URL
    ) throws(SyncRefusal) -> SetupBundle {
        let gui = GuiConfigStore(
            directory: stage,
            machine: stage.appendingPathComponent("machine")
        )
        if gui.exists, gui.load() == nil { throw .folderUnreadable }
        let profiles = ProfileManager(
            directory: stage.appendingPathComponent(
                SyncFolder.name(of: .profiles)
            )
        )
        // An older build's folder still holds the app-wide pocket
        // capacity, which the bundle's coder would drop (#2978).
        // Whatever owns the folder: its profiles held One window too.
        Self.crossPocketVisibility(gui: gui, profiles: profiles, log: onLog)
        guard
            let bundle = try? Self.setupBundle(
                gui: gui,
                profiles: profiles,
                palettes: PaletteStore(directory: stage),
                looks: LookStore(directory: stage),
                wallpapers: WallpaperLibrary(configDirectory: stage),
                bindings: false
            )
        else { throw .folderUnreadable }
        return bundle
    }

    static func foreignCode(at url: URL) -> Bool {
        guard let source = try? String(contentsOf: url, encoding: .utf8)
        else { return false }
        return ManagedConfig.hasForeignCode(source)
    }
}
